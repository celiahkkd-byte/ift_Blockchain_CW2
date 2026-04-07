# Foundry Deployment Workflow

This guide covers the scripted deployment path for the SVT protocol. Foundry is
the authoritative deployment and validation toolchain. The Remix interface files
in `contracts/remix/` are used for post-deployment inspection and demonstration,
not for the formal deployment process itself.

## 1. Prepare Metadata

The JSON files in `metadata/` are the authoritative project-owned disclosure
assets. The intended workflow is:

1. edit the JSON files in-repo
2. upload those exact files to IPFS or equivalent content-addressed storage
3. paste the resulting URIs into `.env`

Edit and publish at least:

- `metadata/contract.json`
- `metadata/asset.json`
- `metadata/policy.json`
- `metadata/market-access.json`

Optional but recommended for disclosure completeness:

- `metadata/reports/2026-04.json`

URI mapping:

- `CONTRACT_URI` <- `metadata/contract.json`
- `ASSET_DOCUMENT_URI` <- `metadata/asset.json`
- `POLICY_URI` <- `metadata/policy.json`
- `TRANSFER_VENUE_POLICY_URI` <- `metadata/market-access.json`
- `MARKET_POLICY_URI` <- `metadata/market-access.json`

The current repository intentionally uses a single `metadata/market-access.json`
file for both transfer-venue policy and signed-order market policy. If an
operator later wants split public disclosures, they can publish separate files
and point `MARKET_POLICY_URI` elsewhere at that time.

The checked-in `.env.example` includes example published URIs for the current
demo metadata package. Treat those as defaults only if they match the exact
metadata bundle you intend to deploy; otherwise update them after editing and
uploading the source files in `metadata/`.

## 2. Prepare Environment Variables

Copy:

```bash
cp .env.example .env
```

Populate:

- `RPC_URL`
- `PRIVATE_KEY`
  must be written as `0x` + 64 hex characters. The deployment scripts and
  preflight helpers pass it through Foundry and `cast` as a hex private key,
  so the repository expects the explicit `0x` prefix rather than a bare
  64-character string.
- `SETTLEMENT_TOKEN_ADDRESS`
- `TREASURY_ADDRESS`
- `PROCEEDS_RECIPIENT`
- `REVENUE_OPERATOR`
- `RESIDUAL_REVENUE_RECIPIENT`
- `MATCHING_ENGINE_FEE_RECIPIENT`
- `MATCHING_ENGINE_MAKER_FEE_BPS`
- `MATCHING_ENGINE_TAKER_FEE_BPS`
- `REQUIRED_CLAIM_RESERVE_FLOOR`
- `REQUIRED_BUYBACK_RESERVE_FLOOR`
- `MIN_CLAIM_RESERVE_COVERAGE_BPS`
- `MIN_BUYBACK_RESERVE_COVERAGE_BPS`
- `MAX_REPORTING_DEFAULTS`
- `DISTRESS_CURE_PERIOD`
- uploaded URI for `metadata/contract.json` in `CONTRACT_URI`
- uploaded URI for `metadata/asset.json` in `ASSET_DOCUMENT_URI`
- uploaded URI for `metadata/policy.json` in `POLICY_URI`
- uploaded URI for `metadata/market-access.json` in
  `TRANSFER_VENUE_POLICY_URI`
- the same uploaded URI for `metadata/market-access.json` in `MARKET_POLICY_URI`
  unless a separate signed-order market disclosure file is intentionally
  published later

The current shell wrappers are fail-closed. They now reject zero-address
placeholders, malformed private keys, placeholder-style URIs, and incomplete
governed address books before `forge script` starts.

Owner-led and governed flows require the distress/liquidation threshold
parameters above. Any full-stack upgrade should be treated as a new deployment
rather than as an in-place patch to an older Sepolia deployment.

Recommended operator discipline:

- For dry-run local testnet setup, CID-style placeholders in `.env` are
  acceptable while the metadata is still being edited.
- For governed preflight, governed deployment, bootstrap validation, and
  release-gating, replace those placeholders with the final uploaded URIs.
- Deployment-specific values such as live contract addresses or report
  transaction hashes belong in deployment records and report metadata, not in
  the core `metadata/contract.json`, `metadata/asset.json`, or
  `metadata/policy.json` source files.

If an owner-led deployment fails after any on-chain activity starts, prefer a
clean redeployment over patching a half-broadcast run. See
[`docs/redeployment-checklist.md`](redeployment-checklist.md) for the shortest
restart sequence.

For the shortest operator-facing version of the governed flow, see
`docs/governed-operator-guide.md`.

## 3. Build and Test Locally

```bash
forge build --offline
forge test -q --offline
```

This repository intentionally treats `--offline` as the safe default for local
validation. It avoids external signature / explorer lookups that are not needed
to test the contracts themselves.

If `forge test` is run without `--offline` inside a constrained macOS runner,
the compile step may succeed and then panic inside Rust's
`system-configuration` crate after an `evm::traces::external` warning. That is
an environment-level tooling failure, not a Solidity regression. Re-run with
`--offline` first.

If a runner also prints:

```text
failed to flush signature cache ... ~/.foundry/cache/signatures: Operation not permitted
```

the runner cannot write to the global Foundry cache directory. In a normal
local shell where `~/.foundry` is writable, the warning should not appear.

## 4. Optional Scripted Deployment

### Option A: Convenience Owner-Led Demo Rollout

This is the quick path for local testing or classroom demonstrations:

```bash
zsh script/deploy-testnet.sh
```

This path now runs the owner-led preflight first and broadcasts with
`--slow --broadcast -vv` so Sepolia RPC providers are less likely to be
overwhelmed by a burst of requests.

Or:

```bash
set -a
source .env
set +a
forge script script/Deploy.s.sol:Deploy --rpc-url "$RPC_URL" --broadcast --slow -vv
```

### Option B: Governed Timelock-Owned Rollout

This is the production-oriented path. It deploys `CoreTimelock`,
`RoleManager`, `MigrationCoordinator`, and the product modules with the
timelock as owner from genesis:

```bash
zsh script/preflight-governed-testnet.sh deploy
zsh script/deploy-governed-testnet.sh
```

Or:

```bash
set -a
source .env
set +a
forge script script/DeployGovernedSystem.s.sol:DeployGovernedSystem --rpc-url "$RPC_URL" --broadcast -vv
```

Required additional environment variables for governed rollout:

- `TIMELOCK_OWNER`
- `TIMELOCK_DELAY`
- `TIMELOCK_PROPOSER`
- `TIMELOCK_EXECUTOR`
- `TIMELOCK_CANCELLER`

Required additional environment variables for the governed bootstrap scripts:

- `TIMELOCK_ADDRESS`
- `ROLE_MANAGER_ADDRESS`
- `MIGRATION_COORDINATOR_ADDRESS`
- `STEAM_REVENUE_TOKEN_ADDRESS`
- `PRIMARY_ISSUANCE_POOL_ADDRESS`
- `REVENUE_DISTRIBUTOR_ADDRESS`
- `BUYBACK_VAULT_ADDRESS`
- `TRANSFER_VENUE_REGISTRY_ADDRESS`
- `SECONDARY_TRADING_VENUE_ADDRESS`
- `SYSTEM_EMERGENCY_CONTROLLER_ADDRESS`
- `SIGNED_ORDER_BOOK_ADDRESS`
- `MARKET_RISK_CONTROLS_ADDRESS`
- `SETTLEMENT_ROUTER_ADDRESS`
- `MATCHING_ENGINE_ADDRESS`
- `BOOTSTRAP_BATCH_LABEL`
- `EXPECT_OWNER_BYPASS_DISABLED`

Optional but recommended delegated operator variables:

- `VENUE_REGISTRY_ADMIN`
- `EMERGENCY_OPERATOR`
- `METADATA_ADMIN`
- `TREASURY_ADMIN`
- `ALLOWLIST_ADMIN`
- `SALE_ADMIN`
- `DISTRIBUTION_ADMIN`
- `BUYBACK_ADMIN`
- `RESERVE_MANAGER`
- `MARKET_ADMIN`
- `MARKET_GUARDIAN`
- `ENABLE_SYSTEM_ALLOWLIST_BYPASS`
- `EXPECT_TRANSFER_RESTRICTIONS_ENABLED`
- `EXPECT_INVESTOR_ELIGIBILITY_ENFORCED`
- `EXPECT_MAX_PROTOCOL_FEE_BPS`

The scripted deployment now creates:

- `CoreTimelock`
- `RoleManager`
- `MigrationCoordinator`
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

### Full-Stack Validation Checklist

After an owner-led full-stack deployment, validate at least:

1. `SteamRevenueToken.revenueDistributor()` points to the deployed distributor.
2. `TransferVenueRegistry` recognises `SecondaryTradingVenue` and `MatchingEngine` as live transfer venues.
3. `SignedOrderBook`, `SettlementRouter`, and `MatchingEngine` are mutually wired with the expected fee recipient and fee values.
4. `SystemEmergencyController` is the lifecycle controller / guardian for token, pool, distributor, vault, venue, risk controls, and matching stack where applicable.
5. `SALE_INVENTORY` is present in `PrimaryIssuancePool`, or has been released manually from treasury if treasury and deployer differ.
6. Primary issuance works: buy SVT through `PrimaryIssuancePool.purchase(...)`.
7. Secondary transferability works through direct transfer, `SecondaryTradingVenue`, and signed-order settlement.
8. Obligation and revenue flow works: schedule a period, file a report, deposit revenue, and claim from `RevenueDistributor`.
9. Distress / liquidation path works: trigger `enterDistressFromThresholds()`, escalate through `enterLiquidationAfterCureFailure()`, fund liquidation proceeds, and then close through `closeLiquidationProtocol()`.
10. Exit path works where required: fund `BuybackVault`, queue and execute a buyback price, activate buyback, approve the vault, and redeem through `redeemToBuyback(...)`.

Note: `Deploy.s.sol` is a convenience owner-led rollout. `DeployGovernedSystem.s.sol`
solves the ownership problem by deploying modules directly under the timelock,
but a fully governed production deployment still cannot complete all owner-only
configuration in one broadcast because `CoreTimelock` enforces a minimum
`1 hours` delay. After governed deployment, the owner-only bootstrap actions
must still be queued and executed through the timelock. After bootstrap, call
`CoreTimelock.disableOwnerBypass()` so the timelock owner cannot continue to
act as an implicit proposer / executor / canceller.

Governed bootstrap is now scripted in two additional steps:

```bash
zsh script/preflight-governed-testnet.sh bootstrap
zsh script/queue-governed-bootstrap.sh
```

Wait until `TIMELOCK_DELAY` has elapsed, then:

```bash
zsh script/execute-governed-bootstrap.sh
```

Those scripts queue and execute a single batch that:

- wires `RoleManager` across the governed modules,
- wires `MigrationCoordinator` across the migratable modules,
- binds `SteamRevenueToken` to `RevenueDistributor`,
- registers `SecondaryTradingVenue` and `MatchingEngine` in
  `TransferVenueRegistry`,
- wires `SignedOrderBook`, `SettlementRouter`, and `MatchingEngine`,
- registers live modules in `MigrationCoordinator`,
- grants guardian roles to `SystemEmergencyController`,
- wires `SystemEmergencyController` as the lifecycle controller for the
  issuance, distribution, buyback, and market modules,
- configures the reserve floors, coverage thresholds, reporting-default
  threshold, and distress cure period,
- optionally grants delegated admin roles and a delegated
  `TransferVenueRegistry.registryAdmin`,
- and optionally grants system allowlist-bypass roles to treasury and the core
  operational contracts.

Important: `disableOwnerBypass()` is still not part of the queued batch. It
must be called separately by `TIMELOCK_OWNER` after bootstrap has completed and
the intended proposer / executor / canceller addresses have been validated.
`execute-governed-bootstrap.sh` now stops after the bootstrap batch when
`EXPECT_OWNER_BYPASS_DISABLED=true` and prints that next step explicitly,
rather than auto-running a release gate that must fail until owner bypass is
disabled.

Production note: `DeployGovernedSystem.s.sol` now rejects any `TIMELOCK_OWNER`
address with no deployed code. The governed deployment path therefore fails if
the timelock owner is a plain EOA.

After bootstrap and after `disableOwnerBypass()` has been called, run the
governance verifier:

```bash
zsh script/verify-governance-posture.sh
```

That verifier checks:

- `CoreTimelock.owner()` equals `TIMELOCK_OWNER`,
- `CoreTimelock.minDelay()` still equals `TIMELOCK_DELAY`,
- `TIMELOCK_OWNER` has deployed code and therefore is not an EOA,
- proposer / executor / canceller assignments match the expected addresses,
- all core modules are still owned by the timelock,
- and, by default, `ownerBypassDisabled()` is already `true`.

Then run the bootstrap consistency validator:

```bash
zsh script/validate-governed-bootstrap.sh
```

That validator checks:

- role-manager wiring across token, sale, distributor, buyback, venue, risk,
  matching, and controller modules,
- migration-coordinator wiring and active-module registration,
- token/distributor/pool/vault/venue product and settlement pair consistency,
- emergency guardian wiring and guardian role grants,
- `TransferVenueRegistry`, `SignedOrderBook`, `SettlementRouter`, and
  `MatchingEngine` connection integrity,
- matching-engine fee recipient and fee model values,
- policy URI consistency for token, registry, venue, and market policy layers,
- optional delegated operator role grants,
- and expected runtime flags such as transfer restrictions and investor
  eligibility enforcement.

The full launch-candidate gate is:

```bash
zsh script/release-governed-testnet.sh
```

For a shorter read-only PASS/FAIL summary without the local test run, use:

```bash
zsh script/launch-readiness-summary.sh
```

That wrapper now enforces the intended sequence:

1. local build and tests,
2. governance-posture verification, including the expected timelock delay,
3. governed-bootstrap validation,
4. concise launch-readiness summary.

Note: the script only auto-releases sale inventory if `TREASURY_ADDRESS` is the
same wallet as the broadcast deployer. Otherwise the designated treasury wallet
must later call `releaseTreasuryInventory(...)` directly.

## 5. Post-Deployment Record

Record:

- settlement token contract address
- `SteamRevenueToken` contract address
- `PrimaryIssuancePool` contract address
- `RevenueDistributor` contract address
- `BuybackVault` contract address
- `SecondaryTradingVenue` contract address
- `TransferVenueRegistry` contract address
- `SignedOrderBook` contract address if used
- `MatchingEngine` contract address if used
- `SettlementRouter` contract address if used
- `MarketRiskControls` contract address if used
- `SystemEmergencyController` contract address
- `SteamRevenueAnalytics` contract address
- network name
- transaction hashes

## 6. Optional Post-Deployment Validation Flow

1. Ensure the investor and issuer wallets both hold the selected settlement
   token.
2. Call `proposeRevenueDistributor(...)` on the token.
3. Call `acceptTokenBinding()` on the distributor.
4. Optionally set `RevenueDistributor.venueRegistryAdmin` to the deployed
   `TransferVenueRegistry` if you want the registry contract to control venue
   exclusions.
5. If `SystemEmergencyController` is deployed, confirm it has been assigned as
   the token pause guardian and the emergency guardian on the sale,
   distributor, buyback, secondary-venue, `MatchingEngine`, and
   `MarketRiskControls` layers.
6. Confirm `SystemEmergencyController` is also the lifecycle controller for
   `SteamRevenueToken`, `PrimaryIssuancePool`, `RevenueDistributor`,
   `BuybackVault`, `SecondaryTradingVenue`, `MarketRiskControls`, and
   `MatchingEngine`.
7. Confirm the threshold configuration on `SystemEmergencyController`:
   `requiredClaimReserveFloor`, `requiredBuybackReserveFloor`,
   `minimumClaimReserveCoverageBps`, `minimumBuybackReserveCoverageBps`,
   `maxReportingDefaults`, and `distressCurePeriod`.
8. Optionally call `lockRevenueDistributor()` on the token after verification.
9. Release sale inventory from treasury into `PrimaryIssuancePool`.
10. Approve `PrimaryIssuancePool` to spend the investor settlement token.
11. Purchase `SVT`.
12. Approve `RevenueDistributor` to pull settlement tokens from the issuer or
   operator wallet.
13. Call `schedulePeriodObligation(...)` and `filePeriodReport(...)` where you
    want a formal period obligation tracked on-chain.
14. Call `depositRevenue(...)` or `depositGrossRevenue(...)` with a unique period
    label.
15. The first successful revenue deposit auto-locks the distributor binding if
    it was not locked manually.
16. Configure `SecondaryTradingVenue` as a claim-excluded supported venue
    through `TransferVenueRegistry.registerVenue(...)`.
17. Approve `SecondaryTradingVenue` to escrow a holder listing and create a
    secondary listing.
18. Approve the settlement token to `SecondaryTradingVenue` from a second
    investor wallet and execute a secondary purchase.
19. Optionally configure an additional AMM venue through
    `TransferVenueRegistry.registerVenue(...)`.
20. If the governed rollout was used, verify the queued bootstrap batch has
    executed successfully before live use:
    `RoleManager` should be wired across modules, `MigrationCoordinator`
    should have active modules registered, `TransferVenueRegistry` should show
    both secondary venues as active, and `SignedOrderBook` plus
    `SettlementRouter` should both point to `MatchingEngine`.
18. If the signed-order stack is part of the rollout, approve the router from
    both counterparties and execute one signed order through
    `MatchingEngine.executeOrder(...)`.
19. Call `claimRevenue()` from a holder wallet.
20. If you want to demonstrate redemption, configure `BuybackVault`, fund the
    reserve, approve it to burn `SVT`, and call `redeemToBuyback(...)`.
21. Optional: trigger a controller posture such as
    `activateSettlementTokenIncidentPosture()` and verify the intended freeze
    pattern.
