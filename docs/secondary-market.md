# Secondary-Market Design

## 1. Objective

The secondary-market layer is designed to let `SVT` circulate beyond the
primary sale while preserving the economics of a revenue-right token. The goal
is not to guarantee deep liquidity. The goal is to make secondary transfer,
venue support, and optional buyback support coherent with the revenue-claim
model.

## 2. Core Constraint

`SVT` is not a plain utility token. It is a revenue-right token whose holders
can accumulate unclaimed settlement-token distributions.

The current accounting model uses magnified revenue corrections. That means:

- future revenue follows the current holder,
- previously accrued revenue stays with the pre-transfer holder,
- a post-distribution transfer does not silently transfer old claimable revenue
  to the buyer.

For this reason, the system does **not** use an automatic claim hook inside
`_beforeTokenTransfer(...)`. Forcing every transfer to trigger a claim would
make ordinary ERC-20 transfers depend on distributor liquidity, external calls,
and claim execution success.

## 3. Deployable Secondary-Market Layer

The repo now includes two deployable secondary-market contracts:

- `SecondaryTradingVenue`
- `SecondaryMarketManager`

`SecondaryTradingVenue` is the execution venue. It is responsible for:

- escrowing seller inventory,
- letting a buyer purchase a listed amount at a stated unit price,
- routing settlement tokens directly to the seller or the seller's proceeds
  wallet,
- keeping active listing inventory explicit on-chain.

`SecondaryMarketManager` is the venue-governance layer. It is responsible for:

- recording supported on-chain venues,
- storing venue configuration for AMM-style liquidity,
- marking supported venue addresses as excluded from claimable supply,
- exposing a reference AMM configuration based on the settlement token and the
  current buyback floor.

This keeps the core product contracts clean while still making both
secondary-market execution and secondary-market governance deployable rather
than purely descriptive.

## 4. Direct Secondary Trading in the Repo

`SecondaryTradingVenue` provides a simple secondary market without requiring an
external AMM router.

The intended listing flow is:

1. an investor acquires `SVT` in the primary sale or from another holder,
2. the investor approves `SecondaryTradingVenue`,
3. the investor escrows a chosen amount into a listing,
4. another investor pays the settlement token to buy all or part of the listed
   amount,
5. the listed inventory leaves the venue and becomes ordinary investor-held
   circulating supply again.

This design is deliberately conservative:

- the venue only handles already-issued `SVT`,
- it does not mint new inventory,
- it does not mix claim liquidity with trading liquidity,
- it does not force the token contract to embed DEX router logic.

## 5. Why Venue Exclusion Matters

If a secondary-market venue holds `SVT` and is treated like an ordinary holder,
the venue inventory can start accruing claimable revenue. That is undesirable
because:

- venue-held listing inventory is not treasury inventory,
- venue-held listing inventory is not final investor inventory,
- venue contracts are not intended to behave like claim-taking economic owners.

The system therefore supports excluding approved venue addresses from eligible
claim supply. Once a venue is excluded:

- the venue's `SVT` balance is removed from `claimableSupply()`,
- the venue itself does not accrue `withdrawableRevenueOf(...)`,
- circulating investor-held inventory remains the only claim-participating
  inventory class.

For `SecondaryTradingVenue`, this means listed inventory remains economically
available for sale but does not trap holder distributions while it is escrowed.

## 6. Suggested AMM Configuration

For an AMM-style venue such as Uniswap v3, the suggested policy is:

- paired asset: the selected settlement token,
- illustrative fee tier: `0.30%`,
- reference lower band: `buybackPrice * 0.95`,
- reference upper band: `buybackPrice * 3.0`

These values are not forced by the protocol. They are provided as a structured
reference in `SecondaryMarketManager.recommendedAmmConfiguration()`.

If `BuybackVault.buybackPricePerToken()` is unset, the reference range returns
zero bounds, which means the issuer has not yet anchored an AMM reference floor
through the funded buyback path.

## 7. Buyback as Value-Support Logic

`BuybackVault` does not replace secondary trading. It adds an optional funded
exit path.

If the market price trades materially below the funded buyback reference price,
an arbitrageur or holder may:

1. acquire `SVT` on the secondary market,
2. approve `BuybackVault`,
3. redeem through the buyback module.

That mechanism can create an economic floor effect without claiming that the
issuer guarantees market price at all times.

## 8. Recommended Lifecycle

The intended lifecycle is:

1. primary issuance through `PrimaryIssuancePool`,
2. direct secondary listing and purchase through `SecondaryTradingVenue`, or
   external venue-supported trading under `SecondaryMarketManager`,
3. revenue deposit into `RevenueDistributor`,
4. holder claim from `RevenueDistributor`,
5. optional funded redemption through `BuybackVault`.

This creates a full asset-to-market-to-exit chain rather than a token with only
primary issuance.
