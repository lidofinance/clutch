// SPDX-License-Identifier: AGPL-3.0-or-later
pragma solidity >=0.8.24 <0.9.0;

import {console2} from "forge-std/Script.sol";
import {ISafe, ISafeProxyFactory, IModuleProxyFactory} from "../../src/interfaces/ISafe.sol";
import {IRoles} from "../../src/interfaces/IRoles.sol";
import {HoodiStand} from "./HoodiStand.sol";

interface ISingletonFactory {
    function deploy(bytes memory initCode, bytes32 salt) external returns (address payable created);
}

/// @dev The Safes and modifiers that the Easy Track treasury factory takes as constructor inputs,
///      on Hoodi's real Lido DAO and Easy Track. The factory itself is deployed from Easy Track.
contract DeployHoodi is HoodiStand {
    uint256 internal salt;
    ISafe internal committee;
    ISafe internal emergency;
    ISafe internal asset;
    ISafe internal orders;
    ISafe internal firstLoss;
    IRoles internal operator;
    IRoles internal safety;
    IRoles internal ordersRoles;
    IRoles internal firstLossRoles;

    function _safe(uint256 nonce) internal returns (ISafe safe) {
        address[] memory owners = new address[](1);
        owners[0] = sender;
        bytes memory init =
            abi.encodeCall(ISafe.setup, (owners, 1, address(0), "", address(0), address(0), 0, payable(address(0))));
        safe = ISafe(
            payable(ISafeProxyFactory(dependency("safeProxyFactory"))
                    .createProxyWithNonce(dependency("safe15"), init, nonce))
        );
    }

    function _modifier(ISafe safe, uint256 nonce) internal returns (IRoles roles) {
        bytes memory init = abi.encodeCall(IRoles.setUp, (abi.encode(address(safe), address(safe), address(safe))));
        roles = IRoles(
            IModuleProxyFactory(dependency("moduleProxyFactory")).deployModule(dependency("roles"), init, nonce)
        );
        _exec(safe, address(safe), abi.encodeCall(ISafe.enableModule, (address(roles))));
    }

    /// The Roles mastercopy or one of its two linked libraries, at its mainnet and Sepolia address,
    /// from the same singleton-factory call.
    function _singleton(string memory name) internal {
        if (dependency(name).code.length == 0) {
            bytes memory initCode = vm.parseBytes(vm.readFile(string.concat("script/hoodi/", name, ".hex")));
            string memory entry = string.concat(".contracts.", name);
            require(
                keccak256(initCode) == vm.parseJsonBytes32(network, string.concat(entry, ".initCodeHash")),
                "Init code changed"
            );
            address created = ISingletonFactory(dependency("singletonFactory"))
                .deploy(initCode, vm.parseJsonBytes32(network, string.concat(entry, ".salt")));
            require(created == dependency(name), "Singleton address differs");
        }
        _checkHash(name);
    }

    function run() external {
        _start();
        salt = vm.envOr("HOODI_SALT", uint256(20261202));
        string[7] memory names = [
            "safe15",
            "safeProxyFactory",
            "moduleProxyFactory",
            "singletonFactory",
            "easyTrack",
            "evmScriptExecutor",
            "voting"
        ];
        for (uint256 i; i < names.length; ++i) {
            _checkHash(names[i]);
        }
        vm.startBroadcast(sender);
        _singleton("integrity");
        _singleton("packer");
        _singleton("roles");
        committee = _safe(salt);
        emergency = _safe(salt + 1);
        asset = _safe(salt + 2);
        orders = _safe(salt + 3);
        firstLoss = _safe(salt + 4);
        operator = _modifier(asset, salt);
        safety = _modifier(asset, salt + 1);
        ordersRoles = _modifier(orders, salt + 2);
        firstLossRoles = _modifier(firstLoss, salt + 3);
        vm.stopBroadcast();
        _manifest();
    }

    function _manifest() internal {
        string memory f = "factoryInputs";
        vm.serializeAddress(f, "TRUSTED_CALLER", address(committee));
        vm.serializeAddress(f, "EVM_SCRIPT_EXECUTOR", dependency("evmScriptExecutor"));
        vm.serializeAddress(f, "EMERGENCY_SAFE", address(emergency));
        vm.serializeAddress(f, "VOTING", dependency("voting"));
        vm.serializeAddress(f, "OPERATOR_MODIFIER", address(operator));
        vm.serializeAddress(f, "SAFETY_MODIFIER", address(safety));
        vm.serializeAddress(f, "ORDERS_MODIFIER", address(ordersRoles));
        string memory inputs = vm.serializeAddress(f, "FIRST_LOSS_MODIFIER", address(firstLossRoles));

        string memory k = "hoodi";
        vm.serializeString(k, "network", "hoodi");
        vm.serializeUint(k, "chainId", block.chainid);
        vm.serializeUint(k, "deploymentSalt", salt);
        vm.serializeUint(k, "deployBlock", block.number);
        vm.serializeAddress(k, "deployer", sender);
        vm.serializeAddress(k, "voting", dependency("voting"));
        vm.serializeAddress(k, "easyTrack", dependency("easyTrack"));
        vm.serializeAddress(k, "evmScriptExecutor", dependency("evmScriptExecutor"));
        vm.serializeAddress(k, "rolesMastercopy", dependency("roles"));
        vm.serializeAddress(k, "committeeSafe", address(committee));
        vm.serializeAddress(k, "emergencySafe", address(emergency));
        vm.serializeAddress(k, "assetSafe", address(asset));
        vm.serializeAddress(k, "ordersSafe", address(orders));
        vm.serializeAddress(k, "firstLossSafe", address(firstLoss));
        vm.serializeAddress(k, "operatorModifier", address(operator));
        vm.serializeAddress(k, "safetyModifier", address(safety));
        vm.serializeAddress(k, "ordersModifier", address(ordersRoles));
        vm.serializeAddress(k, "firstLossModifier", address(firstLossRoles));
        string memory output = vm.serializeString(k, "factoryInputs", inputs);
        string memory file = vm.envOr("HOODI_MANIFEST", string("cache/hoodi/manifest.json"));
        vm.writeFile(file, output);
        console2.log("TEST ONLY: every Safe is 1/1, owned by", sender);
        console2.log("Hoodi manifest:", file);
    }
}
