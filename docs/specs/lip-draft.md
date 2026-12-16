---
type: Specification
title: "LIP draft: Active Treasury Management Vault"
description: The external proposal in LIP format, kept as a skeleton that points to the ADRs and specifications that own each part until phase 4.
tags: [lip, proposal, governance, specification]
status: draft
review_status: slop
generated:
  by: claude-code/mythos-5.2
  at: 2026-12-16T10:24:25Z
verified: []
sources:
  - id: s2
    resource: /adr/index.md
    title: Decision records ADR 001 to ADR 014
  - id: s8
    resource: /research/safe-v150-due-diligence-2026-10-05.md
    title: Safe v1.5.0 due diligence, 2026-10-05 — audits, advisories, use and value on mainnet, incidents, and the Safe paths the vault uses
  - id: s11
    resource: /research/cow-orders-account-2026-10-06.md
    title: CoW orders from a dedicated orders account, 2026-10-06 — the order signer, ComposableCoW, the fallback-handler requirement, the watch-tower and router swaps
  - id: s12
    resource: "https://github.com/lidofinance/easy-track/blob/408ce09bebf3c47e71dc9cdb39dce39417f57627/contracts/EVMScriptFactories/ExecuteTreasuryRoleTransactions.sol"
    title: Easy Track — ExecuteTreasuryRoleTransactions at 408ce09
  - id: s13
    resource: "https://github.com/lidofinance/easy-track/blob/408ce09bebf3c47e71dc9cdb39dce39417f57627/test/foundry/unit/factories/ExecuteTreasuryRoleTransactions.t.sol"
    title: Easy Track — the unit tests of ExecuteTreasuryRoleTransactions at 408ce09
---

# LIP-XX: Active Treasury Management Vault

| LIP field | Value |
|---|---|
| lip | to be assigned |
| title | Active Treasury Management Vault |
| status | WIP |
| author | to be filled by proposers |
| discussions-to | a thread on https://research.lido.fi/, to be created |
| created | 2026-09-22 |

> **Skeleton.** The [ADRs](/adr/index.md) govern this draft [s2]. Until phase 4 of the [roadmap](https://github.com/lidofinance/clutch/blob/main/ROADMAP.md), each part names the pages that own it, so that the draft cannot drift from them. Nothing is deployed to mainnet. No audit has been performed.

> **Status labels.** **[Implemented]** means built and tested against deployed bytecode on a pinned mainnet fork. **[Specified]** means designed but unbuilt. **[Decided]** means EM decided it and it needs no new code from Lido. **[Open]** means a decision is required.

## Simple Summary

The Treasury Management Committee can use a bounded part of the DAO treasury in approved DeFi protocols. The DAO keeps ownership; neither the committee nor a service provider can take the assets.
On-chain permissions limit the committee's actions. An emergency Safe can return assets and disable the operator; only an Easy Track motion restarts it (OD-104).
One Easy Track factory carries every Clutch motion (OD-102). Top-up motions through two of Lido's top-up factories fund the vault, within a limit for each three months (OD-140, OD-146). After the enabling vote, no administrative action needs an Aragon vote (OD-101).

## Motivation

### Background

The DAO treasury holds idle assets. A [Treasury Management Committee](https://docs.lido.fi/multisigs/committees#25-treasury-management-committee) exists and, by the principles under which it was formed, never takes custody. Putting treasury assets to work therefore requires a system where the committee can transact but cannot possess, and where the DAO can reverse any of it.

### Problem

Three properties are needed at once and no existing Lido component provides them together.

1. **Custody must stay with the DAO.** The DAO must remain the only owner of the vault, through Aragon Voting (OD-73), and recovered assets go to the Aragon Agent, the DAO's treasury. No provider outage, suspension, or contract termination may change that.
2. **Authority must be bounded before execution, not after.** A report-and-remediate control does not stop a transaction. The system must deny unapproved targets, functions, and parameters at execution time.
3. **Routine changes must not require a full DAO vote, and must still not be arbitrary.** Adding an approved strategy should be an Easy Track motion with an objection window. That motion must not be able to widen authority beyond what the DAO already approved.

A conventional multisig fails the second property. A provider-operated vault fails the first. Granting Easy Track general execution authority over the Agent fails the third, because it would let a motion forward any script as the Agent and would put the entire treasury behind a three-day objection window.

### Solution

Separate **custody**, **authority** and **change control** into three layers that are already audited, and add only the new code that change control needs.

- Custody: Safes owned one of one by Aragon Voting (OD-73).
- Authority: Zodiac Roles modifiers enabled as modules on those Safes, with each Safe as its modifiers' owner.
- Change control: Easy Track motions through the treasury factory, Easy Track's `ExecuteTreasuryRoleTransactions`. A motion is a list of raw writes that the factory makes as its motion roles. The policy of each motion role and the 72-hour objection window bound a motion (OD-102, OD-134).

Funding needs no new code: two new instances of Lido's top-up factory and registry pay the Asset Safe through the Finance application (OD-140, OD-146).

## Specification

### Technical Specification

#### Part 1: Account graph **[Implemented in part]**

Owner: [ADR 005](/adr/005-account-graph-and-roles.md). The fork suite deploys every account and applies the policy of each modifier.

#### Part 2: Roles and authority **[Implemented in part]**

Owners: the role table of [ADR 005](/adr/005-account-graph-and-roles.md), and [ADR 013](/adr/013-one-easy-track-factory.md) decision 18 for the motion roles. INV-018, INV-026, INV-027 and INV-032 check them.

#### Part 3: Permission encoding **[Implemented]**

Each Roles modifier refuses every call that its policy does not list. Owners: [ADR 004](/adr/004-specifications-and-policy-as-data.md) and the [specification policy](/specs/specification-policy.md).

#### Part 4: Governance — the new contracts **[Implemented in part]**

Owners: [ADR 006](/adr/006-governance-through-easy-track-factories.md) and [ADR 013](/adr/013-one-easy-track-factory.md), whose proposed direction lists the motions at launch. The Easy Track repository holds the treasury factory's code and its tests, and Clutch keeps no copy [s12][s13]. The fork suite deploys Easy Track's build of the factory, and builds the budget, onboarding, orders-token, orders-restore, restart, insurance-money, insurance-deposit, first-loss burn and fund motions from raw writes. The `motion` command builds a motion from a merged policy change, and its check fails a motion that writes anything else; the fork suite enacts one such motion.

#### Part 5: Funding and insurance **[Implemented in part]**

Owners: [ADR 014](/adr/014-funding-by-top-up-motions.md) and [ADR 008](/adr/008-funding-through-existing-payments.md). The fork suite pays the initial funding by two top-up motions after the enabling vote and a later top-up by a top-up motion, moves insurance money within its budget, deposits it into Lido Earn, creates a fund with a payout address and pays out of it, burns first-loss shares by motion and returns order tokens to the Aragon Agent.

#### Part 6: Emergency response **[Implemented in part]**

Owners: [ADR 005](/adr/005-account-graph-and-roles.md), [ADR 007](/adr/007-swapping-through-an-orders-account.md) and [ADR 013](/adr/013-one-easy-track-factory.md) decision 12. The [runbooks](/runbooks/index.md) and their drills are owed.

#### Part 7: Budgets **[Implemented]**

Owners: [ADR 009](/adr/009-budgets-caps-reporting-and-monitoring.md) and [ADR 013](/adr/013-one-easy-track-factory.md) decisions 9 and 11. The figures wait for the attested computation.

#### Part 8: Launch asset and action matrix **[Implemented in part]**

Owner: [ADR 011](/adr/011-launch-scope.md). The policy covers the launch scope and refuses the venues outside it (INV-015); Lido Lend joins later by motion; the fork suite onboards a deployed ERC-4626 vault as its stand-in.

#### Part 9: Reporting and detective controls **[Specified]**

Owners: [ADR 009](/adr/009-budgets-caps-reporting-and-monitoring.md), the [control matrix](/specs/control-matrix.md), and [ADR 010](/adr/010-pre-execution-screening.md) for screening. When the LIP is published, this part states the price waterfall of ADR 009 decisions 35 to 37, because the mandate's text leaves it to the LIP (OD-90). Nothing in this part is built.

### Test Cases

The [invariants](/specs/invariants.md) name the tests of each property, and the harness README in `test/` lists the suites.

## Configuration

The [parameters register](/registers/parameters.md) holds each value and its state; the figures enter when the mandate is approved. [ADR 005](/adr/005-account-graph-and-roles.md) holds the role table.

## Security Considerations

- **Composition is the primary risk.** Each component is audited separately; the composition, a Safe that owns the modifier that administers it, is what an audit must cover: whether any role reaches an owner-only surface, directly or through a permission granted to another role ([ADR 006](/adr/006-governance-through-easy-track-factories.md) decision 10).
- **Execution options.** A delegatecall from the Asset Safe runs foreign code in the Safe's storage, so a motion grants only None or Send there; on the orders account it grants delegatecall only to CoW's order signer (OD-36, OD-103).
- **A motion is the widening surface.** The factory checks no write's content. A motion that survives its objection window can give the operator a call without a receiver pin or a budget, can set any budget, and can select a contract that no audit covered. The guards of each motion role's policy stay: no membership, no administrative target, no delegatecall but the order signer's, and only exits for the emergency role. The objection window is the bound on where funds go ([ADR 006](/adr/006-governance-through-easy-track-factories.md), [ADR 013](/adr/013-one-easy-track-factory.md)).
- **One call per motion.** A motion's script shows one call, so reviewers read the writes from the motion's calldata, which the factory decodes (OD-118).
- **Replacement semantics.** A write replaces a permission slot, so every write carries a complete tree (OD-102).
- **Orders.** The orders account holds tokens in transit, and nothing on chain bounds an order's price: CoW's competition and EBBO rule, screening, budgets and fill monitoring are the controls (OD-48) [s11].
- **Safe v1.5.0 has a short record.** It is audited and formally verified on the vault's main paths, but it has held little value for a short time. The Asset Safe uses no fallback handler and no contract signature; the orders account does, and holds only tokens in transit. Releases and advisories are checked again before the enabling vote (OD-17) [s8].
- **Weak amount controls.** Lido-product budget keys allow the whole mandate per month, and the caps are detective: the policy cannot see value ([ADR 009](/adr/009-budgets-caps-reporting-and-monitoring.md)).
- **Screening.** The vendor's guard can stop operator activity and motion creation; recovery never depends on it, and the owners can remove it after ten days ([ADR 010](/adr/010-pre-execution-screening.md)).
- **Stale motions.** A motion that fails at enactment holds one of Easy Track's 20 shared open-motion slots until it is cancelled (OD-94).
- **Flows out of the vault.** Funds leave only to the Aragon Agent, through emergency and recovery paths and the operator's routine return, which is pinned to the Agent, and to an insurance fund's pinned payout address within its cap (OD-107, OD-108).
- **Encoding and provenance.** The round-trip check rebuilds each modifier's state from its events on a fork and compares it with the artifact, so the chain checks the compiler's encoding (INV-016). It reads events, not storage, so it trusts the deployed Roles code to store what it emits. Before funding, every reused component is verified against a locally compiled tagged release.

## Failure Modes

The [threat model](/specs/threat-model.md) lists the failure modes, each with its trigger, its mitigation and its detection.

## Open Items

The [open-decisions register](/registers/open-decisions.md) tracks every open item. These can change this proposal:

1. **The emergency Safe's fifth signer.** The mandate's Snapshot sets the class: a Lido Labs engineering contributor who is a member of neither the committee nor the Emergency Brakes multisig. The acceptor names the person (OD-58, OD-65).
2. **The mandate's owed text.** The [enabling vote](/specs/enabling-vote.md) lists it (OD-90).
3. **Twyne.** Its holder and form must be shown before it counts ([ADR 008](/adr/008-funding-through-existing-payments.md) decision 17).
4. **The vendor's confirmations.** The vendor confirms in writing that it accepts the exclusion of standing approvals, before the guard is set, and that it agrees to be named, before the mandate is posted ([ADR 010](/adr/010-pre-execution-screening.md) decision 9; [ADR 001](/adr/001-repository-scope-visibility-licence-name.md) decision 8).

## Links

- Zodiac Roles modifier, deployed mastercopy: `0xF2964CE6161ce0e75964Fe7927cE114cb0B283D5`
- Safe smart account v1.5.0 release: https://github.com/safe-fndn/safe-smart-account/releases/tag/v1.5.0
- Easy Track: https://docs.lido.fi/deployed-contracts/#easy-track
- CoW Protocol, ComposableCoW: https://docs.cow.fi/cow-protocol/reference/contracts/periphery/composable-cow
- Treasury Management Committee: https://docs.lido.fi/multisigs/committees#25-treasury-management-committee
- Emergency Brakes: https://docs.lido.fi/multisigs/emergency-brakes#12-emergency-brakes-ethereum

## Copyright

Copyright and related rights waived via [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
