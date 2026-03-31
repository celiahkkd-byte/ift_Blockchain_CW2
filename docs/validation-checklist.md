# Validation Checklist

This file is intended to show that the product owner has reviewed the system
rather than copying code without verification.

## 1. Contract-Level Checks

Before submission, confirm:

- token name, symbol, decimals, fixed supply, and treasury settings are correct,
- treasury inventory and sale-pool inventory are distinct,
- any treasury rotation happened only after inventory migration,
- the product uses staged treasury release rather than post-launch minting,
- the settlement token address is the intended ERC-20 for the demonstration,
- the chosen settlement token is not a fee-on-transfer token for product flows,
- delegated admin and guardian roles match the intended operating model,
- unsupported-token recovery uses a queued and delayed governance process rather
  than immediate owner extraction,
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
- `BuybackVault` configuration matches any optional value-support narrative,
- `contractURI`, `assetDocumentURI`, and `policyURI` point to the intended disclosure files.
- if the optional secondary-market layer is deployed, `marketAccessURI` points to
  the intended venue-policy metadata,
- if `SecondaryTradingVenue` is deployed, its product token and settlement token
  match the intended market pair,
- if `SystemEmergencyController` is deployed, it is intentionally assigned as
  the token pause guardian and the emergency guardian on the sale,
  distributor, buyback, and secondary-venue layers,
- if `SecondaryMarketManager` is used, `secondaryMarketAdmin` is assigned
  intentionally and only after the distributor is the intended live instance.

## 2. Functional Checks

The following behaviours should be manually understood and, where possible,
demonstrated:

- `transfer(...)`, `approve(...)`, and `transferFrom(...)` work as ERC-20 flows,
- `releaseTreasuryInventory(...)` moves fixed-supply inventory without changing
  `totalSupply`,
- `purchase(...)` and `purchaseExactTokens(...)` sell token inventory through the
  primary-market layer,
- `depositRevenue(...)` and `depositGrossRevenue(...)` live in
  `RevenueDistributor`, not in the token itself,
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
- queued policy updates cannot execute before the configured governance delay,
- `pause()` / `unpause()` controls exist at the token layer and emergency pause
  paths exist in the distributor and buyback layers,
- if `SystemEmergencyController` is deployed, its settlement-token, market, and
  full-stop postures produce the intended coordinated freezes,
- `fundBuybackReserve(...)` preloads reserve liquidity in `BuybackVault`,
- `setMinimumBuybackNoticePeriod(...)` and `setBuybackWindow(...)` constrain the
  buyback path,
- `redeemToBuyback(...)` burns tokens and pays from the vault reserve,
- `SecondaryTradingVenue.createListing(...)` escrows already-issued inventory
  rather than minting new inventory,
- `SecondaryTradingVenue.purchase(...)` routes settlement-token proceeds to the
  seller and returns listed inventory to circulating supply,
- if `SecondaryMarketManager` is deployed, `configureVenue(...)` can register a
  supported venue, set an AMM-style fee tier, and toggle claim exclusion
  without changing token, distributor, or vault custody,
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
- if the optional secondary-market layer is deployed, excluded secondary-market
  inventory and `secondaryMarketAdmin` views match the intended venue setup.

## 3. Build and Test Checks

Local validation commands:

```bash
forge build
forge test -vv
zsh script/validate-clean.sh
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
- secondary-market venue registration, claim exclusion, and reference AMM-band
  logic,
- secondary-market listing, purchase, cancellation, and venue recovery guards,
- coordinated emergency postures across token, sale, distributor, buyback, and
  secondary venue,
- full cross-module lifecycle behaviour.

## 4. Remix Deployment Checks

During the Sepolia demonstration, confirm:

1. `SteamRevenueToken` deploys successfully in Remix.
2. `PrimaryIssuancePool` deploys successfully in Remix.
3. `RevenueDistributor` deploys successfully in Remix.
4. `BuybackVault` deploys successfully in Remix.
5. `SecondaryTradingVenue` deploys successfully in Remix.
6. `SystemEmergencyController` deploys successfully in Remix if the full system
   stack is being demonstrated.
7. Optional: `SecondaryMarketManager` deploys successfully in Remix.
8. `proposeRevenueDistributor(...)` is called on the token.
9. `acceptTokenBinding()` is called on the distributor.
10. If `SystemEmergencyController` is used, it is assigned as the token pause
    guardian and the emergency guardian on the sale, distributor, buyback, and
    secondary venue.
11. `lockRevenueDistributor()` is called or the operator understands that the
   first revenue deposit auto-locks the binding.
12. Optional: if `SecondaryMarketManager` is used, it is set as
   `secondaryMarketAdmin` and any AMM/venue address intended to hold inventory
   is registered through `configureVenue(...)`.
13. Treasury inventory is moved into the sale contract.
14. The investor approves and purchases `SVT`.
15. A holder approves `SecondaryTradingVenue` and creates a secondary listing.
16. A second investor approves the venue and executes a secondary purchase.
17. The issuer or operator deposits revenue through the distributor.
18. The holder calls `claimRevenue()`.
19. Optional buyback steps are only demonstrated if fully funded and configured.
20. Optional: one emergency posture is exercised and its effects are confirmed.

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
