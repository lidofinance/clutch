---
type: Decision
title: "ADR 006: Governance through Easy Track factories"
description: The governance role's guards, protocols onboarded by motion with their emergency exits, disclosure duties, removals and restores; ADR 013 holds the treasury factory.
tags: [governance, easy-track, factories]
status: draft
review_status: human-reviewed
decision: accepted
accepted_by: human:yt
generated:
  by: claude-code/mythos-5.2
  at: 2026-12-03T12:00:00Z
verified:
  - by: human:em
    at: 2026-11-19T14:06:03Z
    recorded_by: claude-code/mythos-5.2
    ref: /registers/decision-log.md#2026-11-19--the-handover-to-yt-and-the-defi-tech-team-adr-005-to-adr-015-accepted
    sha256: edb166161ba5b246a3f2bb0d12113c892878397d9c0d98204c81cbbd53a798f7
  - by: human:em
    at: 2026-11-19T16:55:18Z
    recorded_by: claude-code/mythos-5.2
    ref: /registers/decision-log.md#2026-11-19--nine-adrs-verified-again-od-169-em-or-yt-decides-the-open-decisions
    sha256: d839518b4682f198cec6753172f68febaa54712824ea194667bb93c812c8184a
  - by: human:yt
    at: 2026-12-15T23:27:31Z
    recorded_by: claude-code/mythos-5.2
    ref: /registers/decision-log.md#2026-12-15--yt-accepts-adr-005-to-adr-011-and-adr-014-after-the-move-of-the-treasury-factory
    sha256: 4a955925659bc54b3744567ee286b51f0abd94c47a17e56c0f5ab0a7756c65a8
sources:
  - id: s1
    resource: /registers/decision-log.md
    title: Decision log — EM on onboarding by motion, the trusted caller, disclosure, removals, delegatecall, administrative targets, exits and restores, 2026-09-22 to 2026-11-10
  - id: s2
    resource: /research/chain-reads-2026-09-30.md
    title: Chain reads, 2026-09-30 — Easy Track settings, global duration, hash check, script format
  - id: s6
    resource: "https://github.com/lidofinance/clutch/blob/7a8c6613602a0078807298b1cebb513af2d74bd5/test/ReviewProbe.t.sol#L176"
    title: Kit tests at 7a8c661 — the governance role cannot change membership, touch the emergency role, grant an administrative target, raise a foreign allowance key or shorten a refill period
  - id: s8
    resource: "https://github.com/lidofinance/easy-track/blob/3183d1f68d47f5713e0183720aacd10a7dd12670/contracts/MotionSettings.sol#L36"
    title: Easy Track MotionSettings at 3183d1f — the minimum motion duration is 48 hours, and setMotionDuration refuses less (L93)
  - id: s9
    resource: "https://github.com/lidofinance/easy-track/blob/408ce09bebf3c47e71dc9cdb39dce39417f57627/contracts/EVMScriptFactories/ExecuteTreasuryRoleTransactions.sol"
    title: Easy Track — ExecuteTreasuryRoleTransactions at 408ce09
---

# ADR 006: Governance through Easy Track factories

## Context

- Easy Track's global objection window is 72 hours; holders of 0.5 percent of LDO can reject a motion [s2].
- Each motion uses the global window at creation. Factories cannot shorten it [s2], and the global setting cannot fall below 48 hours [s8].
- At enactment, Easy Track rebuilds the factory's script and checks its stored hash [s2].
- A write replaces the whole tree of a role, target and selector.

## Decision

EM decided each decision below; its ODs lead to EM's words in the [decision log](/registers/decision-log.md) [s1].

1. The only new contract is the treasury factory, Easy Track's `ExecuteTreasuryRoleTransactions` [s9]; CoW's order signer counts as new code with it (decision log, 2026-09-22; OD-96, OD-102, OD-134).
2. The DAO does not approve each new protocol by vote. A motion of the treasury factory onboards it (decision log, 2026-09-22; OD-102).
3. Stated by [ADR 005](/adr/005-account-graph-and-roles.md) decision 31 and [ADR 010](/adr/010-pre-execution-screening.md) decision 24 (decision log, 2026-09-22; OD-01).
4. The minimum for every motion is a forum disclosure, alerting set up for the new target, and runbook discipline. The disclosure of an onboarding or of a higher budget comes before the motion, by the period that the mandate sets (OD-167). The final stops are an objection, the Easy Track pause by the Emergency Brakes multisig, and a raise of the factory's counter (decision log, 2026-09-22; OD-102).
5. Replaced by ADR 013 decision 5 (OD-102).
6. Lapsed (OD-09): Easy Track never shortens a motion's window below 48 hours.
7. An emergency removal is the emergency Safe's immediate revoke, posted on the forum afterwards (OD-09, OD-70).
8. No DAO-scoped role keys, and no `assignRoles` for the governance role. Every operator permission lives under the `operator` role key (OD-09).
9. A motion grants no delegatecall, with one exception: the order signer's, on the orders account ([ADR 007](/adr/007-swapping-through-an-orders-account.md) decision 41). On the Asset Safe, the governance role's `allowFunction` and `scopeFunction` take only the execution options None or Send, because a delegatecall from the Asset Safe runs foreign code in the Safe's own storage (OD-36, OD-103).
10. A motion cannot give the operator the Asset Safe or any of its modules as a target. The governance role refuses each of them as the administered target, the safety modifier included. The deployment manifest lists every module that the Asset Safe enables. The compiler refuses a policy that lets a role reach the Asset Safe or one of its modules beyond a fixed set of calls, a grant that does not refuse every one of them, and a manifest that misses a compiled modifier. A DAO vote that enables another module on the Asset Safe also lists it in the manifest and applies the policy compiled again (OD-38).
11. Easy Track motions are the timelock for every structural increase of exposure in the policy: a new target and a higher budget each wait for the objection window. (OD-45, OD-167).
12. Replaced by ADR 007 decision 41 (OD-103).
13. A motion that onboards a protocol also writes its emergency exit, through the exit-governance role on the safety modifier, which the treasury factory holds ([ADR 013](/adr/013-one-easy-track-factory.md) decisions 11 and 18) (OD-49, OD-102, OD-118).
14. A routine removal is a motion of the treasury factory that revokes the permission, or writes it again without the removed entries. It waits for the objection window ([ADR 013](/adr/013-one-easy-track-factory.md) decision 11) (OD-70, OD-102).
15. Replaced by ADR 013 decision 5 (OD-102).
16. Replaced by decision 19 (OD-97).
17. Replaced by decision 19 (OD-97, OD-102).
18. Replaced by ADR 013 decision 5 (OD-102).
19. Stated by [ADR 013](/adr/013-one-easy-track-factory.md) decisions 12 and 16 and [ADR 007](/adr/007-swapping-through-an-orders-account.md) decision 46 (OD-97).

## Proposed direction

The rest of this section is agent-drafted. EM accepted it with this record (decision log, 2026-11-19).

- **The guards.** Modifier conditions keep the governance role from changing membership or emergency powers, granting administrative targets, using foreign budget keys or setting refill periods below 30 days [s6] (INV-004, INV-012). The guards do not stop a motion that grants a call on an ordinary target, such as a token transfer to any address; the objection window controls that risk ([ADR 013](/adr/013-one-easy-track-factory.md) decision 11).
- **Exit governance** writes through `scopeTarget`, `scopeFunction` and `allowFunction` (OD-49), within the limits of INV-025.
- **Exits.** An exit adds no entry, deposit or non-zero approval, because the exit-governance role's policy pins each exit tree whole (INV-025). An onboarding motion that gives the operator an approval of a new token also writes that token's zeroing, for any spender; the launch policy holds the zeroing of each launch token in the same form ([ADR 005](/adr/005-account-graph-and-roles.md) decision 34), and the compiler refuses a policy without it. Which target gets which exit is the motion's choice. The motion's forum post states it, and reviewers check it during the objection window.

## Options considered

- Grant the emergency exits in the enabling vote, and later exits by DAO vote: not chosen. Lido Lend's contract does not exist before the vote, so it would have no first-day exit (OD-49).
- Onboard value-holding protocols only by vote: not chosen. Lido Lend joins by motion ([ADR 011](/adr/011-launch-scope.md) decision 13).
- Pre-scope a role per strategy and toggle it by motion: not chosen. Each new protocol would need a vote.
- A factory that builds each condition tree from typed entries: not chosen ([ADR 013](/adr/013-one-easy-track-factory.md) decision 11). A motion supplies its trees, and reviewers compare them with the policy's source during the objection window.
- Easy Track authority over the Agent: not chosen. Motions could run arbitrary Agent scripts.
- A shorter global window, or a second Easy Track for removals: not possible. Easy Track refuses a window below 48 hours [s8].
- DAO-scoped keys with emergency unassignment: not chosen. They add an administrative emergency permission.

## Consequences

- The unscreened emergency path has a motion writer. The exit-governance role's policy is what keeps a motion from giving the emergency role more than an exit ([threat model](/specs/threat-model.md)).
- An exit that onboarding adds is a safety-modifier permission, so it survives the operator switch.
- A motion can select an unaudited contract ([threat model](/specs/threat-model.md)). The LIP states this risk.
- The committee proposes its own expansions. Disclosure, objection and the Emergency Brakes pause constrain them, as do the emergency Safe's revoke and switch, which the committee cannot use alone.
- A routine removal waits for the objection window and, once the guard is set, for screening at creation. An emergency removal has neither screening nor advance notice.

## Confirmation

- INV-004, INV-005, INV-006, INV-018 and INV-025 in the [invariants](/specs/invariants.md).
- For decision 10, the compiler's tests refuse a policy without the guard and a manifest that misses a module.

## Reversal conditions

- The reversal conditions of [ADR 013](/adr/013-one-easy-track-factory.md), such as a motion that enacts against the disclosure rule without an objection.

## Open questions

<!-- generated by scripts/validate_docs.py --write-status; edit the sources, not this block -->

No open decision closes in this record.

<!-- end of generated block -->
