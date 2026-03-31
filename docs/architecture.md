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
- a deployable secondary-market execution venue,
- a separate secondary-market venue-management contract,
- explicit treasury-inventory discipline,
- and a read-only analytics layer for lifecycle inspection.

## 2. Contract Responsibilities

### `SteamRevenueToken`

Primary responsibilities:

- ERC-20 representation layer,
- fixed-supply issuance,
- treasury designation and treasury-inventory release,
- queued treasury-address changes after inventory migration,
- metadata and URI anchoring,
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
- routing primary-sale proceeds,
- open / close sale controls.
- timelocked unsupported-token recovery for non-core assets.

### `RevenueDistributor`

Primary responsibilities:

- settlement-token custody for holder claims,
- two-step token binding during the pre-live stage,
- `depositRevenue(...)` and `depositGrossRevenue(...)`,
- holder-share and residual-share accounting,
- period uniqueness,
- canonical period identifiers,
- report URI / hash anchoring with explicit hash-algorithm tagging,
- capped magnified per-share growth so signed transfer corrections and claims
  stay within safe accounting bounds,
- distribution snapshots and records,
- holder claims,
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
- queued governance updates for price, notice period, and window changes,
- timelocked unsupported-token recovery for non-core assets.

### `SecondaryTradingVenue`

Primary responsibilities:

- escrow secondary-market listings,
- route settlement-token proceeds directly to the seller or the seller's
  chosen proceeds wallet,
- support partial or full secondary purchases,
- keep listed inventory explicit on-chain through `activeListingInventory`,
- enforce market close controls without touching the core token, distributor,
  or buyback balances,
- recover only unsupported third-party tokens or untracked product inventory.

Not responsible for:

- minting or creating new `SVT`,
- revenue deposit or claims,
- buyback reserve custody,
- AMM policy and venue metadata.

### `SecondaryMarketManager`

Primary responsibilities:

- register supported on-chain secondary-market venues,
- store venue configuration for AMM-style liquidity,
- mark supported venue addresses as excluded from claimable supply,
- expose a reference AMM configuration based on the settlement token and the
  current buyback floor,
- keep secondary-market policy separate from the token, distributor, and
  buyback contracts.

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

### `SystemEmergencyController`

Primary responsibilities:

- coordinate named emergency postures across the token, sale, distribution,
  buyback, and secondary-market execution layers,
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

### Secondary-Market Governance Path

1. The issuer may deploy `SecondaryMarketManager`.
2. The distributor owner designates it as `secondaryMarketAdmin`.
3. `SecondaryTradingVenue` or a supported AMM venue is registered through the
   manager.
4. If a venue should not absorb claimable revenue, it is marked as excluded
   from claimable supply.
5. Trading then occurs through the deployable orderbook venue or the supported
   external venue while the distributor continues to reserve claims for
   circulating investor-held balances only.

### Coordinated Emergency Path

1. The issuer may deploy `SystemEmergencyController`.
2. The token pause guardian and the emergency-guardian roles on sale,
   distributor, buyback, and secondary venue may be delegated to it.
3. A named emergency posture can then be activated with one call instead of a
   sequence of ad hoc role actions.
4. Module resumption remains a governed operational step rather than an
   automatic on-chain unfreeze.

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
5. off-chain reporting,
6. on-chain revenue deposit and disclosure anchoring,
7. holder claim,
8. secondary transfer or OTC exit,
9. optional funded buyback / redemption,
10. optional supply retirement through burn.

## 10. Emergency State Matrix

The recommended posture mapping is:

- secondary-venue incident -> close `SecondaryTradingVenue`,
- primary/secondary market freeze -> close `PrimaryIssuancePool` and
  `SecondaryTradingVenue`,
- revenue/buyback incident -> pause `RevenueDistributor` and `BuybackVault`,
- settlement-token incident -> close sale and secondary trading, pause
  distributor and buyback,
- full stop -> additionally pause token transfers.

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
