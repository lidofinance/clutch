// SPDX-License-Identifier: AGPL-3.0-or-later
pragma solidity >=0.8.24 <0.9.0;

import {Script} from "forge-std/Script.sol";
import {ISafe} from "../../src/interfaces/ISafe.sol";

/// @dev The guards and the Safe call of the Hoodi stand scripts. Every stand Safe is 1/1 with the
///      sender as owner, so the sender's own call is the Safe's signature.
abstract contract HoodiStand is Script {
    string internal network;
    address internal sender;

    function _start() internal {
        require(block.chainid == 560048, "Hoodi only");
        require(vm.envOr("CLUTCH_HOODI", uint256(0)) == 1, "Set CLUTCH_HOODI=1");
        require(vm.envOr("PRIVATE_KEY", uint256(0)) == 0 && vm.envOr("EXECUTOR_KEY", uint256(0)) == 0, "Use a keystore");
        sender = vm.envAddress("HOODI_SENDER");
        network = vm.readFile("script/hoodi/network.json");
    }

    function dependency(string memory name) internal view returns (address) {
        return vm.parseJsonAddress(network, string.concat(".contracts.", name, ".address"));
    }

    function _checkHash(string memory name) internal view {
        require(
            dependency(name).codehash == vm.parseJsonBytes32(network, string.concat(".contracts.", name, ".codeHash")),
            string.concat("Dependency hash changed: ", name)
        );
    }

    function _exec(ISafe safe, address to, bytes memory data) internal {
        bytes memory sig = abi.encodePacked(bytes32(uint256(uint160(sender))), bytes32(0), uint8(1));
        require(safe.execTransaction(to, 0, data, 0, 0, 0, 0, address(0), payable(address(0)), sig), "Safe call failed");
    }
}
