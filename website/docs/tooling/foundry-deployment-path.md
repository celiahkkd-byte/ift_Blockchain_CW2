---
title: Foundry Deployment Path
description: Why Foundry is the formal deployment path, what it does in this project, and how deployment is performed step by step.
---

# Foundry Deployment Path

Foundry is the formal deployment path for SVT. The project uses Foundry because the live system includes multiple contracts, repeated constructor arguments, post-deployment wiring, timelock bootstrap, validation gates, and release-readiness checks that need to be executed consistently. This page explains what Foundry is responsible for, what preparation is required, and how the deployment sequence works.

## Why Foundry Is The Formal Deployment Path

A multi-module protocol cannot be reliably deployed through manual clicks. The SVT system requires:

- fourteen contracts deployed in dependency order
- constructor arguments that reference other deployed addresses
- post-deployment wiring steps (role manager assignments, module bindings, venue registrations)
- a timelock-enforced bootstrap sequence for the governed rollout path
- validation gates that check posture consistency before the system is considered live

Foundry covers all of this through scripted, repeatable deployment flows. The alternative — deploying each module manually in Remix — would require every constructor argument to be entered by hand, every post-deployment wiring step to be remembered and sequenced correctly, and every validation check to be performed separately. That is not a reliable path for a production-oriented protocol.

## What Foundry Is Responsible For

In this project, Foundry handles:

- **Compilation** — `forge build` compiles all contracts against the configured Solidity version
- **Testing** — `forge test` runs the full suite covering token supply, issuance, distribution, buyback, market, governance, migration, distress, and lifecycle invariants
- **Owner-led deployment** — `Deploy.s.sol` deploys and wires all modules in one broadcast
- **Governed deployment** — `DeployGovernedSystem.s.sol` deploys modules with `CoreTimelock` as owner from genesis
- **Bootstrap queue and execute** — separate scripts queue and execute the timelocked wiring batch
- **Governance posture verification** — checks that timelock ownership, delay, proposer/executor/canceller assignments, and owner-bypass state are all correct
- **Bootstrap consistency validation** — checks role-manager wiring, module bindings, venue registrations, fee configuration, and URI consistency

## Step 1: Prepare Metadata URIs

Before deployment, the disclosure artifacts in `metadata/` must be published through IPFS. The on-chain deployment requires content-addressed URIs pointing to those files.

The files to publish are:

| File | Maps to env variable |
| --- | --- |
| `metadata/contract.json` | `CONTRACT_URI` |
| `metadata/asset.json` | `ASSET_DOCUMENT_URI` |
| `metadata/policy.json` | `POLICY_URI` |
| `metadata/market-access.json` | `TRANSFER_VENUE_POLICY_URI` and `MARKET_POLICY_URI` |

Publish each file through Pinata or the IPFS CLI. Capture the resulting `ipfs://` CIDs. See the [Pinata / IPFS guide](./pinata-ipfs-and-contract-metadata) for the upload workflow.

## Step 2: Prepare Environment Variables

Copy the example file and populate it:

```bash
cp .env.example .env
```

Required values for all deployments:

| Variable | Description |
| --- | --- |
| `RPC_URL` | Sepolia RPC endpoint (e.g. from Alchemy or Infura) |
| `PRIVATE_KEY` | Deployer key as `0x` + 64 hex characters |
| `SETTLEMENT_TOKEN_ADDRESS` | Address of the ERC-20 used for payments and claims |
| `TREASURY_ADDRESS` | Wallet that will hold unreleased SVT inventory |
| `PROCEEDS_RECIPIENT` | Wallet that receives primary-sale proceeds |
| `REVENUE_OPERATOR` | Wallet authorised to deposit revenue |
| `RESIDUAL_REVENUE_RECIPIENT` | Wallet that receives non-holder revenue share |
| `MATCHING_ENGINE_FEE_RECIPIENT` | Wallet that receives protocol trading fees |
| `MATCHING_ENGINE_MAKER_FEE_BPS` | Maker fee in basis points (e.g. `0`) |
| `MATCHING_ENGINE_TAKER_FEE_BPS` | Taker fee in basis points (e.g. `30`) |
| `REQUIRED_CLAIM_RESERVE_FLOOR` | Minimum absolute reserve level for claims |
| `REQUIRED_BUYBACK_RESERVE_FLOOR` | Minimum absolute reserve level for buyback |
| `MIN_CLAIM_RESERVE_COVERAGE_BPS` | Minimum reserve coverage ratio for claims in bps |
| `MIN_BUYBACK_RESERVE_COVERAGE_BPS` | Minimum reserve coverage ratio for buyback in bps |
| `MAX_REPORTING_DEFAULTS` | Maximum number of missed periods before distress triggers |
| `DISTRESS_CURE_PERIOD` | Time in seconds the protocol stays in Distress before escalating |
| `CONTRACT_URI` | IPFS URI for `metadata/contract.json` |
| `ASSET_DOCUMENT_URI` | IPFS URI for `metadata/asset.json` |
| `POLICY_URI` | IPFS URI for `metadata/policy.json` |
| `TRANSFER_VENUE_POLICY_URI` | IPFS URI for `metadata/market-access.json` |
| `MARKET_POLICY_URI` | IPFS URI for `metadata/market-access.json` |

For the governed path, additional timelock variables are required. See the [Deployment and Validation](../deployment/deployment-and-validation) page for the full variable list.

The shell wrappers are fail-closed: they reject zero-address placeholders, malformed private keys, placeholder-style URIs, and incomplete governed address books before any `forge script` is invoked.

Owner-led and governed flows both expect the explicit distress / liquidation
threshold variables in `.env`.

## Step 3: Build And Test Locally

Before deploying to Sepolia, confirm the build and test suite pass:

```bash
forge build --offline
forge test -q --offline
```

This project treats `--offline` as the safe default for local validation. It
avoids external signature / explorer lookups that are not required to execute
the Solidity test suite itself.

If a constrained macOS runner prints an `evm::traces::external` warning and
then panics inside Rust's `system-configuration` crate, that points to the
local execution environment rather than a contract regression. Re-run with
`--offline` first.

## Step 4: Deploy

### Option A — Owner-Led Deployment

Suitable for demonstrations and local testnet use:

```bash
zsh script/deploy-testnet.sh
```

Or directly:

```bash
set -a && source .env && set +a
forge script script/Deploy.s.sol:Deploy --rpc-url "$RPC_URL" --broadcast --slow -vv
```

This deploys the full 12-module product and market stack in a single broadcast.

### Option B — Governed Deployment

The production-oriented path deploys with `CoreTimelock` as owner from genesis:

```bash
zsh script/preflight-governed-testnet.sh deploy
zsh script/deploy-governed-testnet.sh
```

After governed deployment, the wiring batch must be queued through the timelock:

```bash
zsh script/preflight-governed-testnet.sh bootstrap
zsh script/queue-governed-bootstrap.sh
```

Wait for the timelock delay to elapse, then execute:

```bash
zsh script/execute-governed-bootstrap.sh
```

The bootstrap batch wires `RoleManager` and `MigrationCoordinator` across all modules, binds the token to the distributor, registers venues, connects the signed-order stack, assigns emergency guardian roles, and configures distress and reserve thresholds.

After bootstrap, call `CoreTimelock.disableOwnerBypass()` separately so the timelock owner can no longer act as an implicit proposer or executor.

## Step 5: Extract Deployed Addresses

After deployment, record the address of every deployed module from the broadcast output:

- `SteamRevenueToken`
- `PrimaryIssuancePool`
- `RevenueDistributor`
- `BuybackVault`
- `SecondaryTradingVenue`
- `TransferVenueRegistry`
- `SignedOrderBook`
- `MarketRiskControls`
- `SettlementRouter`
- `MatchingEngine`
- `SystemEmergencyController`
- `SteamRevenueAnalytics`
- `CoreTimelock` (governed path only)
- `RoleManager` (governed path only)
- `MigrationCoordinator` (governed path only)

These addresses are needed to populate the `.env` file for bootstrap scripts, and to attach contracts in Remix.

## Step 6: Validate The Deployment

Run the governance posture verifier after bootstrap and after owner-bypass is disabled:

```bash
zsh script/verify-governance-posture.sh
```

Then run the bootstrap consistency validator:

```bash
zsh script/validate-governed-bootstrap.sh
```

For the full launch-candidate gate:

```bash
zsh script/release-governed-testnet.sh
```

For owner-led full-stack validation, check at least:

1. token-to-distributor binding
2. venue registration in `TransferVenueRegistry`
3. `SignedOrderBook`, `SettlementRouter`, and `MatchingEngine` wiring
4. emergency-controller lifecycle and guardian wiring
5. sale inventory presence in `PrimaryIssuancePool`
6. issuance through `purchase(...)`
7. transferability through wallet transfer, `SecondaryTradingVenue`, and signed-order settlement
8. reporting, revenue deposit, and holder claim
9. distress, liquidation activation, liquidation funding, and closure
10. optional buyback funding, buyback price execution, and `redeemToBuyback(...)`

## Why Protocol Upgrades Require Redeployment

SVT contracts are not upgradeable in the proxy sense. State variable layouts and constructor-linked addresses are fixed at deployment. When a module is upgraded, the replacement module is deployed as a new contract and registered as the successor through `MigrationCoordinator`. The old module is deprecated; the new module becomes the active path.

This means that a threshold parameter change, a new module version, or a lifecycle upgrade is handled through a coordinated redeployment and successor registration, not through an in-place storage mutation.
