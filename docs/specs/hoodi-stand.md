---
type: Guide
title: Hoodi stand
description: The Hoodi stand of the Easy Track treasury factory — its Safes, modifiers, factory roles, recipes and the local rehearsal.
tags: [hoodi, deployment, testing, easy-track]
status: draft
review_status: slop
generated:
  by: claude-code/opus-5.6
  at: 2026-12-25T21:39:30Z
verified: []
sources:
  - id: s1
    resource: /specs/sepolia-stand.md
    title: Sepolia stand — the stand that this stand copies
  - id: s2
    resource: /adr/013-one-easy-track-factory.md
    title: ADR 013 — one Easy Track factory that holds every motion role
  - id: s3
    resource: urn:clutch:source:hoodi-stand-scripts
    title: hoodi.just, script/hoodi/DeployHoodi.s.sol, script/hoodi/GrantHoodi.s.sol and script/hoodi/network.json
  - id: s4
    resource: https://sepolia.etherscan.io/tx/0xd909a175377e71eb406a984b69133204224a5edea1491ae4fcf6a51f7baad66e
    title: Sepolia transaction that created the Roles mastercopy through the singleton factory
  - id: s5
    resource: https://docs.lido.fi/deployed-contracts/hoodi/
    title: Lido — Hoodi deployment
  - id: s6
    resource: https://github.com/lidofinance/easy-track/blob/33c01732fe6c28bee476c88c4e5b3e500f305c03/contracts/EVMScriptFactories/ExecuteTreasuryRoleTransactions.sol
    title: Easy Track — ExecuteTreasuryRoleTransactions at 33c0173, the treasury factory
  - id: s7
    resource: https://github.com/lidofinance/easy-track/blob/33c01732fe6c28bee476c88c4e5b3e500f305c03/script/DeployExecuteTreasuryRoleTransactions.s.sol
    title: Easy Track — the treasury factory's deploy script at 33c0173
  - id: s8
    resource: https://hoodi.etherscan.io/tx/0xd151b428b93dc7ab00fded11f80ac466c118f020def3573474090db53ea35856
    title: Hoodi transaction that deployed the treasury factory
  - id: s9
    resource: urn:clutch:evidence:2026-12-03:hoodi-stand-rehearsal
    title: Hoodi stand rehearsed on a local Anvil fork with Easy Track's build of the factory; the deployed factory's roles and registration read on the fork
  - id: s10
    resource: https://github.com/lidofinance/easy-track/blob/33c01732fe6c28bee476c88c4e5b3e500f305c03/deployed-hoodi.json
    title: Easy Track — deployed-hoodi.json at 33c0173, the record of the treasury factory on Hoodi
  - id: s11
    resource: /adr/015-tests-on-sepolia.md
    title: ADR 015 — decision 8, the second stand on Hoodi, which tests motions only
  - id: s12
    resource: https://github.com/lidofinance/easy-track/blob/408ce09bebf3c47e71dc9cdb39dce39417f57627/contracts/EVMScriptFactories/ExecuteTreasuryRoleTransactions.sol
    title: Easy Track — ExecuteTreasuryRoleTransactions at 408ce09, the version that is deployed on Hoodi
---

# Hoodi stand

The Hoodi stand holds the Safes and the Roles modifiers that the treasury factory, Easy Track's `ExecuteTreasuryRoleTransactions`, takes as constructor inputs [s6].
Hoodi has the real Lido DAO, Easy Track and EVMScript executor. The stand uses them and deploys no mock [s3][s5].
The stand has no CoW contracts, deposit queues or tokens. It tests the factory's motion path only. The stand tests motions only. The Sepolia stand keeps the integration with the Zodiac app, where a reader can see the setup ([ADR 015](/adr/015-tests-on-sepolia.md) decision 8, OD-171) [s11].
The Easy Track repository holds the factory's code, tests, deploy script and deployment records. Its deploy script deploys the factory, between the two stand steps [s2][s7].

Only the stand owner sends public Hoodi transactions, through `hoodi.just` and its guards. Agents rehearse on a local fork only [s1].

## Deployment

The stand is deployed. The treasury factory is deployed at `0x56B441A7f5dB710B70cb82D8AC74D45620cb208B` [s8]. Its runtime code equals Easy Track's build at commit `408ce09`, with Easy Track's own compiler settings [s12].
That build takes the EVMScript executor as a constructor input. The build at the pinned commit takes Easy Track and reads the executor from it at each enactment. Its runtime code is 7,682 bytes [s6].
`grant` therefore refuses the deployed factory. The stand needs a new factory from the pinned commit.
`grant` only assigns roles. The deployed factory therefore keeps its four roles after `grant` gives them to a new factory. `revoke` then removes them from the deployed factory [s3].
The factory holds its role on each of the four modifiers.
It is not registered on Hoodi's Easy Track. Only a Hoodi DAO vote can add it, with the permissions of its `addressBook()`.
On 2026-12-03, an agent read on a fork of Hoodi that the factory holds the four roles and that Easy Track does not list it [s9].
Easy Track records the factory in its `deployed-hoodi.json`, in the commit that `lib/easy-track` pins [s10].

## Accounts

All five Safes are Safe 1.5.0, 1/1, and owned by the sender. The stand therefore does not test signer independence.

- Committee Safe: the factory's trusted caller. It creates motions.
- Emergency Safe: the factory's emergency Safe. It can raise the counter.
- Asset Safe: the avatar of the operator and safety modifiers.
- Orders Safe: the avatar of the orders modifier.
- First-loss Safe: the avatar of the first-loss modifier.

Each modifier has its Safe as owner, avatar and target, and is a module of that Safe.

The Roles mastercopy `0xF2964CE6161ce0e75964Fe7927cE114cb0B283D5` and its two linked libraries were not on Hoodi on 2026-12-02.
The libraries are Integrity `0x6a6Af4b16458Bc39817e4019fB02BD3b26d41049` and Packer `0x869718C939652084BC491fBC5ce0D3C1d5B309F0`. Without them, a modifier cannot store a scoped permission.
`deploy` creates the three contracts with the same singleton-factory calls as on Sepolia: salt 0 and the init code in `script/hoodi/<name>.hex`.
The script refuses to continue unless each address and runtime code hash equal those on Sepolia and mainnet [s4].

## Factory roles

The factory holds one role on each modifier. Each role has one scoped permission.
The role keys are the Sepolia keys. The permissions are not the Sepolia policy, because that policy needs CoW, queues and tokens [s1].

- Operator modifier, `governance`: `setAllowance` on the operator modifier, for the key `hoodi_probe` only.
- Orders modifier, `orders-governance`: `setAllowance` on the orders modifier, for the key `hoodi_probe` only.
- First-loss modifier, `insurance-governance`: `setAllowance` on the first-loss modifier, for the key `hoodi_probe` only.
- Safety modifier, `restart`: `enableModule` on the Asset Safe, for the operator modifier only.

No permission uses the `hoodi_probe` allowance. A motion that sets it is a policy write and raises the policy version.
A `restart` motion is not a policy write. It succeeds only after the operator modifier is disabled.

## Flow

Put `HOODI_RPC`, `HOODI_ACCOUNT` and `HOODI_SENDER` in the git-ignored `.env`.
Keep the keystore password and any private key out of `.env`.
A public recipe runs only with `CLUTCH_HOODI=1`. It refuses to run in CI or when `PRIVATE_KEY` or `EXECUTOR_KEY` is set [s3].

1. In this repository, run `CLUTCH_HOODI=1 just --justfile hoodi.just deploy`. It checks the chain ID and each dependency's code hash, then writes `cache/hoodi/manifest.json`. It refuses to run when that file exists.
2. In the Easy Track repository, deploy the factory with six of the eight values of `factoryInputs` in the manifest as environment variables: `TRUSTED_CALLER`, `EMERGENCY_SAFE` and the four modifiers. The script takes Easy Track and Voting from Easy Track's own Hoodi configuration. Run `CHAIN=hoodi just script DeployExecuteTreasuryRoleTransactions --broadcast --account <keystore> --sender <address>`. The script records the factory in `deployed-hoodi.json`.
3. In this repository, run `CLUTCH_HOODI=1 just --justfile hoodi.just grant`. It reads the factory's address from `lib/easy-track/deployed-hoodi.json`, or from the JSON file that `EASY_TRACK_DEPLOYED` names. It refuses a factory whose inputs differ from the manifest.
4. When `grant` gave the roles to a new factory, run `CLUTCH_HOODI=1 just --justfile hoodi.just revoke <old factory>`. It removes the old factory from the four roles and leaves each role's permission in place. It refuses the factory that `deployed-hoodi.json` records, and it refuses when that factory's inputs differ from the manifest. It also refuses an address that is not a factory of this stand: the address must be a contract whose `operatorModifier()` returns the operator modifier of the manifest.

The factory can create motions only after a Hoodi vote adds it to Easy Track with the permissions of its `addressBook()`.

## Rehearsal

Rehearse each public run on a local Anvil fork of Hoodi on `127.0.0.1:8545`, where the Easy Track `just script` recipe also sends.
Set `HOODI_RPC=http://127.0.0.1:8545` and `HOODI_SIGNER=--unlocked`, and impersonate and fund the sender.
The guard accepts `--unlocked` on a loopback RPC only.
Run the three steps. Then impersonate Voting, add the factory to Easy Track, create a motion from the Committee Safe, move time past the motion duration and enact it.
Restore `deployed-hoodi.json` in the Easy Track repository after the rehearsal.
A rehearsal can also deploy the factory from the submodule's build (`just factory`) with `cast send --create` and the manifest's factory inputs, write that address as `.ExecuteTreasuryRoleTransactions.address` in a JSON file, and give `grant` the file's path through `EASY_TRACK_DEPLOYED`.
The deployed stand's manifest has no `EASY_TRACK` value in `factoryInputs`. Take the factory's `easyTrack` input from the manifest's top-level key `easyTrack` [s3].
On 2026-12-03, an agent ran this rehearsal: `deploy`, the factory from the build, `grant`, Voting's registration, and a motion that set the probe allowance and raised the policy version to 1 all passed [s9].
