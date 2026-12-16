// SPDX-License-Identifier: AGPL-3.0-or-later
pragma solidity >=0.8.24 <0.9.0;

import {ISafe} from "../src/interfaces/ISafe.sol";
import {IRoles} from "../src/interfaces/IRoles.sol";
import {
    IERC20,
    IStETH,
    IWstETH,
    IWETH,
    IERC4626,
    IDaiUsds,
    IWithdrawalQueue,
    ILidoEarnDepositQueue
} from "../src/interfaces/Tokens.sol";
import {MockAragonAgent} from "../src/mocks/MockAragonAgent.sol";
import {MockEasyTrack} from "../src/mocks/MockEasyTrack.sol";
import {MockEVMScriptExecutor} from "../src/mocks/MockEVMScriptExecutor.sol";

import {Call, SafeExec, EVMScriptLib} from "../src/exec/SafeExec.sol";
import {ClutchFixture} from "./utils/Fixture.sol";
import {MotionCalls} from "./utils/MotionCalls.sol";

/// @title Drills — the dry-run drill suite, executed against a pinned
///        mainnet fork. D1 governance through the mock Easy Track; D2 the
///        direct DAO path; D3 operator lifecycle; D4 the emergency role and
///        its switch; D5 budgets; D6 adversarial cases and the launch scope.
contract Drills is ClutchFixture {
    // Outside the launch scope (ADR 007, ADR 011). Only the negative drills use them.
    address internal constant AAVE_V3_POOL = 0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2;
    address internal constant SDAI = 0x83F20F44975D03b1b09e64809B757c47f942BEeA;
    address internal constant COW_SETTLEMENT = 0x9008D19f58AAbD9eD0D60971565AA8510560ab41;
    address internal constant COW_VAULT_RELAYER = 0xC92E8bdf79f0507f65a392b0ab4667716BFE0110;

    // Safe storage slots: keccak256 of "fallback_manager.handler.address",
    // "guard_manager.guard.address" and "module_manager.module_guard.address".
    bytes32 internal constant FALLBACK_HANDLER_SLOT = 0x6c9a6c4a39284e37ed1cf53d337577d14212a4870fb976a4366c693b939918d5;
    bytes32 internal constant GUARD_SLOT = 0x4a204f620c8c5ccdca3fd54d003badd85ba500436a431f0cbda4f558c93c34c8;
    bytes32 internal constant MODULE_GUARD_SLOT = 0xb104e0b93118902c651344349b610029d694cfdec91c589c91ebafbcd0289947;


    // Errors of the deployed Roles modifier: a refused permission; a member
    // that does not hold the role key; a caller that holds no role there.
    bytes4 internal constant CONDITION_VIOLATION = 0xd0a9bf58;
    bytes4 internal constant NO_MEMBERSHIP = 0xfd8e9f28;
    bytes4 internal constant NOT_AUTHORIZED = 0x4a0bfec1;

    // ------------------------------------------------------------------
    // helpers
    // ------------------------------------------------------------------
    function _op(address to, bytes memory data) internal {
        _opValue(to, 0, data);
    }

    function _opValue(address to, uint256 value, bytes memory data) internal {
        vm.prank(operatorSafe);
        (bool ok, bytes memory ret) = address(roles).call(
            abi.encodeCall(
                IRoles.execTransactionWithRole, (to, value, data, 0, OPERATOR, true)
            )
        );
        if (!ok) {
            if (ret.length >= 4 && bytes4(ret) == CONDITION_VIOLATION) {
                (uint8 st, bytes32 info) = abi.decode(_slice4(ret), (uint8, bytes32));
                revert(string(abi.encodePacked("ConditionViolation status=", vm.toString(st), " info=", vm.toString(uint256(info)))));
            }
            assembly {
                revert(add(ret, 32), mload(ret))
            }
        }
    }

    function _slice4(bytes memory d) internal pure returns (bytes memory) {
        bytes memory o = new bytes(d.length - 4);
        for (uint256 i = 4; i < d.length; i++) o[i - 4] = d[i];
        return o;
    }

    function _opRevert(address to, bytes memory data) internal {
        _opValueRevert(to, 0, data);
    }

    /// @dev The modifier itself must refuse the call. A revert inside the
    ///      protocol would not show that the permission binds.
    function _opValueRevert(address to, uint256 value, bytes memory data) internal {
        vm.prank(operatorSafe);
        (bool ok, bytes memory ret) = address(roles).call(
            abi.encodeCall(
                IRoles.execTransactionWithRole, (to, value, data, 0, OPERATOR, true)
            )
        );
        assertFalse(ok, "the operator call must be refused");
        assertEq(bytes4(ret), CONDITION_VIOLATION, "the modifier, not the protocol, must refuse it");
    }

    function _em(address to, bytes memory data) internal {
        _emValue(to, 0, data);
    }

    function _emValue(address to, uint256 value, bytes memory data) internal {
        vm.prank(emergencySafe);
        bool ok = safety.execTransactionWithRole(to, value, data, 0, EMERGENCY, true);
        assertTrue(ok, "emergency call failed");
    }

    function _emRevert(address to, bytes memory data) internal {
        _emValueRevert(to, 0, data);
    }

    function _emValueRevert(address to, uint256 value, bytes memory data) internal {
        vm.prank(emergencySafe);
        (bool ok, bytes memory ret) = address(safety).call(
            abi.encodeCall(
                IRoles.execTransactionWithRole, (to, value, data, 0, EMERGENCY, true)
            )
        );
        assertFalse(ok, "the emergency call must be refused");
        assertEq(bytes4(ret), CONDITION_VIOLATION, "the modifier, not the protocol, must refuse it");
    }

    function _approve(address spender, uint256 amount) internal pure returns (bytes memory) {
        return abi.encodeCall(IERC20.approve, (spender, amount));
    }

    // ------------------------------------------------------------------
    // D1: the four kinds of permission change through the mock Easy Track
    // motion path. Motions act as the governance role on the modifier; the
    // script executor holds no Agent authority, as at the fork block.
    // ------------------------------------------------------------------
    function _rc(bytes memory data) internal view returns (Call memory) {
        return Call({to: address(roles), data: data});
    }

    function _motionEnact(Call[] memory calls) internal {
        bytes memory script = EVMScriptLib.buildAsGovernance(roles, GOVERNANCE, calls);
        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), script);
        vm.warp(block.timestamp + 3 days + 1);
        easyTrack.enactMotion(id, script);
    }

    function test_D1_change_type_1_asset() public {
        // Add a spender: a full replacement scope for wstETH approvals keeps
        // the earnETH queue under its key and adds a new spender with a
        // fixed ceiling. The replacement must not drop or widen anything
        // else; the negative checks assert that.
        address newSpender = address(0xdEaD);
        Call[] memory calls = new Call[](1);
        calls[0] = MotionCalls.opApprove(
            address(roles),
            a.wsteth,
            MotionCalls.spenders(
                MotionCalls.keyed(a.earnEthDepositQueue, K_EARN_ETH),
                MotionCalls.capped(newSpender, 10 ether)
            )
        );
        _motionEnact(calls);

        // the new spender works, and the old one still works
        _op(a.wsteth, _approve(newSpender, 1 ether));
        _op(a.wsteth, _approve(a.earnEthDepositQueue, 0.5 ether));
        // nothing else widened: the ceiling binds and an unlisted spender is denied
        _opRevert(a.wsteth, _approve(newSpender, 10 ether));
        _opRevert(a.wsteth, _approve(attacker, 1));
    }

    function test_D1_change_type_2_target() public {
        // Add a protocol target: grant the operator a function on a fresh
        // target; remove it again with revokeTarget and prove removal.
        address newTarget = address(0xBEEF);
        Call[] memory add = new Call[](2);
        add[0] = _rc(abi.encodeCall(IRoles.scopeTarget, (OPERATOR, newTarget)));
        add[1] = _rc(
            abi.encodeCall(
                IRoles.allowFunction, (OPERATOR, newTarget, IERC20.approve.selector, 0)
            )
        );
        _motionEnact(add);

        Call[] memory remove = new Call[](1);
        remove[0] = _rc(abi.encodeCall(IRoles.revokeTarget, (OPERATOR, newTarget)));
        _motionEnact(remove);

        // removal cannot have widened anything else: the operator's wstETH
        // spender still works and only that one
        _op(a.wsteth, _approve(a.earnEthDepositQueue, 0.5 ether));
        _opRevert(a.wsteth, _approve(attacker, 1));
    }

    function test_D1_change_type_3_selector() public {
        // Add a function selector on an existing target, then remove it with
        // revokeFunction.
        Call[] memory add = new Call[](1);
        add[0] = _rc(
            abi.encodeCall(
                IRoles.allowFunction, (OPERATOR, a.wsteth, IERC20.symbol.selector, 0)
            )
        );
        _motionEnact(add);
        _op(a.wsteth, abi.encodeCall(IERC20.symbol, ()));

        Call[] memory remove = new Call[](1);
        remove[0] = _rc(
            abi.encodeCall(
                IRoles.revokeFunction, (OPERATOR, a.wsteth, IERC20.symbol.selector)
            )
        );
        _motionEnact(remove);
        _opRevert(a.wsteth, abi.encodeCall(IERC20.symbol, ()));
    }

    function test_D1_change_type_4_parameter_constraint() public {
        // Change a bound inside an allowed function: tighten the sUSDS budget
        // and prove that the old bound no longer admits the previous amount.
        Call[] memory tighten = new Call[](1);
        tighten[0] = _rc(
            abi.encodeCall(
                IRoles.setAllowance,
                (K_SUSDS, 100e18, 100e18, 100e18, 30 days, uint64(0))
            )
        );
        _motionEnact(tighten);
        // 90e18 fits the tightened budget; another 150e18 exceeds it
        _op(a.usds, _approve(a.susds, 90e18));
        _opRevert(a.usds, _approve(a.susds, 150e18));
    }

    /// @dev OD-08: a budget motion cannot set a refill period below 30 days.
    function test_D1_budget_motion_cannot_shorten_the_refill_period() public {
        Call[] memory calls = new Call[](1);
        calls[0] = _rc(
            abi.encodeCall(
                IRoles.setAllowance,
                (K_SUSDS, 100e18, 100e18, 100e18, 30 days - 1, uint64(0))
            )
        );
        bytes memory script = EVMScriptLib.buildAsGovernance(roles, GOVERNANCE, calls);
        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), script);
        vm.warp(block.timestamp + 3 days + 1);
        vm.expectRevert();
        easyTrack.enactMotion(id, script);
    }

    function test_D1_objection_rejection() public {
        Call[] memory calls = new Call[](1);
        calls[0] = _rc(
            abi.encodeCall(
                IRoles.allowFunction, (OPERATOR, a.wsteth, IWstETH.wrap.selector, 0)
            )
        );
        bytes memory script = EVMScriptLib.buildAsGovernance(roles, GOVERNANCE, calls);
        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), script);
        vm.prank(whale);
        easyTrack.object(id);
        (,,,,,,, uint256 status) = _motion(id);
        assertEq(uint256(status), 1, "motion should be rejected");
        vm.expectRevert();
        easyTrack.enactMotion(id, script);
    }

    /// @dev Governance-encoding parity. Builds a CallsScript in the exact
    ///      production wire format of EVMScriptCreator @ 3183d1f6 —
    ///      [spec(4)][to(20)][uint32 len][calldata], len covering selector and
    ///      args — and drives it through the mock executor. A harness with a
    ///      32-byte length field would only prove that the mock agrees with
    ///      itself.
    function test_D1_production_callscript_encoding_accepted() public {
        vm.prank(principal);
        agent.permitRunner(address(executor));
        bytes memory inner = abi.encodeCall(MockAragonAgent.canForward, (address(executor), ""));
        bytes memory innerScript = _callsScript(address(agent), inner);
        bytes memory outer = abi.encodeCall(MockAragonAgent.forward, (innerScript));
        bytes memory blob = _callsScript(address(agent), outer);

        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), blob);
        vm.warp(block.timestamp + 3 days + 1);
        easyTrack.enactMotion(id, blob);
    }

    /// @dev A 32-byte length field is not the production format. Production
    ///      never emits it and the executor must reject it.
    function test_D1_nonstandard_length_encoding_rejected() public {
        bytes memory inner = abi.encodeCall(MockAragonAgent.canForward, (address(executor), ""));
        bytes memory bad = abi.encodePacked(
            bytes4(0x00000001), bytes20(address(agent)), bytes32(inner.length), inner
        );
        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), bad);
        vm.warp(block.timestamp + 3 days + 1);
        vm.expectRevert();
        easyTrack.enactMotion(id, bad);
    }

    /// @dev A truncated length must not read past the script.
    function test_D1_malformed_length_rejected() public {
        bytes memory inner = abi.encodeCall(MockAragonAgent.canForward, (address(executor), ""));
        bytes memory bad = abi.encodePacked(
            bytes4(0x00000001), bytes20(address(agent)), uint32(inner.length + 64), inner
        );
        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), bad);
        vm.warp(block.timestamp + 3 days + 1);
        vm.expectRevert();
        easyTrack.enactMotion(id, bad);
    }

    /// @dev Several calls in one script, the normal factory output shape.
    function test_D1_multi_call_script_executes_in_order() public {
        address dummyA = address(0xdEaD);
        address dummyB = address(0xbEEF);
        Call[] memory calls = new Call[](2);
        calls[0] = MotionCalls.opApprove(
            address(roles), a.wsteth, MotionCalls.spenders(MotionCalls.capped(dummyA, type(uint256).max))
        );
        calls[1] = MotionCalls.opApprove(
            address(roles), a.steth, MotionCalls.spenders(MotionCalls.capped(dummyB, type(uint256).max))
        );
        bytes memory script = EVMScriptLib.buildAsGovernance(roles, GOVERNANCE, calls);
        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), script);
        vm.warp(block.timestamp + 3 days + 1);
        easyTrack.enactMotion(id, script);
        _op(a.wsteth, _approve(dummyA, 1 ether));
        _op(a.steth, _approve(dummyB, 1 ether));
        assertEq(IERC20(a.wsteth).allowance(address(safe), dummyA), 1 ether);
    }

    /// @dev Stale-script rejection. Production regenerates the script from
    ///      the re-supplied factory call data and compares it with the hash
    ///      recorded at creation, so a substituted script cannot enact.
    function test_D1_substituted_script_rejected_at_enactment() public {
        Call[] memory good = new Call[](1);
        good[0] = MotionCalls.opApprove(
            address(roles), a.wsteth, MotionCalls.spenders(MotionCalls.capped(address(0xdEaD), type(uint256).max))
        );
        bytes memory goodScript = EVMScriptLib.buildAsGovernance(roles, GOVERNANCE, good);

        Call[] memory evil = new Call[](1);
        evil[0] = MotionCalls.opApprove(
            address(roles), a.wsteth, MotionCalls.spenders(MotionCalls.capped(attacker, type(uint256).max))
        );
        bytes memory evilScript = EVMScriptLib.buildAsGovernance(roles, GOVERNANCE, evil);

        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), goodScript);
        vm.warp(block.timestamp + 3 days + 1);
        vm.expectRevert(bytes("ET: unexpected evm script"));
        easyTrack.enactMotion(id, evilScript);
        easyTrack.enactMotion(id, goodScript);
    }

    function _callsScript(address to, bytes memory data) internal pure returns (bytes memory) {
        return abi.encodePacked(bytes4(0x00000001), bytes20(to), uint32(data.length), data);
    }

    function _motion(uint256 id)
        internal
        view
        returns (
            address creator,
            address f,
            bytes memory cd,
            bytes32 scriptHash,
            uint256 startDate,
            uint256 snapshot,
            uint256 objections,
            uint256 status
        )
    {
        MockEasyTrack.Motion memory m = easyTrack.getMotion(id);
        return (
            m.creator,
            m.evmScriptFactory,
            m.evmScriptCallData,
            m.evmScriptHash,
            m.startDate,
            m.snapshotDate,
            m.objectionsAmount,
            uint8(m.status)
        );
    }

    function test_D2_direct_DAO_path() public {
        // the same change applied directly by the owner, no Easy Track.
        // NOTE: this drill intentionally replaces a scoped approve with an
        // unscoped allowFunction. It shows that a function has one scope and
        // the last write wins. Owner actions must emit full replacement
        // scopes, exactly like the Easy Track factories.
        vm.startPrank(principal);
        SafeExec.execAsOwner(
            voting,
            safe,
            address(roles),
            abi.encodeCall(
                IRoles.allowFunction,
                (OPERATOR, a.wsteth, IERC20.approve.selector, 0)
            )
        );
        vm.stopPrank();
        // now unconstrained approve on wstETH works for the operator
        _op(a.wsteth, _approve(address(0xbee5), 5));
        assertEq(IERC20(a.wsteth).allowance(address(safe), address(0xbee5)), 5);
    }

    // ------------------------------------------------------------------
    // D3: operator lifecycle on real mainnet contracts
    // ------------------------------------------------------------------
    function test_D3_operator_lifecycle() public {
        // sUSDS: the approval spends its key; deposit to the avatar, redeem back
        deal(a.usds, address(safe), 1_000e18);
        _op(a.usds, _approve(a.susds, 400e18));
        _op(a.susds, abi.encodeCall(IERC4626.deposit, (400e18, address(safe))));
        uint256 shares = IERC20(a.susds).balanceOf(address(safe));
        assertGt(shares, 0, "no sUSDS");
        _op(a.susds, abi.encodeCall(IERC4626.redeem, (shares, address(safe), address(safe))));
        assertEq(IERC20(a.susds).balanceOf(address(safe)), 0);

        // staking: ETH -> stETH, minted to the Asset Safe (OD-20)
        vm.deal(address(safe), 2 ether);
        _opValue(a.steth, 1 ether, abi.encodeCall(IStETH.submit, (address(0))));
        uint256 st = IERC20(a.steth).balanceOf(address(safe));
        assertApproxEqAbs(st, 1 ether, 2, "staking must mint stETH to the Asset Safe");

        // stETH -> wstETH under the fixed ceiling, and back
        _op(a.steth, _approve(a.wsteth, st));
        _op(a.wsteth, abi.encodeCall(IWstETH.wrap, (st)));
        uint256 w = IERC20(a.wsteth).balanceOf(address(safe));
        assertGt(w, 0, "no wstETH");
        _op(a.wsteth, abi.encodeCall(IWstETH.unwrap, (w)));
        assertGt(IERC20(a.steth).balanceOf(address(safe)), 0);

        // WETH: wrap the remaining ETH and unwrap it again
        _opValue(a.weth, 1 ether, abi.encodeCall(IWETH.deposit, ()));
        assertEq(IERC20(a.weth).balanceOf(address(safe)), 1 ether);
        _op(a.weth, abi.encodeCall(IWETH.withdraw, (1 ether)));
        assertEq(IERC20(a.weth).balanceOf(address(safe)), 0);
        assertEq(address(safe).balance, 1 ether, "WETH must pay the Asset Safe");
    }

    /// @dev OD-22: DAI earns through Sky's DAI–USDS converter, one to one,
    ///      with the receiver pinned to the Asset Safe and a fixed ceiling on
    ///      both approvals (ADR 011, owed fork tests).
    function test_D3_dai_usds_conversion_pays_the_asset_safe() public {
        deal(a.dai, address(safe), 1_000e18);
        _op(a.dai, _approve(a.daiUsds, 600e18));
        _op(a.daiUsds, abi.encodeCall(IDaiUsds.daiToUsds, (address(safe), 600e18)));
        assertEq(IERC20(a.usds).balanceOf(address(safe)), 600e18, "one to one, to the Asset Safe");
        assertEq(IERC20(a.dai).balanceOf(address(safe)), 400e18);

        _op(a.usds, _approve(a.daiUsds, 200e18));
        _op(a.daiUsds, abi.encodeCall(IDaiUsds.usdsToDai, (address(safe), 200e18)));
        assertEq(IERC20(a.dai).balanceOf(address(safe)), 600e18);
        assertEq(IERC20(a.usds).balanceOf(address(safe)), 400e18);

        // any other receiver is refused, in both directions
        _opRevert(a.daiUsds, abi.encodeCall(IDaiUsds.daiToUsds, (attacker, 1e18)));
        _opRevert(a.daiUsds, abi.encodeCall(IDaiUsds.usdsToDai, (attacker, 1e18)));

        // an approval at or above the ceiling is refused; below it, and zero, pass
        _opRevert(a.dai, _approve(a.daiUsds, SIZE_STANDIN_USD));
        _opRevert(a.usds, _approve(a.daiUsds, SIZE_STANDIN_USD));
        _op(a.dai, _approve(a.daiUsds, SIZE_STANDIN_USD - 1));
        _op(a.dai, _approve(a.daiUsds, 0));
    }

    /// @dev ADR 007 decision 27: the withdrawal queue left the design on
    ///      2026-10-08. Neither the operator nor the emergency role can
    ///      approve the queue, request a withdrawal or claim one. WETH is
    ///      bought in CoW orders instead, and staking stays.
    function test_D3_withdrawal_queue_is_out_of_scope() public {
        vm.deal(address(safe), 1 ether);
        _opValue(a.steth, 1 ether, abi.encodeCall(IStETH.submit, (address(0))));
        assertGt(IERC20(a.steth).balanceOf(address(safe)), 0.99 ether, "staking stays");

        // no approval to the queue, of any size
        _opRevert(a.steth, _approve(a.withdrawalQueue, 1));
        uint256[] memory amounts = new uint256[](1);
        amounts[0] = 0.5 ether;
        _opRevert(a.withdrawalQueue, abi.encodeCall(IWithdrawalQueue.requestWithdrawals, (amounts, address(safe))));
        uint256[] memory ids = new uint256[](1);
        uint256[] memory hints = new uint256[](1);
        _opRevert(a.withdrawalQueue, abi.encodeCall(IWithdrawalQueue.claimWithdrawals, (ids, hints)));
        _emRevert(a.withdrawalQueue, abi.encodeCall(IWithdrawalQueue.claimWithdrawals, (ids, hints)));
    }

    function test_D3_operator_cannot_route_around_avatar() public {
        deal(a.usds, address(safe), 1_000e18);
        _op(a.usds, _approve(a.susds, 100e18));
        // a deposit, redeem or withdraw that pays anyone but the avatar is refused
        _opRevert(a.susds, abi.encodeCall(IERC4626.deposit, (100e18, attacker)));
        _op(a.susds, abi.encodeCall(IERC4626.deposit, (100e18, address(safe))));
        uint256 shares = IERC20(a.susds).balanceOf(address(safe));
        _opRevert(a.susds, abi.encodeCall(IERC4626.redeem, (shares, attacker, address(safe))));
        _opRevert(a.susds, abi.encodeCall(IERC4626.withdraw, (1e18, attacker, address(safe))));
        // conversions, withdrawal requests and Earn claims pay only the avatar
        _opRevert(a.daiUsds, abi.encodeCall(IDaiUsds.daiToUsds, (attacker, 1e18)));
        uint256[] memory amounts = new uint256[](1);
        amounts[0] = 1e17;
        _opRevert(a.withdrawalQueue, abi.encodeCall(IWithdrawalQueue.requestWithdrawals, (amounts, attacker)));
        _opRevert(a.earnUsdDepositQueue, abi.encodeCall(ILidoEarnDepositQueue.claim, (attacker)));
        // staking takes no referral
        vm.deal(address(safe), 1 ether);
        _opValueRevert(a.steth, 1 ether, abi.encodeCall(IStETH.submit, (attacker)));
        // plain transfers, of a token or of ETH, are not in the permission set at all
        _opRevert(a.usdc, abi.encodeCall(IERC20.transfer, (attacker, 1e6)));
        _opRevert(a.weth, abi.encodeCall(IERC20.transfer, (attacker, 1)));
        _opValueRevert(attacker, 1 ether, "");
    }

    /// @dev Earn deposits. The approval to the queue spends the earnUSD key,
    ///      so the deposit call carries no budget (OD-08). The queue itself
    ///      may still refuse a deposit for protocol reasons (allowlist, queue
    ///      state); that is outside the policy by design.
    function test_D3b_earn_deposit_policy_layer() public {
        deal(a.usdc, address(safe), 1_000e6);
        // an approval beyond the key is refused at the Roles layer
        _opRevert(a.usdc, _approve(a.earnUsdDepositQueue, 600e6));
        _op(a.usdc, _approve(a.earnUsdDepositQueue, 400e6));
        bytes32[] memory noProof = new bytes32[](0);
        vm.prank(operatorSafe);
        (bool authorized,) = address(roles).call(
            abi.encodeCall(
                IRoles.execTransactionWithRole,
                (
                    a.earnUsdDepositQueue,
                    0,
                    abi.encodeCall(ILidoEarnDepositQueue.deposit, (uint224(400e6), address(0), noProof)),
                    0,
                    OPERATOR,
                    false
                )
            )
        );
        // authorized=false only if the ROLES layer rejected the shape
        assertTrue(authorized, "Roles layer rejected a policy-conformant earn deposit");
    }

    // ------------------------------------------------------------------
    // D4: emergency drill
    // ------------------------------------------------------------------
    function test_D4_emergency_flow() public {
        deal(a.usds, address(safe), 500e18);
        _op(a.usds, _approve(a.susds, 500e18));
        _op(a.susds, abi.encodeCall(IERC4626.deposit, (200e18, address(safe))));

        // 1. block the operator: revokeTarget on sUSDS (roleKey pinned)
        _em(address(roles), abi.encodeCall(IRoles.revokeTarget, (OPERATOR, a.susds)));
        _opRevert(a.susds, abi.encodeCall(IERC4626.deposit, (100e18, address(safe))));

        // 2. zero the standing approval
        _em(a.usds, _approve(a.susds, 0));
        assertEq(IERC20(a.usds).allowance(address(safe), a.susds), 0);

        // 3. exit the position to the avatar
        uint256 shares = IERC20(a.susds).balanceOf(address(safe));
        _em(a.susds, abi.encodeCall(IERC4626.redeem, (shares, address(safe), address(safe))));
        assertEq(IERC20(a.susds).balanceOf(address(safe)), 0);

        // 4. return to treasury: transfer pinned to the Agent literal
        uint256 bal = IERC20(a.usds).balanceOf(address(safe));
        _em(a.usds, abi.encodeCall(IERC20.transfer, (address(agent), bal)));
        assertEq(IERC20(a.usds).balanceOf(address(agent)), bal);
        // any other destination is denied
        _emRevert(a.usds, abi.encodeCall(IERC20.transfer, (attacker, 1)));
    }

    /// @dev OD-20: in an emergency, WETH goes through stETH. The emergency
    ///      role unwraps WETH, stakes the ETH and sends the stETH to the
    ///      Agent. WETH pays out with a transfer that forwards only 2,300 gas,
    ///      so the drill also shows that the Asset Safe accepts it.
    function test_D4_emergency_weth_route_to_agent() public {
        vm.deal(address(safe), 2 ether);
        _opValue(a.weth, 2 ether, abi.encodeCall(IWETH.deposit, ()));

        _em(a.weth, abi.encodeCall(IWETH.withdraw, (1 ether)));
        assertEq(address(safe).balance, 1 ether, "WETH's 2,300-gas transfer must reach the Asset Safe");
        _emValue(a.steth, 1 ether, abi.encodeCall(IStETH.submit, (address(0))));
        uint256 st = IERC20(a.steth).balanceOf(address(safe));
        _em(a.steth, abi.encodeCall(IERC20.transfer, (address(agent), st)));
        assertApproxEqAbs(IERC20(a.steth).balanceOf(address(agent)), 1 ether, 3);

        // WETH can also go to the Agent as it is
        _em(a.weth, abi.encodeCall(IERC20.transfer, (address(agent), 1 ether)));
        assertEq(IERC20(a.weth).balanceOf(address(agent)), 1 ether);

        // the emergency role's staking takes no referral either
        vm.deal(address(safe), 1 ether);
        _emValueRevert(a.steth, 1 ether, abi.encodeCall(IStETH.submit, (attacker)));
    }

    /// @dev With two modules enabled the linked-list predecessor is no longer
    ///      the sentinel, so it must be resolved from the Safe.
    function _prevModule(address module) internal view returns (address) {
        (address[] memory mods,) = safe.getModulesPaginated(SENTINEL, 10);
        address prev = SENTINEL;
        for (uint256 i = 0; i < mods.length; i++) {
            if (mods[i] == module) return prev;
            prev = mods[i];
        }
        revert("module not enabled");
    }

    /// @dev The switch: the emergency role disables the operator modifier,
    ///      with the module argument pinned (ADR 005, decision 25). Recovery
    ///      survives on the safety modifier, which the switch cannot reach.
    ///      No emergency body enables the modifier again (decision 26); the
    ///      owner path can, and so can a restart motion (ADR 013, decision 12).
    function test_D4_the_switch_is_the_emergency_role_s_and_pinned() public {
        bytes memory off = abi.encodeCall(ISafe.disableModule, (_prevModule(address(roles)), address(roles)));
        // the operator does not hold it
        _opRevert(address(safe), off);
        // the emergency role cannot point it at some other module
        _emRevert(address(safe), abi.encodeCall(ISafe.disableModule, (SENTINEL, address(0xdEaD))));
        // nor at the safety modifier: the pin is exact
        _emRevert(address(safe), abi.encodeCall(ISafe.disableModule, (_prevModule(address(safety)), address(safety))));
        // it can disable the operator modifier
        _em(address(safe), off);
        assertFalse(safe.isModuleEnabled(address(roles)), "operator modifier should be off");
        // the operator is dead: the Safe refuses a disabled module
        vm.prank(operatorSafe);
        vm.expectRevert(bytes("GS104"));
        roles.execTransactionWithRole(a.wsteth, 0, abi.encodeCall(IWstETH.wrap, (1 ether)), 0, OPERATOR, true);
        // but recovery survives, which is the point of the split
        assertTrue(safe.isModuleEnabled(address(safety)), "safety modifier must stay enabled");
        deal(a.usdc, address(safe), 10e6);
        _em(a.usdc, abi.encodeCall(IERC20.transfer, (address(agent), 1e6)));
        // the emergency role cannot restore what it stopped
        _emRevert(address(safe), abi.encodeCall(ISafe.enableModule, (address(roles))));
        // and the owner path restores it
        vm.startPrank(principal);
        SafeExec.execAsOwner(
            voting, safe, address(safe), abi.encodeCall(ISafe.enableModule, (address(roles)))
        );
        vm.stopPrank();
        assertTrue(safe.isModuleEnabled(address(roles)));
    }

    /// @dev The switch also freezes a queued motion: its write goes through
    ///      the disabled operator modifier, so its enactment fails, while
    ///      exits still work. A restart motion enables the modifier again,
    ///      through the Easy Track executor's restart role on the safety
    ///      modifier (ADR 013, decision 12). A motion does not expire, so the
    ///      restart would re-arm the queued motion here, where the pass-through
    ///      stand-in factory has no counter; with the treasury factory, the
    ///      counter that the emergency Safe raises at the stop fails it (INV-033,
    ///      Easy Track's `testFork_RevertWhen_CounterIsRaisedWhileMotionIsOpen`).
    function test_D4_the_switch_freezes_queued_motions_until_a_restart_motion() public {
        Call[] memory add = new Call[](1);
        add[0] = _rc(abi.encodeCall(IRoles.scopeTarget, (OPERATOR, address(0xBEEF))));
        bytes memory script = EVMScriptLib.buildAsGovernance(roles, GOVERNANCE, add);
        vm.prank(operatorSafe);
        uint256 id = easyTrack.createMotion(address(factory), script);

        _em(address(safe), abi.encodeCall(ISafe.disableModule, (_prevModule(address(roles)), address(roles))));
        vm.warp(block.timestamp + 3 days + 1);
        vm.expectRevert(
            abi.encodeWithSelector(
                MockEVMScriptExecutor.CallFailed.selector, 0, abi.encodeWithSignature("Error(string)", "GS104")
            )
        );
        easyTrack.enactMotion(id, script);

        // exits still work
        deal(a.usdc, address(safe), 10e6);
        _em(a.usdc, abi.encodeCall(IERC20.transfer, (address(agent), 1e6)));

        // a restart motion enables the modifier again, after its objection window
        Call[] memory restart = new Call[](1);
        restart[0] = Call({to: address(safe), data: abi.encodeCall(ISafe.enableModule, (address(roles)))});
        bytes memory restartScript = EVMScriptLib.buildAsGovernance(safety, RESTART, restart);
        vm.prank(operatorSafe);
        uint256 rid = easyTrack.createMotion(address(factory), restartScript);
        vm.warp(block.timestamp + 3 days + 1);
        easyTrack.enactMotion(rid, restartScript);
        assertTrue(safe.isModuleEnabled(address(roles)), "the restart motion enabled the operator modifier");
        // the operator acts again: an approval of zero is always allowed
        _op(a.usdc, _approve(a.earnUsdDepositQueue, 0));
    }

    /// @dev INV-035: the restart role, which only the Easy Track executor
    ///      holds, may only enable the operator modifier on the Asset Safe.
    ///      It cannot enable another module, and no other holder can use it.
    function test_D4_the_restart_role_enables_only_the_operator_modifier() public {
        _em(address(safe), abi.encodeCall(ISafe.disableModule, (_prevModule(address(roles)), address(roles))));
        bytes memory other = abi.encodeCall(ISafe.enableModule, (attacker));
        vm.prank(address(executor));
        (bool ok, bytes memory ret) = address(safety).call(
            abi.encodeCall(IRoles.execTransactionWithRole, (address(safe), 0, other, 0, RESTART, true))
        );
        assertFalse(ok, "another module stays off");
        assertEq(bytes4(ret), CONDITION_VIOLATION, "the modifier refuses another module");
        bytes memory on = abi.encodeCall(ISafe.enableModule, (address(roles)));
        address[2] memory others = [operatorSafe, emergencySafe];
        for (uint256 i = 0; i < others.length; i++) {
            vm.prank(others[i]);
            (ok,) = address(safety).call(
                abi.encodeCall(IRoles.execTransactionWithRole, (address(safe), 0, on, 0, RESTART, true))
            );
            assertFalse(ok, "only the executor holds the restart role");
        }
        vm.prank(address(executor));
        safety.execTransactionWithRole(address(safe), 0, on, 0, RESTART, true);
        assertTrue(safe.isModuleEnabled(address(roles)), "the executor's restart");
    }

    /// @dev INV-039 and ADR 014, decision 7: the insurance-funding role, which
    ///      only the Easy Track executor holds, moves a token from the Asset
    ///      Safe to the first-loss Safe and to no other receiver.
    function test_insurance_funding_pays_only_the_first_loss_safe() public {
        deal(a.usdc, address(safe), 10e6);
        bytes memory fund = abi.encodeCall(IERC20.transfer, (firstLossSafe, 4e6));

        // ADR 014, decision 11: the transfer spends the key derived for the token and the first-loss Safe,
        // so nothing moves before that budget is set
        vm.prank(address(executor));
        (bool early, bytes memory why) =
            address(roles).call(abi.encodeCall(IRoles.execTransactionWithRole, (a.usdc, 0, fund, 0, INSURANCE_FUNDING, true)));
        assertFalse(early, "no insurance money without a budget");
        assertEq(bytes4(why), CONDITION_VIOLATION, "the modifier refuses it");
        bytes32 key = bytes32(abi.encodePacked(bytes2("k:"), firstLossSafe, bytes10(bytes20(a.usdc))));
        vm.prank(address(safe));
        roles.setAllowance(key, 5e6, 5e6, 0, 30 days, 0);

        vm.prank(address(executor));
        roles.execTransactionWithRole(a.usdc, 0, fund, 0, INSURANCE_FUNDING, true);
        assertEq(IERC20(a.usdc).balanceOf(firstLossSafe), 4e6, "insurance money reached the first-loss Safe");
        vm.prank(address(executor));
        (bool above,) = address(roles).call(
            abi.encodeCall(IRoles.execTransactionWithRole, (a.usdc, 0, abi.encodeCall(IERC20.transfer, (firstLossSafe, 2e6)), 0, INSURANCE_FUNDING, true))
        );
        assertFalse(above, "no insurance money above the budget");
        address[2] memory receivers = [address(agent), attacker];
        for (uint256 i = 0; i < receivers.length; i++) {
            vm.prank(address(executor));
            (bool ok, bytes memory ret) = address(roles).call(
                abi.encodeCall(
                    IRoles.execTransactionWithRole,
                    (a.usdc, 0, abi.encodeCall(IERC20.transfer, (receivers[i], 1e6)), 0, INSURANCE_FUNDING, true)
                )
            );
            assertFalse(ok, "no other receiver");
            assertEq(bytes4(ret), CONDITION_VIOLATION, "the modifier refuses it");
        }
        vm.prank(operatorSafe);
        (bool okOp,) = address(roles).call(
            abi.encodeCall(
                IRoles.execTransactionWithRole,
                (a.usdc, 0, abi.encodeCall(IERC20.transfer, (firstLossSafe, 1e6)), 0, INSURANCE_FUNDING, true)
            )
        );
        assertFalse(okOp, "the committee's Safe does not hold the role");
    }

    /// @dev INV-038 and ADR 014, decision 9: the operator returns an order
    ///      token from the Asset Safe to the Aragon Agent, and to no other
    ///      receiver but the orders account.
    function test_operator_return_pays_only_the_agent() public {
        deal(a.usdc, address(safe), 10e6);
        uint256 before = IERC20(a.usdc).balanceOf(address(agent));
        vm.prank(operatorSafe);
        roles.execTransactionWithRole(a.usdc, 0, abi.encodeCall(IERC20.transfer, (address(agent), 4e6)), 0, OPERATOR, true);
        assertEq(IERC20(a.usdc).balanceOf(address(agent)) - before, 4e6, "the return reached the Agent");
        address[3] memory receivers = [attacker, firstLossSafe, operatorSafe];
        for (uint256 i = 0; i < receivers.length; i++) {
            vm.prank(operatorSafe);
            (bool ok, bytes memory ret) = address(roles).call(
                abi.encodeCall(
                    IRoles.execTransactionWithRole,
                    (a.usdc, 0, abi.encodeCall(IERC20.transfer, (receivers[i], 1e6)), 0, OPERATOR, true)
                )
            );
            assertFalse(ok, "no other receiver");
            assertEq(bytes4(ret), CONDITION_VIOLATION, "the modifier refuses it");
        }
    }

    // ------------------------------------------------------------------
    // D5: budgets. An approval spends the key of its spender; zero spends
    // nothing; deposits spend nothing (OD-08).
    // ------------------------------------------------------------------
    function test_D5_budget_enforcement_and_refill() public {
        // the earnUSD key holds 500 USDC at dry-run scale
        _op(a.usdc, _approve(a.earnUsdDepositQueue, 300e6));
        // a second approval spends again: 300 more exceeds the remaining 200
        _opRevert(a.usdc, _approve(a.earnUsdDepositQueue, 300e6));
        // zero is always allowed and spends nothing
        _op(a.usdc, _approve(a.earnUsdDepositQueue, 0));
        _op(a.usdc, _approve(a.earnUsdDepositQueue, 200e6));
        _opRevert(a.usdc, _approve(a.earnUsdDepositQueue, 1));
        _op(a.usdc, _approve(a.earnUsdDepositQueue, 0));
        // keys of other spenders are independent
        _op(a.usds, _approve(a.susds, 1_000e18));
        _op(a.wsteth, _approve(a.earnEthDepositQueue, 1e18));
        // refill after one period restores the key
        vm.warp(block.timestamp + 30 days + 1);
        (uint128 refill, uint128 maxRefill, uint64 period,,) = roles.allowances(K_EARN_USD);
        assertEq(uint256(refill), 500e6);
        assertEq(uint256(maxRefill), 500e6);
        assertEq(uint256(period), 30 days);
        _op(a.usdc, _approve(a.earnUsdDepositQueue, 450e6));
    }

    // ------------------------------------------------------------------
    // D6: adversarial
    // ------------------------------------------------------------------
    function test_D6_adversarial() public {
        // operator cannot reach Roles admin surface
        bytes32[] memory keys = new bytes32[](1);
        keys[0] = OPERATOR;
        bool[] memory member = new bool[](1);
        member[0] = true;
        _opRevert(
            address(roles), abi.encodeCall(IRoles.assignRoles, (attacker, keys, member))
        );
        _opRevert(
            address(roles),
            abi.encodeCall(IRoles.allowTarget, (OPERATOR, attacker, 0))
        );
        // operator cannot disable the Safe's modules
        _opRevert(
            address(safe), abi.encodeCall(ISafe.disableModule, (SENTINEL, address(roles)))
        );
        // emergency cannot widen: allowTarget on its own role is not granted
        _emRevert(
            address(roles),
            abi.encodeCall(IRoles.allowTarget, (EMERGENCY, attacker, 0))
        );
        // emergency cannot grant itself roles
        _emRevert(
            address(roles), abi.encodeCall(IRoles.assignRoles, (attacker, keys, member))
        );
        // emergency revokeTarget is pinned: cannot touch its own role
        _emRevert(
            address(roles), abi.encodeCall(IRoles.revokeTarget, (EMERGENCY, a.usdc))
        );
        // a random address cannot execute as either role
        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(NOT_AUTHORIZED, attacker));
        roles.execTransactionWithRole(
            a.wsteth, 0, abi.encodeCall(IWstETH.wrap, (1 ether)), 0, OPERATOR, true
        );
        // an unlisted spender is refused for every approvable token
        _opRevert(a.usdc, _approve(attacker, 1));
        _opRevert(a.usds, _approve(attacker, 1));
        _opRevert(a.steth, _approve(attacker, 1));
    }

    /// @dev INV-018: the operator holds only the operator key, and only on
    ///      the operator modifier.
    function test_D6_operator_holds_only_the_operator_key() public {
        bytes memory zero = _approve(a.earnUsdDepositQueue, 0);
        bytes32[2] memory foreign = [EMERGENCY, GOVERNANCE];
        for (uint256 i = 0; i < foreign.length; i++) {
            _assertRefusedAsNonMember(roles, foreign[i], zero, NO_MEMBERSHIP);
            _assertRefusedAsNonMember(safety, foreign[i], zero, NOT_AUTHORIZED);
        }
        _assertRefusedAsNonMember(safety, OPERATOR, zero, NOT_AUTHORIZED);
        _op(a.usdc, zero);
    }

    function _assertRefusedAsNonMember(IRoles modifier_, bytes32 key, bytes memory data, bytes4 expected)
        internal
    {
        vm.prank(operatorSafe);
        (bool ok, bytes memory ret) = address(modifier_).call(
            abi.encodeCall(IRoles.execTransactionWithRole, (a.usdc, 0, data, 0, key, true))
        );
        assertFalse(ok, "the operator must not hold this key");
        assertEq(bytes4(ret), expected, "the refusal must be for membership");
    }

    /// @dev INV-013 and INV-015: the operator cannot pre-sign a CoW order,
    ///      approve the CoW relayer, or reach Aave or sDAI.
    function test_D6_out_of_scope_venues_are_refused() public {
        deal(a.usdc, address(safe), 1_000e6);
        deal(a.dai, address(safe), 1_000e18);
        bytes memory uid = abi.encodePacked(
            keccak256("operator order"), bytes20(address(safe)), bytes4(uint32(block.timestamp + 3600))
        );
        _opRevert(COW_SETTLEMENT, abi.encodeWithSignature("setPreSignature(bytes,bool)", uid, true));
        _opRevert(a.usdc, _approve(COW_VAULT_RELAYER, 1e6));
        _opRevert(a.steth, _approve(COW_VAULT_RELAYER, 1e18));
        _opRevert(a.ldo, _approve(COW_VAULT_RELAYER, 1e18));
        _opRevert(a.usdc, _approve(AAVE_V3_POOL, 1e6));
        _opRevert(
            AAVE_V3_POOL,
            abi.encodeWithSignature("supply(address,uint256,address,uint16)", a.usdc, 1e6, address(safe), uint16(0))
        );
        _opRevert(a.dai, _approve(SDAI, 1e18));
        _opRevert(SDAI, abi.encodeWithSignature("deposit(uint256,address)", 1e18, address(safe)));
    }

    /// @dev INV-001 and INV-019 at deployment: Aragon Voting is the only owner,
    ///      with threshold one; the Safe runs the pinned v1.5.0 singleton; it
    ///      has no fallback handler, no transaction guard and no module guard
    ///      (OD-17); it owns both modifiers, and they are its only modules.
    function test_asset_safe_shape() public view {
        address[] memory owners = safe.getOwners();
        assertEq(owners.length, 1, "one owner");
        assertEq(owners[0], address(voting), "Aragon Voting is the owner");
        assertTrue(owners[0] != address(agent), "the Agent is not the owner");
        assertEq(safe.getThreshold(), 1, "threshold one");
        assertEq(
            address(uint160(uint256(vm.load(address(safe), bytes32(0))))), SAFE_SINGLETON, "pinned singleton"
        );
        assertEq(vm.load(address(safe), FALLBACK_HANDLER_SLOT), bytes32(0), "no fallback handler");
        assertEq(vm.load(address(safe), GUARD_SLOT), bytes32(0), "no transaction guard");
        assertEq(vm.load(address(safe), MODULE_GUARD_SLOT), bytes32(0), "no module guard");
        (address[] memory mods,) = safe.getModulesPaginated(SENTINEL, 10);
        assertEq(mods.length, 2, "two modules");
        assertTrue(safe.isModuleEnabled(address(roles)));
        assertTrue(safe.isModuleEnabled(address(safety)));
        assertEq(roles.owner(), address(safe), "the Safe owns the operator modifier");
        assertEq(roles.avatar(), address(safe));
        assertEq(roles.target(), address(safe));
        assertEq(safety.owner(), address(safe), "the Safe owns the safety modifier");
        assertEq(safety.avatar(), address(safe));
        assertEq(safety.target(), address(safe));
    }

    receive() external payable {}
}
