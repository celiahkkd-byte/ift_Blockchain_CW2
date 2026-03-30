# System Architecture

This document describes the current contract architecture, the main cash-flow
paths, the token-inventory lifecycle, and the trust boundaries used in the
`SVT` prototype.

## 1. Architectural Intent

The project is not designed as a generic ERC-20 demo. It is designed as a
tokenised revenue-right system with:

- a fixed-supply product token,
- a separate primary-sale contract,
- explicit treasury-inventory discipline,
- on-chain revenue accounting and holder claims,
- an optional funded buyback path,
- and a separate read-only analytics layer for system inspection.

The current architecture aims to remain stable for Remix and coursework
demonstration while still reflecting professional system-design principles.

## 2. Contract Responsibilities

### `SteamRevenueToken`

Primary responsibilities:

- ERC-20 token logic,
- fixed-supply issuance,
- treasury designation and treasury-inventory release,
- revenue accounting and holder claims,
- disclosure anchoring through URI fields,
- optional buyback reserve accounting and redemption rules,
- emergency pause and token burning.

This contract still carries multiple responsibilities, but the boundaries are
now made explicit in code, tests, and documentation.

### `PrimaryIssuancePool`

Primary responsibilities:

- price-based primary sale,
- payment collection in a settlement token,
- routing proceeds to the issuer or treasury,
- keeping sale inventory separate from investor-held balances.

### `SteamRevenueAnalytics`

Primary responsibilities:

- expose inventory-state views,
- expose revenue-coverage and buyback-coverage views,
- expose current policy and operational status,
- expose pool state in one read-only layer.

This contract does not move funds and does not change state. It exists to make
the system easier to explain, inspect, and validate.

## 3. Cash-Flow Paths

### Primary Issuance Path

1. `SVT` is minted once to the treasury at deployment.
2. A labelled tranche is moved from treasury inventory into
   `PrimaryIssuancePool`.
3. The investor pays the settlement token into the sale contract.
4. The sale contract sends settlement-token proceeds to the proceeds recipient.
5. The investor receives `SVT`.

### Revenue Distribution Path

1. The issuer deposits holder-eligible revenue through `depositRevenue(...)`, or
   deposits gross revenue through `depositGrossRevenue(...)`.
2. Each formal distribution is linked to a period label plus disclosure
   metadata.
3. Holder claims are tracked pro rata through the revenue-accounting model.
4. The holder later calls `claimRevenue()`.

### Buyback / Redemption Path

1. The issuer optionally funds a buyback reserve in the settlement token.
2. The issuer may configure a buyback price and buyback window.
3. The buyback path can only be activated within the configured notice and
   timing rules.
4. A holder may call `redeemToBuyback(...)`.
5. Redeemed `SVT` is burned and the holder receives the quoted settlement-token
   amount.

## 4. Token Inventory States

The fixed-supply design becomes clearer when inventory is described by state.

### Treasury-Held Reserve Inventory

`SVT` that remains in treasury and has not yet been moved into the sale pool or
circulation.

Use:

- future financing through staged release,
- treasury-managed liquidity support,
- issuer-held buffer inventory.

### Sale-Pool Inventory

`SVT` currently held by `PrimaryIssuancePool`.

Use:

- direct primary issuance,
- visible non-circulating inventory,
- explicit separation between treasury storage and sale-ready inventory.

### Circulating Investor-Held Inventory

`SVT` held outside treasury and outside the primary-sale pool.

Use:

- investor exposure,
- transfers,
- claims,
- optional redemption.

### Burned / Redeemed Inventory

`SVT` that has been destroyed through `burn(...)`, `burnFrom(...)`, or
`redeemToBuyback(...)`.

Effect:

- `totalSupply` decreases,
- this inventory no longer exists for future financing,
- the fixed-supply narrative remains intact because no replacement mint path is
  introduced.

## 5. Treasury Discipline

The treasury address is not treated as a loose metadata field.

Current rule:

- treasury rotation is allowed,
- but the on-chain treasury reference can only be updated after the previous
  treasury inventory has been fully migrated or exhausted.

This ensures that:

- treasury identity and actual inventory holder do not diverge,
- `releaseTreasuryInventory(...)` remains operationally meaningful,
- inventory lifecycle is auditable and self-consistent.

## 6. Settlement-Token Segregation

The system now distinguishes between:

- holder-claim liquidity,
- and funded buyback-reserve liquidity.

Current implementation:

- both balances still sit in the token contract at the custody level,
- but holder claims are restricted to settlement-token liquidity that remains
  after the funded buyback reserve is ring-fenced,
- buyback coverage and claim coverage can be inspected separately through the
  analytics layer.

This is stronger than pure bookkeeping separation, but it is not yet full
physical vault separation.

## 7. Trust Boundaries

### SPV Issuer

Trusted to:

- define the product configuration,
- deposit revenue,
- maintain disclosure metadata,
- manage optional buyback settings,
- operate the treasury and proceeds path.

### Treasury Wallet

Trusted to:

- hold unsold inventory,
- release labelled sale tranches,
- receive treasury-directed flows where applicable.

### Holders

Can:

- hold and transfer `SVT`,
- claim revenue,
- optionally redeem through the buyback path when active.

Do not directly control:

- day-to-day operating decisions,
- off-chain cash generation,
- or treasury management.

### Off-Chain Reporting Layer

Still necessary for:

- evidencing the underlying commercial performance,
- linking period disclosures to distributions,
- explaining economic meaning beyond bare token balances.

## 8. Lifecycle View

The intended lifecycle is:

1. asset selection and economic abstraction,
2. fixed-supply issuance,
3. treasury inventory allocation,
4. primary sale,
5. off-chain reporting,
6. on-chain revenue deposit,
7. holder claim,
8. secondary transfer or OTC exit,
9. optional buyback / redemption,
10. optional supply retirement through burn.

## 9. Analytics Layer

`SteamRevenueAnalytics` exposes a dedicated read-only system view.

It reports:

- treasury inventory,
- sale-pool inventory,
- circulating supply,
- claimable revenue,
- claim-liquidity coverage,
- buyback-liquidity coverage,
- reserve shortfall,
- current policy configuration,
- current pool state,
- and selected operational indicators.

This layer is deliberately non-custodial and non-privileged. It exists to make
the product easier to inspect in Remix, explain in the report, and test as a
financial lifecycle prototype.

## 10. Professionalisation Roadmap

If the system were pushed further toward a production-style architecture, the
next structural upgrade would be:

- `SteamRevenueToken`: token, treasury discipline, metadata, pause, burn,
- `RevenueDistributor`: revenue deposits, snapshots, claims, reporting records,
- `BuybackVault`: reserve funding, notice rules, windows, redemption,
- `PrimaryIssuancePool`: sale, pricing, proceeds routing,
- `SteamRevenueAnalytics`: read-only aggregate inspection.

The current version stops short of this full split in order to preserve a stable
coursework deployment path, but the architecture now documents the intended
module boundaries clearly.
