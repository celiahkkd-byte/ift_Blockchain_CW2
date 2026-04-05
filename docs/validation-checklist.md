# Validation Checklist

This file is intended to show that the product owner has reviewed the system
rather than copying code without verification.

## 1. Contract-Level Checks

Before submission, confirm:

- token name, symbol, decimals, fixed supply, and treasury settings are correct,
- if governed deployment is intended, `CoreTimelock` owns the core product
  modules,
- if governed deployment is intended, use `script/DeployGovernedSystem.s.sol`
  rather than the owner-led convenience deploy script,
- if governed deployment is intended, `RoleManager` and
  `MigrationCoordinator` are themselves owned by the timelock,
- if governed deployment is intended, `CoreTimelock.owner()` is not an EOA and
  is the approved production governance address,
- if governed deployment is intended, `TIMELOCK_PROPOSER`,
  `TIMELOCK_EXECUTOR`, and `TIMELOCK_CANCELLER` match the intended governance
  design rather than temporary test values,
- if governed deployment is intended, `CoreTimelock.minDelay()` still matches
  the reviewed `TIMELOCK_DELAY` value used for the governed release scripts,
- if governed deployment is intended, `CoreTimelock.ownerBypassDisabled()` is
  set to `true` after bootstrap,
- if governed deployment is intended, the queued bootstrap batch has actually
  executed and `RoleManager`, `MigrationCoordinator`, `TransferVenueRegistry`,
  `SignedOrderBook`, `SettlementRouter`, and `MatchingEngine` all show the
  intended live wiring,
- if governed deployment is intended, `script/VerifyGovernancePosture.s.sol`
  passes against the deployed addresses before the system is treated as live,
- if governed deployment is intended, `script/ValidateGovernedBootstrap.s.sol`
  also passes so the live role wiring, migration wiring, venue registration,
  fee model, policy URIs, and guardian configuration are all audited against
  the intended rollout values,
- if governed deployment is intended, `script/release-governed-testnet.sh`
  passes only after bootstrap execution and the explicit
  `disableOwnerBypass()` step,
- for owner-led Sepolia deployment, the deploy command uses
  `--broadcast --slow -vv` rather than a faster broadcast mode,
- if a prior owner-led deployment failed after on-chain activity started,
  prefer a clean redeployment using a fresh wallet and the restart guidance in
  `docs/redeployment-checklist.md`,
- treasury inventory and sale-pool inventory are distinct,
- any treasury rotation happened only after inventory migration,
- the product uses staged treasury release rather than post-launch minting,
- the settlement token address is the intended ERC-20 for the demonstration,
- the chosen settlement token is not a fee-on-transfer token for product flows,
- delegated admin and guardian roles match the intended operating model,
- the intended production posture is documented honestly if `owner` is still a
  single-wallet demo address,
- unsupported-token recovery uses a queued and delayed governance process rather
  than immediate owner extraction,
- recovery-sensitive modules retain at least the minimum `1 day` recovery delay
  and, if no override is intended, the default `3 day` delay remains intact,
- `RevenueDistributor` is bound through
  `proposeRevenueDistributor(...) -> acceptTokenBinding()`,
- the distributor binding remains editable only during the pre-live stage,
- the binding is manually locked or expected to auto-lock on first revenue
  deposit,
- `holderRevenueShareBps` and `residualRevenueRecipient` match the chosen policy,
- sensitive distributor and buyback policy changes either respected the
  governance delay or were intentionally configured with the minimum supported
  governance delay for a controlled demonstration,
- governance delays are never reduced below the system minimum of `1 hours`,
- `PrimaryIssuancePool` price and proceeds routing match the report narrative,
- if allowlist mode is intended, transfer restrictions and investor-eligibility
  flags are set intentionally and the required eligible / bypass roles are
  populated in `RoleManager`,
- `BuybackVault` configuration matches any optional value-support narrative,
- `contractURI`, `assetDocumentURI`, and `policyURI` point to the intended disclosure files.
- if the optional secondary-market layer is deployed, `transferVenuePolicyURI`
  points to the intended venue-policy metadata,
- if `SecondaryTradingVenue` is deployed, its product token and settlement token
  match the intended market pair,
- if the signed-order stack is deployed, `SignedOrderBook`, `MatchingEngine`,
  `SettlementRouter`, and `MarketRiskControls` are wired to the intended
  product/settlement pair and fee recipient,
- if `SystemEmergencyController` is deployed, it is intentionally assigned as
  the token pause guardian and the emergency guardian on the sale,
  distributor, buyback, secondary-venue, `MatchingEngine`, and
  `MarketRiskControls` layers,
- if `SystemEmergencyController` is deployed, it is also intentionally wired as
  the lifecycle controller on the token, sale, distributor, buyback, venue,
  market-risk, and matching-engine modules,
- the configured V2 reserve floors, coverage ratios, reporting-default
  threshold, and distress cure period on `SystemEmergencyController` match the
  reviewed deployment values,
- if `SystemEmergencyController` is role-managed, `EMERGENCY_OPERATOR_ROLE` is
  granted intentionally in `RoleManager`,
- if `MigrationCoordinator` is deployed, the intended active modules and any
  deprecated modules are registered with the correct type and successor data,
- if `MigrationCoordinator` is used for a real migration, `activeModuleByType`
  points to the intended successor before `finalizeMigration(...)` is called,
- if `MigrationCoordinator` is used for a real migration,
  `moduleLifecycleState(...)` and `moduleLifecycleFacts(...)` report the
  expected state, successor-active flag, cut-off flag, `migrationURI`, and
  `completionURI`,
- if `MigrationCoordinator` is used for a real migration,
  `moduleOperationPolicy(...)` reports the intended protocol mode and does not
  flag `migrationGuardMismatch`,
- the selected settlement token has been reviewed against
  `docs/settlement-token-policy.md`,
- if `TransferVenueRegistry` is used, `venueRegistryAdmin` is assigned
  intentionally and only after the distributor is the intended live instance.

## 2. Functional Checks

The following behaviours should be manually understood and, where possible,
demonstrated:

- `transfer(...)`, `approve(...)`, and `transferFrom(...)` work as ERC-20 flows,
- `releaseTreasuryInventory(...)` moves fixed-supply inventory without changing
  `totalSupply`,
- `purchase(...)` and `purchaseExactTokens(...)` sell token inventory through the
  primary-market layer,
- if allowlist mode is enabled, non-eligible buyers or recipients are blocked
  by the sale or token layer as intended,
- `depositRevenue(...)` and `depositGrossRevenue(...)` live in
  `RevenueDistributor`, not in the token itself,
- if the V2 obligation path is used, `schedulePeriodObligation(...)` and
  `filePeriodReport(...)` are exercised coherently before the relevant deposit,
- magnified per-share accounting remains within its signed-correction bound so
  transfer hooks and claims cannot deadlock from unchecked growth,
- repeated use of the same formal accounting-period label is rejected,
- padded or whitespace-variant accounting-period labels are rejected as
  non-canonical,
- each formal distribution creates a matching snapshot record,
- each recorded report hash includes the intended hash algorithm annotation when
  a hash is supplied,
- treasury and sale-pool inventory do not participate in holder claims,
- registered secondary-market venue inventory is excluded from eligible
  distribution supply when the optional venue layer is used,
- previously accrued claims remain with the pre-transfer holder rather than
  moving with post-distribution token transfers,
- `claimRevenue()` only depends on distributor-funded claim liquidity,
- if `MigrationCoordinator` is used, deprecated modules can be marked on-chain
  and migration freeze controls behave as intended,
- if `MigrationCoordinator` is used, migration completion is only finalised
  after successor activation and cut-off,
- if `MigrationCoordinator` is used, the migration notice artifact and final
  reconciliation artifact are both published and point to the intended
  off-chain evidence set,
- legacy modules reject the new-ingress calls that should be closed for their
  module family while still permitting only the intended unwind paths,
- legacy modules that are deprecated or finalized do not show a
  `moduleOperationPolicy(...)` ingress mismatch,
- queued policy updates cannot execute before the configured governance delay,
- if `CoreTimelock` is used, high-risk parameter changes only succeed through
  the timelock execution path,
- `pause()` / `unpause()` controls exist at the token layer and emergency pause
  paths exist in the distributor and buyback layers,
- if `SystemEmergencyController` is deployed, its settlement-token, market, and
  full-stop postures produce the intended coordinated freezes,
- if the V2 lifecycle path is used, reserve shortfall, reporting default,
  distress cure, liquidation proceeds, and closure transitions behave as
  intended,
- `fundBuybackReserve(...)` preloads reserve liquidity in `BuybackVault`,
- `setMinimumBuybackNoticePeriod(...)` and `setBuybackWindow(...)` constrain the
  buyback path,
- `redeemToBuyback(...)` burns tokens and pays from the vault reserve,
- `SecondaryTradingVenue.createListing(...)` escrows already-issued inventory
  rather than minting new inventory,
- `SecondaryTradingVenue.purchase(...)` routes settlement-token proceeds to the
  seller and returns listed inventory to circulating supply,
- `SignedOrderBook` validates signatures and blocks cancelled or stale nonces,
- `MatchingEngine.executeOrder(...)` supports the intended maker/taker flow and
  routes non-custodial settlement through `SettlementRouter`,
- `MarketRiskControls` trading halts and blocked-order classes behave as
  intended for the signed-order path,
- expired secondary listings can be closed so stranded venue inventory does not
  remain claim-excluded indefinitely,
- if `TransferVenueRegistry` is deployed, `registerVenue(...)` can register a
  supported venue, set venue policy fields, and toggle claim exclusion without
  changing token, distributor, or vault custody,
- queued unsupported-token recovery cannot execute before the configured delay,
- `burn(...)` and `burnFrom(...)` reduce supply,
- `pause()` and `unpause()` control transfer activity at the token layer.

If the analytics layer is deployed, also confirm that:

- treasury inventory, sale-pool inventory, circulating supply, and burned supply
  match the expected lifecycle stage,
- revenue-liquidity coverage and buyback-liquidity coverage reflect expected
  funding,
- pool-state views match the observed primary-sale configuration,
- governance-delay views match the intended demo or production-style setting.
- if the optional secondary-market layer is deployed, excluded venue inventory
  and `venueRegistryAdmin` views match the intended venue setup.

## 3. Build and Test Checks

Local validation commands:

```bash
forge build --offline
forge test -q --offline
zsh script/validate-clean.sh
zsh script/release-governed-testnet.sh
zsh script/launch-readiness-summary.sh
```

`validate-clean.sh` is a convenience wrapper that keeps the local validation
output clean by suppressing Foundry's non-critical local-chain explorer warning.

At the time of writing, the repository test suite covers:

- token-layer fixed supply, treasury release, pause, burn, and ownership,
- primary-sale pricing, purchase, inventory withdrawal, and recovery guards,
- delayed recovery governance for unsupported third-party assets,
- revenue deposits, distribution records, gross splits, operator deposits, and
  period uniqueness,
- claims bounded by funded distributor liquidity,
- buyback reserve funding, notice periods, windows, and redemption,
- analytics coverage across inventory, revenue, buyback, and policy state,
- transfer-venue registry registration, claim exclusion, settlement-asset
  policy, and reference AMM-band logic,
- secondary-market listing, purchase, cancellation, and venue recovery guards,
- signed-order hashing, maker/taker execution, nonce invalidation, and trading
  halts,
- dedicated module tests for `CoreTimelock`, `RoleManager`,
  `MigrationCoordinator`, `SignedOrderBook`, `SettlementRouter`, and
  `MarketRiskControls`,
- fuzz coverage for inventory conservation, venue-exclusion accounting, and
  signed-order fill ceilings,
- coordinated emergency postures across token, sale, distributor, buyback, and
  secondary venue,
- V2 lifecycle tests for reporting default, reserve or shortfall triggers,
  Distress entry, Distress cure, liquidation proceeds, and closure,
- full cross-module lifecycle behaviour.
- timelock-owned production deployment, central role assignments, allowlist
  enforcement, migration deprecation, and central emergency-operator control.

## 4. Remix Deployment Checks

During the Sepolia demonstration, confirm:

1. `SteamRevenueToken` deploys successfully in Remix.
2. `PrimaryIssuancePool` deploys successfully in Remix.
3. `RevenueDistributor` deploys successfully in Remix.
4. `BuybackVault` deploys successfully in Remix.
5. `SecondaryTradingVenue` deploys successfully in Remix.
6. `SystemEmergencyController` deploys successfully in Remix if the full system
   stack is being demonstrated.
7. Optional: `TransferVenueRegistry` deploys successfully in Remix.
8. `proposeRevenueDistributor(...)` is called on the token.
9. `acceptTokenBinding()` is called on the distributor.
10. If `SystemEmergencyController` is used, it is assigned as the token pause
    guardian and the emergency guardian on the sale, distributor, buyback, and
    secondary venue.
11. `lockRevenueDistributor()` is called or the operator understands that the
   first revenue deposit auto-locks the binding.
12. Optional: if `TransferVenueRegistry` is used, it is set as
   `venueRegistryAdmin` and any AMM/venue address intended to hold inventory is
   registered through `registerVenue(...)`.
13. Treasury inventory is moved into the sale contract.
14. The investor approves and purchases `SVT`.
15. A holder approves `SecondaryTradingVenue` and creates a secondary listing.
16. A second investor approves the venue and executes a secondary purchase.
17. Optional: if the signed-order stack is used, a signed maker order is
    executed through `MatchingEngine`.
18. The issuer or operator deposits revenue through the distributor.
19. The holder calls `claimRevenue()`.
20. Optional buyback steps are only demonstrated if fully funded and configured.
21. Optional: one emergency posture is exercised and its effects are confirmed.

## 5. Explanation Checks for the Report

The written report should clearly explain:

- what the token holder receives,
- what the token holder does not receive,
- why the asset has value,
- why token value and token price may diverge,
- why tokenisation improves access or administration,
- how treasury inventory differs from sale inventory and circulating supply,
- how revenue claims differ from buyback redemptions,
- how primary-market inventory differs from optional secondary-market venue
  inventory,
- why supported AMM or LP venue addresses may be excluded from claimable
  distribution supply,
- whether the optional buyback path exists and how it is funded,
- what emergency posture exists for settlement-token incidents or venue
  incidents,
- which settlement-token classes are supported and which are intentionally
  unsupported,
- what limitations or risks remain off-chain.

## 6. Investor-Facing Sanity Check

Before final submission, ask whether a potential investor could answer:

- What am I buying?
- How do I receive value from holding the token?
- Which contract handles sale, which handles claims, and which handles buyback?
- Can I transfer or sell it later?
- If a supported AMM or venue exists, how is that venue kept outside claimable
  supply?
- How is future financing handled without minting?
- What are the main risks?

If any of these remain unclear, the documentation still needs work.
