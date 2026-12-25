# The Hoodi stand of the Easy Track treasury factory. Public writes are separate from the repository's mainnet recipes.
set dotenv-load

manifest := env("HOODI_MANIFEST", "cache/hoodi/manifest.json")
deployed := env("EASY_TRACK_DEPLOYED", "lib/easy-track/deployed-hoodi.json")
# HOODI_SIGNER replaces the keystore only on a local rehearsal.
signer := '${HOODI_SIGNER:---account $HOODI_ACCOUNT}'
forge := 'forge script --rpc-url "$HOODI_RPC" ' + signer + ' --sender "$HOODI_SENDER" --broadcast --slow --gas-estimate-multiplier 200'

# Human-only public writes. Foundry prompts for the keystore password. An interrupted run starts again.
_guard:
    @test "${CLUTCH_HOODI:-}" = 1
    @test -z "${CI:-}${PRIVATE_KEY:-}${EXECUTOR_KEY:-}"
    @test -n "${HOODI_ACCOUNT:-}" && test -n "${HOODI_SENDER:-}" && test -n "${HOODI_RPC:-}"
    @test -z "${HOODI_SIGNER:-}" || { test "$HOODI_SIGNER" = --unlocked && case "$HOODI_RPC" in http://127.0.0.1:*) ;; *) false ;; esac; }

# The Roles mastercopy and its libraries if absent, five Safes and four modifiers. The script checks the chain and each dependency's code hash first.
deploy: _guard
    @test ! -e {{manifest}} || { echo 'Manifest exists: this stand is deployed.' >&2; exit 1; }
    mkdir -p "$(dirname {{manifest}})"
    {{forge}} script/hoodi/DeployHoodi.s.sol

# After Easy Track's deploy script records the factory: one role and one scoped permission on each modifier.
grant: _guard
    HOODI_FACTORY=$(jq -er .ExecuteTreasuryRoleTransactions.address {{deployed}}) {{forge}} script/hoodi/GrantHoodi.s.sol

# After `grant` gave the roles to a new factory: remove the old factory from the four roles. It refuses the recorded factory.
revoke old: _guard
    HOODI_FACTORY=$(jq -er .ExecuteTreasuryRoleTransactions.address {{deployed}}) {{forge}} script/hoodi/GrantHoodi.s.sol --sig 'revoke(address)' {{old}}
