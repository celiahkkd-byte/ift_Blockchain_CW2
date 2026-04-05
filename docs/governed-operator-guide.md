# Governed Operator Guide

This is the shortest execution-oriented runbook for the governed rollout path.
It assumes `.env` has already been populated from `.env.example`.

## 1. What To Do First

Before touching deployment scripts, edit the in-repo metadata files:

- `metadata/contract.json`
- `metadata/asset.json`
- `metadata/policy.json`
- `metadata/market-access.json`

Upload those exact files to IPFS or equivalent content-addressed storage, then
paste the resulting URIs into `.env` with this mapping:

- `CONTRACT_URI <- metadata/contract.json`
- `ASSET_DOCUMENT_URI <- metadata/asset.json`
- `POLICY_URI <- metadata/policy.json`
- `TRANSFER_VENUE_POLICY_URI <- metadata/market-access.json`
- `MARKET_POLICY_URI <- metadata/market-access.json`

`.env.example` includes example published URIs for the current demo metadata
package. If you revise the metadata or want a fresh governed deployment
package, upload the edited source files and replace those URIs before rollout.

Also confirm `PRIVATE_KEY` in `.env` is written as `0x` + 64 hex characters.
This repository's deploy and preflight scripts pass the value directly into
Foundry and `cast` as a hex private key, so a bare 64-character string is not
the expected format here.

For `SVT Protocol V2`, also populate the lifecycle-threshold variables in
`.env` before bootstrap:

- `REQUIRED_CLAIM_RESERVE_FLOOR`
- `REQUIRED_BUYBACK_RESERVE_FLOOR`
- `MIN_CLAIM_RESERVE_COVERAGE_BPS`
- `MIN_BUYBACK_RESERVE_COVERAGE_BPS`
- `MAX_REPORTING_DEFAULTS`
- `DISTRESS_CURE_PERIOD`

After that, run the governed preflight:

```bash
zsh script/preflight-governed-testnet.sh deploy
```

This checks:

- `zsh`, `forge`, `cast`, and `curl`,
- `.env` completeness and address formatting,
- V2 distress/liquidation threshold configuration,
- RPC reachability,
- timelock-owner code presence,
- deployer testnet ETH balance,
- settlement-token visibility and optional balance thresholds.

If this fails, do not continue. Fix `.env`, funding, metadata URIs, or RPC
first.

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

The governed bootstrap batch now also wires `SystemEmergencyController` as the
lifecycle controller across the restricted modules and sets the V2 reserve,
coverage, reporting-default, and cure-window thresholds.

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
- `lifecycle thresholds and controller wiring: PASS` in the detailed bootstrap validator path

## 4. Where To Look When Something Fails

- `script/preflight-governed-testnet.sh`: environment, RPC, funding, code-presence issues.
- `script/verify-governance-posture.sh`: timelock owner, delay, owner-bypass, or module-ownership issues.
- `script/validate-governed-bootstrap.sh`: role wiring, migration wiring, market stack, or policy mismatch issues.
- `script/launch-readiness-summary.sh`: concise PASS/FAIL summary plus per-check log files in `/tmp` when something fails.

## 5. Practical Sequence

1. edit `metadata/*.json`, upload them, and paste the resulting URIs into `.env`
2. `zsh script/preflight-governed-testnet.sh deploy`
3. `zsh script/deploy-governed-testnet.sh`
4. update `.env` with deployed addresses
5. `zsh script/queue-governed-bootstrap.sh`
6. wait `TIMELOCK_DELAY`
7. `zsh script/execute-governed-bootstrap.sh`
8. `TIMELOCK_OWNER` calls `disableOwnerBypass()`
9. `zsh script/release-governed-testnet.sh`
