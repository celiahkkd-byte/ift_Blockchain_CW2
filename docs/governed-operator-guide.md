# Governed Operator Guide

This is the shortest execution-oriented runbook for the governed rollout path.
It assumes `.env` has already been populated from `.env.example`.

## 1. What To Do First

Run the governed preflight:

```bash
zsh script/preflight-governed-testnet.sh deploy
```

This checks:

- `zsh`, `forge`, and `cast`,
- `.env` completeness and address formatting,
- RPC reachability,
- timelock-owner code presence,
- deployer testnet ETH balance,
- settlement-token visibility and optional balance thresholds.

If this fails, do not continue. Fix `.env`, funding, or RPC first.

## 2. What To Do Next

Deploy the governed system:

```bash
zsh script/deploy-governed-testnet.sh
```

Backfill the deployed `*_ADDRESS` values into `.env`, then queue the bootstrap:

```bash
zsh script/queue-governed-bootstrap.sh
```

Wait at least `TIMELOCK_DELAY`, then execute it:

```bash
zsh script/execute-governed-bootstrap.sh
```

If `EXPECT_OWNER_BYPASS_DISABLED=true`, the script will stop and tell you to
call `CoreTimelock.disableOwnerBypass()` from `TIMELOCK_OWNER` before the final
release gate.

## 3. What Successful Completion Looks Like

Run the governed release gate:

```bash
zsh script/release-governed-testnet.sh
```

Or run the concise read-only summary directly:

```bash
zsh script/launch-readiness-summary.sh
```

The summary should report:

- `environment and rpc: PASS`
- `governance posture: PASS`
- `bootstrap consistency: PASS`
- `core modules ownership: PASS`
- `market stack wiring: PASS`

## 4. Where To Look When Something Fails

- `script/preflight-governed-testnet.sh`: environment, RPC, funding, code-presence issues.
- `script/verify-governance-posture.sh`: timelock owner, delay, owner-bypass, or module-ownership issues.
- `script/validate-governed-bootstrap.sh`: role wiring, migration wiring, market stack, or policy mismatch issues.
- `script/launch-readiness-summary.sh`: concise PASS/FAIL summary plus per-check log files in `/tmp` when something fails.

## 5. Practical Sequence

1. `zsh script/preflight-governed-testnet.sh deploy`
2. `zsh script/deploy-governed-testnet.sh`
3. update `.env` with deployed addresses
4. `zsh script/queue-governed-bootstrap.sh`
5. wait `TIMELOCK_DELAY`
6. `zsh script/execute-governed-bootstrap.sh`
7. `TIMELOCK_OWNER` calls `disableOwnerBypass()`
8. `zsh script/release-governed-testnet.sh`
