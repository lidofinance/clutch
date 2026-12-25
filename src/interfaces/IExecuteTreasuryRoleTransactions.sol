// SPDX-License-Identifier: AGPL-3.0-or-later
pragma solidity >=0.8.24 <0.9.0;

/// @dev The build of Easy Track's ExecuteTreasuryRoleTransactions factory in the lib/easy-track submodule,
///      with Easy Track's own compiler settings. `just factory` writes it.
string constant EXECUTE_TREASURY_ROLE_TRANSACTIONS_ARTIFACT =
    "lib/easy-track/out/ExecuteTreasuryRoleTransactions.sol/ExecuteTreasuryRoleTransactions.json";

/// @dev The calls that Clutch makes to Easy Track's ExecuteTreasuryRoleTransactions factory. The factory's code
///      and tests live in the Easy Track repository only.
interface IExecuteTreasuryRoleTransactions {
    struct Write {
        address modifier_;
        bytes32 role;
        address to;
        bytes data;
    }

    struct Config {
        address trustedCaller;
        address easyTrack;
        address emergencySafe;
        address voting;
        address operatorModifier;
        address safetyModifier;
        address ordersModifier;
        address firstLossModifier;
    }

    event CounterRaised(uint256 counter, address indexed caller);
    event PolicyVersionRaised(uint256 policyVersion);

    function MAX_WRITES() external view returns (uint256);
    function trustedCaller() external view returns (address);
    function easyTrack() external view returns (address);
    function emergencySafe() external view returns (address);
    function voting() external view returns (address);
    function operatorModifier() external view returns (address);
    function safetyModifier() external view returns (address);
    function ordersModifier() external view returns (address);
    function firstLossModifier() external view returns (address);
    function counter() external view returns (uint256);
    function policyVersion() external view returns (uint256);

    function createEVMScript(address creator, bytes calldata evmScriptCallData) external view returns (bytes memory);
    function applyMotion(bytes calldata evmScriptCallData) external;
    function raiseCounter() external;
    function decodeEVMScriptCallData(bytes calldata evmScriptCallData)
        external
        pure
        returns (uint256 motionCounter, uint256 motionPolicyVersion, Write[] memory writes);
    function addressBook() external view returns (bytes memory);
}
