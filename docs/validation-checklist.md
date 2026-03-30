# Validation Checklist

This file is intended to demonstrate that the project owner has reviewed the
smart contract output rather than copying code without verification.

## 1. Contract-Level Checks

Before submission, confirm that the token contract actually matches the intended
product rules:

- token name, symbol, decimals, and fixed supply are correct,
- the treasury address is the intended SPV treasury reference,
- if the treasury reference was updated, the previous treasury inventory was
  migrated or exhausted before the update,
- the product uses treasury inventory for staged financing rather than any
  owner-controlled mint path,
- the settlement token address is the intended ERC-20 for the demonstration,
- `holderRevenueShareBps` and `residualRevenueRecipient` match the chosen policy,
- the sale price in `PrimaryIssuancePool` matches the report narrative,
- `contractURI`, `assetDocumentURI`, and `policyURI` point to the intended disclosure files.

## 2. Functional Checks

The following behaviours should be manually understood and, where possible,
demonstrated:

- `transfer(...)`: holder-to-holder transfer works when the token is not paused,
- `approve(...)` and `transferFrom(...)`: delegated movement works through the
  sale contract,
- `purchase(...)`: the investor receives tokens and the issuer receives the
  settlement token,
- `releaseTreasuryInventory(...)`: treasury inventory can be moved in labelled
  tranches without changing total supply,
- `depositRevenue(...)`: holder-designated revenue becomes claimable,
- repeated use of the same formal accounting-period label is rejected,
- each formal distribution creates a matching snapshot record,
- `depositGrossRevenue(...)`: gross revenue is split according to the configured
  ratio,
- `fundBuybackReserve(...)`: the issuer can preload the optional redemption pool,
- `setMinimumBuybackNoticePeriod(...)`: a new buyback window must respect the
  advance-notice rule,
- `setBuybackWindow(...)`: redemption timing can be constrained if that feature
  is part of the product explanation,
- `setReferenceOracle(...)`: any oracle hook is reference-only unless explicitly
  justified in the report,
- `redeemToBuyback(...)`: a holder can use the optional redemption path if active,
- `claimRevenue()`: the holder can withdraw accumulated revenue, but only from
  payout-token liquidity that remains after any funded buyback reserve is
  ring-fenced,
- `burn(...)`: supply can be reduced if that feature is part of the narrative,
- `pause()` and `unpause()`: transfers stop during emergencies and resume
  afterwards.

If the optional analytics layer is deployed, also confirm that:

- treasury inventory, sale-pool inventory, and circulating supply match the
  current lifecycle stage,
- claim-liquidity coverage and buyback-liquidity coverage reflect the expected
  funding position,
- pool-state views match the observed primary-sale configuration.

## 3. Build and Test Checks

Local validation commands:

```bash
forge build
forge test -vv
```

At the time of writing, the repository test suite covers:

- sale purchase flow,
- revenue deposit and claim flow,
- distribution-period uniqueness checks,
- configurable gross-revenue split flow,
- funded buyback and holder redemption flow,
- snapshot creation during distribution,
- buyback-window gating,
- URI updates,
- paused transfer behaviour,
- protected-token recovery constraints,
- two-step ownership transfer,
- selected ERC-20 compatibility checks.

## 4. Remix Deployment Checks

During the Sepolia demonstration, confirm:

1. `SteamRevenueToken` deploys successfully in Remix.
2. `PrimaryIssuancePool` deploys successfully in Remix.
3. Treasury inventory is transferred into the sale contract.
4. The investor approves and purchases `SVT`.
5. The issuer deposits revenue through the intended path.
6. The holder calls `claimRevenue()`.
7. All major transaction hashes are recorded.

## 5. Explanation Checks for the Report

The written report should clearly explain:

- what the token holder receives,
- what the token holder does not receive,
- why the chosen asset has value,
- why token value and token price may diverge,
- why tokenisation improves access or administration,
- how transferability and potential liquidity are expected to work,
- whether the issuer offers any buyback or redemption support,
- whether any oracle or DEX reference is operational or only illustrative,
- whether burnability or supply reduction is included and why,
- what limitations or risks remain off-chain.

## 6. Investor-Facing Sanity Check

Before final submission, ask whether a potential investor could answer these
questions after reading the report:

- What am I buying?
- How do I receive value from holding the token?
- Can I transfer or sell it later?
- Who controls revenue deposits and emergency actions?
- What are the main risks?
- Is there any funded redemption or buyback path, or only market trading?

If the answer to any of these is unclear, the documentation still needs work.
