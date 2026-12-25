# Clutch

> **Built and on testnets; not on mainnet. Nothing here is ratified.** Documents, decisions, figures, parameters, addresses and permissions can still change. No DAO vote has ratified them, and no body, including the Lido DAO and the Treasury Management Committee, has ratified them. Nothing here authorises an on-chain action on mainnet. All figures can change until the vote that sets them passes, including budgets, caps, limits, thresholds, timings and figures from the mandate draft or request for solution. An `accepted` ADR is a repository engineering decision, not ratification.

Clutch is the Lido Active Treasury system. The Treasury Management Committee operates a DAO-owned Safe through a default-deny permission policy.
The DAO keeps custody. An emergency Safe can return assets to the Aragon Agent.
Easy Track motions change permissions only through one factory, Easy Track's `ExecuteTreasuryRoleTransactions`, as raw writes that LDO holders can object to for 72 hours. Funding moves by Easy Track top-up motions, within a limit for each three months.

This repository is the single system of record for the product documents, decisions, specifications, policy, tests, scripts and runbooks.
The factory's code, tests, deploy script and deployment records live in the [Easy Track repository](https://github.com/lidofinance/easy-track), which this repository pins as the submodule `lib/easy-track`.

## Status

- The design and its specifications are written. The policy, its compiler, the fork suite and the test stands are built.
- The factory is built and maintained in the Easy Track repository ([contract](https://github.com/lidofinance/easy-track/blob/33c01732fe6c28bee476c88c4e5b3e500f305c03/contracts/EVMScriptFactories/ExecuteTreasuryRoleTransactions.sol), [tests](https://github.com/lidofinance/easy-track/blob/33c01732fe6c28bee476c88c4e5b3e500f305c03/test/foundry/unit/factories/ExecuteTreasuryRoleTransactions.t.sol), [deploy script](https://github.com/lidofinance/easy-track/blob/33c01732fe6c28bee476c88c4e5b3e500f305c03/script/DeployExecuteTreasuryRoleTransactions.s.sol)). Clutch pins commit `33c0173` on Easy Track's branch `feat/treasury-management`, which Easy Track has not merged.
- The Sepolia stand is deployed ([Sepolia stand](docs/specs/sepolia-stand.md)). It still registers Clutch's former factory. The Easy Track factory that is deployed on Sepolia is an earlier build, of commit `408ce09`, and the switch refuses it. The switch needs a new factory from the pinned commit and is not yet sent.
- The Hoodi stand is deployed ([Hoodi stand](docs/specs/hoodi-stand.md)). The Easy Track factory that is deployed on Hoodi is an earlier build, of commit `408ce09`, and it holds its roles on all four modifiers. The stand needs a new factory from the pinned commit. No factory is registered on Hoodi's Easy Track: that needs a Hoodi DAO vote.
- Still open: the external audit, the Hoodi and mainnet activation votes, and the mainnet deployment. Nothing is deployed on mainnet.
- Public. Every file and commit message must be suitable for publication (ADR 001, OD-95).
- Agents drafted each document's first version. Pages stay `slop` until human review; see [document status](docs/registers/document-status.md).
- YT accepts decisions in the interim, from 2026-11-23; EM accepted them before. The Treasury Management Committee is the permanent acceptor. `@lidofinance/defi-tech` maintains the repository.

## Start here

| You want to… | Read |
|---|---|
| Learn the system | [Interactive guide](docs/onboarding/clutch-onboarding.html), then [product brief](docs/product/brief.md) |
| Find a document | [Documentation map](docs/index.md) |
| Make a change | [Contributing](CONTRIBUTING.md) and [agent rules](AGENTS.md) |
| Understand a choice | [Decision records](docs/adr/index.md) and [open decisions](docs/registers/open-decisions.md) |
| Check requirements | [Specifications](docs/specs/index.md) |
| Understand policy and tests | [Policy layout](policy/constellation/PROVENANCE.md) and [fork harness](test/README.md) |
| Find the next phase | [Roadmap](ROADMAP.md) |

The guide is a self-contained HTML file. Download it and open it in a browser; GitHub shows its source.
CI also publishes it from `main` to GitHub Pages at `https://lidofinance.github.io/clutch/`.
It carries the same draft disclaimer as this README. See [guide maintenance](docs/onboarding/guide.md).

## Workflow

Agents draft and test. Humans decide, review and merge ([ADR 012](docs/adr/012-contributing-with-many-agents.md)).
Documents record sources, authors, verifications and review status.

CI checks document metadata, freshness of generated files, guide controls, restricted terms, secrets, licences and invariant-to-test links.
The merge queue repeats the checks on the merged result.

## Commands

```sh
just setup       # install dependencies, build Easy Track's factory and the tests
just check       # CI checks, except the fork suite
just regen       # rebuild every generated file
just test-fork   # pinned mainnet fork; needs an archive RPC in .env
just motion <base> <head> --counter 0 --policy-version 0 # a motion from a merged policy change
just motion-check <base> <head> <calldata>              # fail a motion that writes anything else
just round-trip                                         # rebuild the modifiers' state from their events on a fork
just watch --rpc --from-block N                         # the drift detector and the motion detector
just --list      # all recipes
```

Without `just`, use `uvx --from rust-just==1.58.0 just <recipe>`.
See [Contributing](CONTRIBUTING.md) for the workflow and the human-only mainnet steps.

## Name and licence

A clutch is a group of eggs in one nest. The name follows Lido's GOOSE, EGG, NEST and Gaggle names.
Clutch must not become a token symbol: unrelated projects already use CLUTCH.

AGPL-3.0-or-later. Easy Track-derived files keep GPL-3.0; GPL-3.0 section 13 permits their combination with AGPL-3.0 code. Files derived from the policy provider's Zodiac constellation keep LGPL-3.0-only (ADR 001, decision 9).
