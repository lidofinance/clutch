// SPDX-License-Identifier: AGPL-3.0-or-later
pragma solidity >=0.8.24 <0.9.0;

import {Script, console2} from "forge-std/Script.sol";
import {ISafe} from "../../src/interfaces/ISafe.sol";
import {IRoles} from "../../src/interfaces/IRoles.sol";
import {IExecuteTreasuryRoleTransactions} from "../../src/interfaces/IExecuteTreasuryRoleTransactions.sol";
import {MockAragonVoting} from "../../src/mocks/MockAragonVoting.sol";
import {SepoliaEasyTrack} from "../../src/mocks/SepoliaStand.sol";
import {SafeExec} from "../../src/exec/SafeExec.sol";

/// @dev Moves the stand's motion roles and its mock Easy Track registration from the factory that the stand
///      registers now to a deployed Easy Track treasury factory with the stand's inputs. The stand controller
///      sends every call: it owns the mock Easy Track and Voting, and Voting owns the Safes.
contract SwitchFactorySepolia is Script {
    string internal m;
    MockAragonVoting internal voting;
    address internal oldFactory;
    address internal newFactory;

    function a(string memory name) internal view returns (address) {
        return vm.parseJsonAddress(m, string.concat(".", name));
    }

    function _move(string memory modifierName, string memory safeName, bytes32[] memory keys) internal {
        IRoles roles = IRoles(a(modifierName));
        ISafe safe = ISafe(payable(a(safeName)));
        require(roles.owner() == address(safe) && safe.getOwners()[0] == address(voting), "Modifier owner differs");
        bool[] memory member = new bool[](keys.length);
        for (uint256 i; i < keys.length; ++i) member[i] = true;
        SafeExec.execAsOwner(voting, safe, address(roles), abi.encodeCall(IRoles.assignRoles, (newFactory, keys, member)));
        SafeExec.execAsOwner(
            voting, safe, address(roles), abi.encodeCall(IRoles.assignRoles, (oldFactory, keys, new bool[](keys.length)))
        );
    }

    function _keys(bytes32 k0, bytes32 k1) internal pure returns (bytes32[] memory keys) {
        keys = new bytes32[](2);
        (keys[0], keys[1]) = (k0, k1);
    }

    function run() external {
        require(block.chainid == 11155111 && vm.envOr("CLUTCH_SEPOLIA", uint256(0)) == 1, "Sepolia opt-in required");
        m = vm.readFile(vm.envOr("SEPOLIA_MANIFEST", string("cache/sepolia/manifest.json")));
        address controller = vm.envAddress("SEPOLIA_SENDER");
        require(a("controller") == controller, "Manifest controller");
        voting = MockAragonVoting(payable(a("voting")));
        oldFactory = vm.envAddress("SEPOLIA_OLD_FACTORY");
        newFactory = vm.envAddress("SEPOLIA_TREASURY_FACTORY");
        SepoliaEasyTrack et = SepoliaEasyTrack(a("easyTrack"));
        require(et.evmScriptFactories(oldFactory) && !et.evmScriptFactories(newFactory), "Registration differs");

        IExecuteTreasuryRoleTransactions f = IExecuteTreasuryRoleTransactions(newFactory);
        require(
            f.trustedCaller() == a("operatorSafe") && f.evmScriptExecutor() == a("easyTrackExecutor")
                && f.emergencySafe() == a("emergencySafe") && f.voting() == address(voting)
                && f.operatorModifier() == a("operatorModifier") && f.safetyModifier() == a("safetyModifier")
                && f.ordersModifier() == a("ordersModifier") && f.firstLossModifier() == a("firstLossModifier"),
            "Factory inputs differ from the manifest"
        );

        bytes32[] memory firstLoss = new bytes32[](3);
        (firstLoss[0], firstLoss[1], firstLoss[2]) = ("first-loss-burn", "insurance", "insurance-governance");
        vm.startBroadcast(controller);
        _move("operatorModifier", "assetSafe", _keys("governance", "insurance-funding"));
        _move("safetyModifier", "assetSafe", _keys("restart", "exit-governance"));
        _move("ordersModifier", "ordersSafe", _keys("orders-governance", "approvals"));
        _move("firstLossModifier", "firstLossSafe", firstLoss);
        et.addEVMScriptFactory(newFactory);
        et.removeEVMScriptFactory(oldFactory);
        vm.stopBroadcast();
        console2.log("The stand's motions now go through:", newFactory);
    }
}
