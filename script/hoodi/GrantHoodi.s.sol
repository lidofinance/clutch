// SPDX-License-Identifier: AGPL-3.0-or-later
pragma solidity >=0.8.24 <0.9.0;

import {console2} from "forge-std/Script.sol";
import {ISafe} from "../../src/interfaces/ISafe.sol";
import {IRoles} from "../../src/interfaces/IRoles.sol";
import {HoodiStand} from "./HoodiStand.sol";

interface ITreasuryFactory {
    function trustedCaller() external view returns (address);
    function evmScriptExecutor() external view returns (address);
    function emergencySafe() external view returns (address);
    function voting() external view returns (address);
    function operatorModifier() external view returns (address);
    function safetyModifier() external view returns (address);
    function ordersModifier() external view returns (address);
    function firstLossModifier() external view returns (address);
}

/// @dev Gives the deployed treasury factory one role on each modifier, each with one scoped
///      permission. Three roles may set one probe allowance on their own modifier; `restart` may
///      enable the operator modifier on the Asset Safe again.
contract GrantHoodi is HoodiStand {
    bytes32 internal constant PROBE = bytes32("hoodi_probe");
    // AbiType Static and Calldata; Operator Matches and EqualTo; ExecutionOptions None.
    uint8 internal constant STATIC = 1;
    uint8 internal constant CALLDATA = 5;
    uint8 internal constant MATCHES = 5;
    uint8 internal constant EQUAL_TO = 16;
    uint8 internal constant CALL_ONLY = 0;

    string internal m;
    address internal factory;

    function _address(string memory name) internal view returns (address) {
        return vm.parseJsonAddress(m, string.concat(".", name));
    }

    /// `role` may call `selector` on `target` only with `firstArg` as the first argument.
    function _grant(
        string memory modifierName,
        string memory safeName,
        bytes32 role,
        address target,
        bytes4 selector,
        bytes32 firstArg
    ) internal {
        IRoles roles = IRoles(_address(modifierName));
        ISafe safe = ISafe(payable(_address(safeName)));
        bytes32[] memory keys = new bytes32[](1);
        keys[0] = role;
        bool[] memory member = new bool[](1);
        member[0] = true;
        IRoles.ConditionFlat[] memory conditions = new IRoles.ConditionFlat[](2);
        conditions[0] = IRoles.ConditionFlat(0, CALLDATA, MATCHES, "");
        conditions[1] = IRoles.ConditionFlat(0, STATIC, EQUAL_TO, abi.encode(firstArg));
        _exec(safe, address(roles), abi.encodeCall(IRoles.assignRoles, (factory, keys, member)));
        _exec(safe, address(roles), abi.encodeCall(IRoles.scopeTarget, (role, target)));
        _exec(
            safe, address(roles), abi.encodeCall(IRoles.scopeFunction, (role, target, selector, conditions, CALL_ONLY))
        );
    }

    function run() external {
        _start();
        m = vm.readFile(vm.envOr("HOODI_MANIFEST", string("cache/hoodi/manifest.json")));
        require(vm.parseJsonUint(m, ".chainId") == block.chainid, "Manifest network");
        require(_address("deployer") == sender, "Manifest deployer");
        factory = vm.envAddress("HOODI_FACTORY");
        ITreasuryFactory f = ITreasuryFactory(factory);
        require(
            f.trustedCaller() == _address("committeeSafe") && f.emergencySafe() == _address("emergencySafe")
                && f.evmScriptExecutor() == _address("evmScriptExecutor") && f.voting() == _address("voting")
                && f.operatorModifier() == _address("operatorModifier")
                && f.safetyModifier() == _address("safetyModifier") && f.ordersModifier() == _address("ordersModifier")
                && f.firstLossModifier() == _address("firstLossModifier"),
            "Factory inputs differ from the manifest"
        );
        bytes4 setAllowance = IRoles.setAllowance.selector;
        vm.startBroadcast(sender);
        _grant("operatorModifier", "assetSafe", "governance", _address("operatorModifier"), setAllowance, PROBE);
        _grant("ordersModifier", "ordersSafe", "orders-governance", _address("ordersModifier"), setAllowance, PROBE);
        _grant(
            "firstLossModifier",
            "firstLossSafe",
            "insurance-governance",
            _address("firstLossModifier"),
            setAllowance,
            PROBE
        );
        _grant(
            "safetyModifier",
            "assetSafe",
            "restart",
            _address("assetSafe"),
            ISafe.enableModule.selector,
            bytes32(uint256(uint160(_address("operatorModifier"))))
        );
        vm.stopBroadcast();
        console2.log("Granted the factory four roles:", factory);
    }
}
