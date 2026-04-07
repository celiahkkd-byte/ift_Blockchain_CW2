# System Architecture

This document describes the current modular architecture of the `SVT` prototype.
The design is intentionally split into representation, primary-market,
distribution, buyback, and optional secondary-market layers so that each
contract has a clearer operational boundary.

## 1. Architectural Intent

The project is not designed as a generic ERC-20 demo. It is designed as a
tokenised revenue-right system with:

- a fixed-supply product token,
- a separate primary-sale contract,
- a separate revenue-distribution contract,
- a separate buyback-reserve contract,
- a central timelock governance layer,
- a central role registry,
- a migration-coordination layer,
- a deployable secondary-market execution venue,
- a separate secondary-market venue-management contract,
- explicit treasury-inventory discipline,
- and a read-only analytics layer for lifecycle inspection.

## 1A. Governance Assumption and Trust Boundary

The production trust model is not "any timelock deployment is sufficient".
Instead, the architecture assumes:

- `CoreTimelock.owner()` is a multisig or another governed control contract,
- a single-EOA timelock owner is non-production,
- proposer / executor / canceller roles are intentionally assigned and audited,
- all core stateful modules remain owned by the timelock,
- bootstrap configuration is queued and executed through the timelock rather
  than applied directly by a deployer wallet.

This means the deployment boundary is part of the architecture, not an external
footnote. The repository now includes:

- `script/DeployGovernedSystem.s.sol` for timelock-owned deployment from
  genesis,
- timelock batch bootstrap scripts for post-deployment wiring,
- and a governance-posture verifier script that rejects EOA timelock owners and
  mismatched module ownership.

## 2. Contract Responsibilities

### `SteamRevenueToken`

Primary responsibilities:

- ERC-20 representation layer,
- fixed-supply issuance,
- treasury designation and treasury-inventory release,
- queued treasury-address changes after inventory migration,
- metadata and URI anchoring,
- optional transfer restrictions through a central role registry,
- pause and burn,
- treasury migration discipline,
- timelocked unsupported-token recovery for non-core assets,
- forwarding balance changes to the revenue-distribution layer.

Not responsible for:

- settlement-token custody,
- revenue deposit or claims,
- buyback reserve custody,
- primary-sale pricing.

### `PrimaryIssuancePool`

Primary responsibilities:

- sale-pool inventory custody,
- token pricing,
- purchase and purchase-exact logic,
- optional investor allowlist enforcement,
- routing primary-sale proceeds,
- open / close sale controls.
- timelocked unsupported-token recovery for non-core assets.

### `RevenueDistributor`

Primary responsibilities:

- settlement-token custody for holder claims,
- two-step token binding during the pre-live stage,
- `depositRevenue(...)` and `depositGrossRevenue(...)`,
- formal period obligations through `schedulePeriodObligation(...)` and
  `filePeriodReport(...)`,
- holder-share and residual-share accounting,
- period uniqueness,
- canonical period identifiers,
- report URI / hash anchoring with explicit hash-algorithm tagging,
- on-chain reporting-default detection and liquidation-proceeds accounting,
- capped magnified per-share growth so signed transfer corrections and claims
  stay within safe accounting bounds,
- distribution snapshots and records,
- holder claims,
- migration freeze controls for deposits and claims,
- excluding treasury and sale-pool inventory from claimable circulating supply,
- optionally excluding supported secondary-market venue inventory from
  claimable circulating supply when LP or pool addresses are intentionally
  supported,
- queued governance updates for holder-share and residual-recipient policy.
- timelocked unsupported-token recovery for non-core assets.

Only circulating investor-held inventory participates in revenue claims.
Treasury inventory, sale-pool inventory, and any intentionally excluded
secondary-market venue inventory are excluded from eligible distribution supply
by design.

### `BuybackVault`

Primary responsibilities:

- buyback-reserve custody,
- reserve funding and withdrawal,
- queued reserve-withdraw execution,
- buyback price,
- notice period,
- buyback window,
- redemption against reserve,
- migration freeze controls for funding and redemption,
- queued governance updates for price, notice period, and window changes,
- timelocked unsupported-token recovery for non-core assets.

### `SecondaryTradingVenue`

Primary responsibilities:

- escrow secondary-market listings,
- route settlement-token proceeds directly to the seller or the seller's
  chosen proceeds wallet,
- support partial or full secondary purchases,
- keep listed inventory explicit on-chain through `activeListingInventory`,
- support explicit migration closure through the migration coordinator,
- enforce market close controls without touching the core token, distributor,
  or buyback balances,
- recover only unsupported third-party tokens or untracked product inventory.

Not responsible for:

- minting or creating new `SVT`,
- revenue deposit or claims,
- buyback reserve custody,
- AMM policy and venue metadata.

### `TransferVenueRegistry`

Primary responsibilities:

- register supported on-chain secondary-market venues,
- whitelist settlement assets for supported venues,
- store venue configuration for orderbook and AMM-style liquidity,
- mark supported venue addresses as excluded from claimable supply,
- deprecate venues without deleting on-chain policy history,
- expose a reference AMM configuration based on the settlement token and the
  current buyback floor,
- keep transfer-venue policy separate from the token, distributor, and
  buyback contracts.

### `SignedOrderBook`

Primary responsibilities:

- define the EIP-712 order domain and order hash,
- validate maker signatures,
- track cumulative partial fills,
- support nonce cancellation and minimum-valid-nonce invalidation,
- keep signed-order state separate from settlement execution.

### `MatchingEngine`

Primary responsibilities:

- validate maker/taker price compatibility,
- enforce maker-fee caps and protocol fee settings,
- route valid matches into the settlement router,
- support partial fills without venue custody,
- support explicit market closure through emergency or migration controls.

Launch-boundary note:

- settlement notional is rounded up before fee math is applied,
- fee math is then applied to the rounded notional using integer basis-point
  division,
- changed fee policy, changed invalid-order-class policy, or changed
  settlement-asset policy can therefore make a previously signed order become
  non-executable at execution time.

### `SettlementRouter`

Primary responsibilities:

- move product tokens directly from seller to buyer,
- move settlement tokens directly from buyer to seller and fee recipient,
- keep matched trades non-custodial,
- reject unsupported fee-on-transfer behaviour through exact-balance checks.

Launch-boundary note:

- the router is fail-closed for balance-delta mismatches,
- it does not preserve partial settlement when one transfer leg fails,
- it assumes the settlement asset's smallest unit is the economically relevant
  rounding boundary.

### `MarketRiskControls`

Primary responsibilities:

- whitelist supported settlement assets for the signed-order path,
- block invalid order classes,
- enforce a global fee ceiling,
- halt the signed-order market during incidents.

Launch-boundary note:

- policy is checked at execution time, not at signature time,
- halting the market does not auto-cancel existing off-chain orders,
- disabling an order class or removing a settlement asset leaves queued intent
  off-chain but makes affected orders non-executable until makers re-sign under
  the new policy or explicitly cancel.

### `SteamRevenueAnalytics`

Primary responsibilities:

- expose inventory-state views,
- expose revenue-coverage views,
- expose buyback-coverage views,
- expose policy and operational state,
- expose sale-pool state in one read-only inspection layer.

This contract is an inspection and audit convenience layer. The core product
does not depend on it to issue tokens, process claims, or execute buybacks.
Because it aggregates multiple module reads, production front ends may prefer
off-chain batching or Multicall3-style aggregation.

### `CoreTimelock`

Primary responsibilities:

- hold ownership of core modules in a governed deployment,
- queue and execute high-risk calls after a minimum delay,
- separate proposal and execution from immediate admin actions,
- provide a single execution path for governance-controlled module binding and
  policy changes.

### `RoleManager`

Primary responsibilities:

- maintain central role assignments for admins, guardians, operators, and
  allowlist participants,
- separate compliance and operational authority from module ownership,
- let product modules query one role source instead of duplicating
  responsibility across each contract.

### `MigrationCoordinator`

Primary responsibilities:

- register active modules by type,
- mark legacy modules as deprecated,
- publish successor modules and cut-off times,
- emit migration events for front ends, operators, and auditors,
- push coordinated migration freeze signals into sale, revenue, buyback,
  custodial-venue, and matching-engine layers.
- expose the active module source and a migration finalisation point so front
  ends can distinguish live modules from legacy reconciled modules.

### `SystemEmergencyController`

Primary responsibilities:

- coordinate named emergency postures across the token, sale, distribution,
  buyback, custodial secondary-venue, and signed-order execution layers,
- measure reserve coverage, payout shortfall, reporting defaults, and cure
  failure through a protocol lifecycle state machine,
- move the system between `Normal`, `Distress`, `Liquidation`, and `Closed`,
- let a designated emergency actor trigger a coherent response to a settlement
  incident, venue incident, cash-flow incident, or full-stop event,
- keep emergency orchestration separate from asset custody and routine
  governance.

Not responsible for:

- minting or inventory release,
- revenue deposit or claim accounting,
- reserve custody,
- secondary-market pricing, or
- analytics.

## 3. Fund Flow

### Primary Issuance Path

1. `SVT` is minted once to treasury at deployment.
2. Treasury releases a labelled tranche into `PrimaryIssuancePool`.
3. An investor pays the settlement token into the sale contract.
4. `PrimaryIssuancePool` routes proceeds to the proceeds recipient.
5. The investor receives `SVT`.

### Revenue Distribution Path

1. The owner proposes the distributor and the distributor contract accepts the
   binding before the system goes live.
2. The issuer or revenue operator transfers settlement tokens into
   `RevenueDistributor`.
3. Each formal period is linked to a unique label plus disclosure metadata.
4. The first successful revenue deposit locks the distributor binding if it was
   not already locked manually.
5. `RevenueDistributor` allocates claims only across circulating investor-held
   supply.
6. Holders later call `claimRevenue()`.

### Governance Path

1. `CoreTimelock` owns the core product modules in the governed deployment
   model.
2. High-risk calls are scheduled and only become executable after the timelock
   delay.
3. `RoleManager`, `MigrationCoordinator`, and module-level owner functions are
   all updated through that delayed execution path.

### Role and Compliance Path

1. `RoleManager` stores operational roles such as metadata admin, reserve
   manager, and emergency operator.
2. It can also store compliance roles such as eligible investor and
   allowlist-bypass assignments.
3. `SteamRevenueToken` and `PrimaryIssuancePool` can optionally enforce those
   roles on transfers and purchases.

### Buyback / Redemption Path

1. The issuer transfers settlement tokens into `BuybackVault`.
2. The issuer configures a price, notice period, and optional window.
3. A holder approves `BuybackVault` to burn `SVT`.
4. The holder calls `redeemToBuyback(...)`.
5. `BuybackVault` burns the token through `burnFrom(...)` and pays the quoted
   settlement-token amount.

### Secondary-Market Path

1. The issuer may deploy `SecondaryTradingVenue`.
2. A holder approves the venue and escrows listed inventory into it.
3. A second investor purchases all or part of the listing in the settlement
   token.
4. The venue routes settlement-token proceeds to the seller and transfers `SVT`
   to the buyer.
5. If the venue is registered as claim-excluded, listed inventory stays outside
   claimable supply while escrowed.

### Signed-Order Market Path

1. The issuer may deploy `SignedOrderBook`, `MatchingEngine`,
   `SettlementRouter`, and `MarketRiskControls`.
2. A maker signs an off-chain order and approves `SettlementRouter` for the
   relevant asset leg.
3. A taker approves `SettlementRouter` for the counter-asset leg.
4. The taker calls `MatchingEngine.executeOrder(...)`.
5. `SignedOrderBook` validates the signature and updates fill state.
6. `SettlementRouter` settles directly between the two counterparties without
   resting venue custody.

### Secondary-Market Governance Path

1. The issuer may deploy `TransferVenueRegistry`.
2. The distributor owner designates it as `venueRegistryAdmin`.
3. `SecondaryTradingVenue` or a supported AMM venue is registered through the
   registry.
4. If a venue should not absorb claimable revenue, it is marked as excluded
   from claimable supply.
5. Trading then occurs through the custodial listing venue, the signed-order
   path, or the supported external venue while the distributor continues to
   reserve claims for circulating investor-held balances only.

### Coordinated Emergency Path

1. The issuer may deploy `SystemEmergencyController`.
2. The token pause guardian and the emergency-guardian roles on sale,
   distributor, buyback, and secondary venue may be delegated to it.
3. A named emergency posture can then be activated with one call instead of a
   sequence of ad hoc role actions.
4. Module resumption remains a governed operational step rather than an
   automatic on-chain unfreeze.

### Migration Path

1. `MigrationCoordinator` registers the active module for each core module
   type.
2. When a replacement is needed, the old module is marked deprecated and a
   successor plus cut-off time are published on-chain.
3. The coordinator can then freeze new deposits, new claims, new sale
   purchases, or new venue activity in the old module.
4. Off-chain operators reconcile balances and direct users toward the
   successor module recorded on-chain.
5. `moduleLifecycleState(...)` and `moduleLifecycleFacts(...)` expose whether a
   module is active, standby, deprecated pre-cutoff, deprecated post-cutoff, or
   finalized legacy state.
6. `moduleOperationPolicy(...)` exposes the expected protocol mode for the
   legacy module and whether the contract still accepts fresh economic ingress
   or only residual unwind behaviour.
7. `migrationURI` is the authoritative migration-plan artifact; `completionURI`
   is the authoritative reconciliation / completion artifact published at
   `finalizeMigration(...)`.

The migration path is therefore a state machine rather than a vague admin
gesture:

- `ACTIVE`: normal routed write target,
- `DEPRECATED_PRE_CUTOFF`: legacy module with ingress frozen and successor
  disclosed,
- `DEPRECATED_POST_CUTOFF`: legacy module after cut-off; unwind and
  reconciliation only,
- `FINALIZED_LEGACY`: historical source only after explicit reconciliation
  finalization.

Module-specific freeze flags sit underneath that state machine. They define
which calls revert during migration:

- `PrimaryIssuancePool`: new sale entry should revert once migration close is
  active,
- `RevenueDistributor`: deposits and/or claims should revert according to the
  selected migration freeze flags,
- `BuybackVault`: reserve funding and/or redemption should revert according to
  migration freeze flags,
- `SecondaryTradingVenue`: new listings and purchases should revert while seller
  unwind paths may remain available,
- `MatchingEngine`: new executions should revert while order cancellation and
  nonce invalidation remain available to revoke stale intent.

That distinction is now machine-readable. A deprecated module can therefore be
both:

- in an `UNWIND_ONLY` or `RECONCILIATION_ONLY` protocol mode, and
- flagged as misconfigured if its legacy contract still accepts fresh ingress.

## 4. Inventory States

### Treasury Inventory

Unreleased fixed-supply inventory still held by treasury.

Use:

- future financing through staged release,
- treasury-managed inventory policy,
- reserve inventory not yet circulating.

### Sale-Pool Inventory

Inventory already moved into `PrimaryIssuancePool` but not yet sold.

Use:

- visible primary-market inventory,
- separation between treasury custody and sale-ready inventory,
- non-circulating inventory that should not participate in revenue claims.

### Circulating Supply

Investor-held `SVT` outside treasury and outside the sale pool.

Use:

- revenue claims,
- transfers,
- secondary trading,
- optional buyback redemption.

If the issuer supports a dedicated AMM or LP venue, that venue can be marked as
excluded from claimable supply so pool inventory does not trap claimable
revenue.

### Burned Supply

Supply removed through `burn(...)`, `burnFrom(...)`, or `redeemToBuyback(...)`.

Effect:

- `totalSupply` decreases,
- the burned amount no longer exists for future financing,
- the fixed-supply narrative remains intact because no replacement mint path is
  introduced.

## 5. Role Model

### `owner`

Administrative role responsible for:

- contract-level configuration,
- assigning delegated admins and emergency guardians,
- treasury migration discipline,
- distributor binding and lock decisions.

### delegated admins and guardians

Operational authority can be delegated at the module level:

- `metadataAdmin` and `treasuryAdmin` on the token layer,
- `saleAdmin` and `emergencyGuardian` on the sale layer,
- `distributionAdmin`, `revenueOperator`, and `emergencyGuardian` on the
  revenue layer,
- `buybackAdmin`, `reserveManager`, and `emergencyGuardian` on the buyback
  layer.

This reduces day-to-day reliance on a single owner EOA while keeping a clear
root-governance anchor.

Sensitive non-core asset recovery also follows a delayed queue-and-execute path
rather than immediate owner withdrawal.

For stronger production governance, the system emergency controller can be
assigned a separate `emergencyOperator` without changing module ownership.

### `treasury`

Operational inventory role responsible for:

- holding unreleased token inventory,
- releasing labelled treasury tranches,
- migrating treasury inventory before any treasury-reference update.

### `revenueOperator`

Operational reporting role responsible for:

- depositing revenue,
- linking distributions to disclosure artifacts,
- executing recurring distribution operations without requiring the owner wallet
  for every period.

### holders

Investor role responsible for:

- holding and transferring `SVT`,
- claiming revenue,
- approving and using the optional buyback vault.

## 6. Trust Boundaries

### SPV Issuer

Trusted to:

- structure the product,
- control the treasury and sale path,
- deposit revenue honestly,
- maintain disclosure metadata,
- operate optional buyback support.

### Treasury Wallet

Trusted to:

- hold unreleased inventory,
- release tranches intentionally,
- migrate inventory before treasury rotation.

### Revenue Layer

The revenue contract is trusted to:

- keep settlement-token claim liquidity,
- prevent duplicate accounting periods,
- treat treasury and sale-pool inventory as non-claimable.

It also supports an emergency pause path so deposits and claims can be halted if
reporting, settlement, or accounting issues are detected.

### Buyback Layer

The buyback contract is trusted to:

- keep reserve custody separate from claim liquidity,
- respect the configured notice and window rules,
- redeem only against funded reserves,
- check both the reserve ledger and the actual settlement-token balance during
  redemption.

It also supports an emergency pause path so redemptions and reserve operations
can be stopped if reserve integrity or settlement-token behavior becomes
questionable.

## 7. Settlement-Token Assumptions

The system is designed for standard ERC-20 settlement tokens. It now uses
safe-transfer wrappers and exact-balance checks for inbound funding flows.

Practical implication:

- standard ERC-20 tokens and typical USDC-style settlement assets are the
  intended target,
- fee-on-transfer settlement tokens are intentionally rejected,
- rebasing settlement tokens are unsupported,
- highly custom settlement tokens with blacklist, pause, upgrade, or unusual
  admin behaviors still create product-level operational risk,
- a settlement-token incident should trigger a coordinated defensive posture
  rather than be treated as a normal operating condition.

For the market stack specifically, this also means:

- settlement-asset policy changes are not grandfathered for already signed
  orders,
- changing or removing a settlement asset can strand off-chain order intent even
  though it does not trap non-custodial inventory,
- operators should expect to halt, cancel, and re-price stale liquidity rather
  than rely on silent continuity across policy changes.

## 8. Physical Liquidity Separation

The current architecture now implements physical, not merely accounting,
separation:

- holder-claim liquidity sits in `RevenueDistributor`,
- buyback reserve liquidity sits in `BuybackVault`,
- primary-sale payment flow sits in `PrimaryIssuancePool`,
- token inventory sits in `SteamRevenueToken` balances.

This separation prevents the earlier risk of claim liquidity and buyback reserve
competing for the same settlement-token balance.

## 9. Lifecycle View

The intended lifecycle is:

1. asset selection and value thesis,
2. fixed-supply issuance,
3. treasury-inventory allocation,
4. primary sale,
5. period-obligation scheduling and reporting,
6. on-chain revenue deposit and disclosure anchoring,
7. holder claim,
8. secondary transfer or OTC exit,
9. optional funded buyback / redemption,
10. threshold-driven Distress if coverage or reporting fails,
11. liquidation funding and holder residual claims if cure fails,
12. final protocol closure once balances reconcile.

## 10. Emergency State Matrix

The recommended posture mapping is:

- secondary-venue incident -> close `SecondaryTradingVenue`,
- primary/secondary market freeze -> close `PrimaryIssuancePool` and
  `SecondaryTradingVenue`,
- revenue/buyback incident -> pause `RevenueDistributor` and `BuybackVault`,
- settlement-token incident -> close sale and secondary trading, pause
  distributor and buyback,
- full stop -> additionally pause token transfers.

The current protocol adds a threshold-driven lifecycle on top of that matrix:

- `Normal` -> ordinary issuance, transfer, reporting, deposit, and claim flow,
- `Distress` -> issuance and venue-led trading closed; reporting, corrective
  deposits, and holder claims remain live,
- `Liquidation` -> ordinary market activity restricted; liquidation proceeds
  and holder residual claims remain live,
- `Closed` -> no further ordinary operation.

The detailed matrix is documented in
[emergency-matrix.md](/Users/celiawong/Desktop/BH_007blockchain_CW2/docs/emergency-matrix.md).

## 11. Analytics Layer

`SteamRevenueAnalytics` exposes a dedicated read-only system view.

It reports:

- treasury inventory,
- sale-pool inventory,
- circulating supply,
- burned supply,
- claimable revenue,
- claim-liquidity coverage,
- buyback-liquidity coverage,
- current policy configuration,
- current pool state,
- and selected operational indicators.

This layer is deliberately non-custodial and non-privileged. It exists to make
the product easier to inspect in Remix, explain in the report, and validate as a
structured tokenisation prototype.
