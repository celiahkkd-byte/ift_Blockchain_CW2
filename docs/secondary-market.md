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

The repo now includes two execution paths plus one governance layer:

- `SecondaryTradingVenue`
- `SignedOrderBook`
- `MatchingEngine`
- `SettlementRouter`
- `MarketRiskControls`
- `TransferVenueRegistry`

`SecondaryTradingVenue` is the execution venue. It is responsible for:

- escrowing seller inventory,
- letting a buyer purchase a listed amount at a stated unit price,
- routing settlement tokens directly to the seller or the seller's proceeds
  wallet,
- keeping active listing inventory explicit on-chain.

`TransferVenueRegistry` is the venue-governance layer. It is responsible for:

- recording supported on-chain venues,
- whitelisting settlement assets for those venues,
- storing venue configuration for AMM-style liquidity,
- marking supported venue addresses as excluded from claimable supply,
- deprecating or disabling venue routes without deleting registry history,
- exposing a reference AMM configuration based on the settlement token and the
  current buyback floor.

This keeps the core product contracts clean while still making both
secondary-market execution and secondary-market governance deployable rather
than purely descriptive.

## 4. Conservative Venue Path

`SecondaryTradingVenue` provides a simple secondary market without requiring an
external AMM router.

Its positioning should be stated carefully. The venue is best understood as a
`custodial fixed-price secondary venue` for controlled transfers. It is not a
complete exchange stack with signed orders, off-chain matching, maker-taker
fees, or advanced partial-settlement logic.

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
- it does not force the token contract to embed DEX router logic,
- expired listings can be closed and returned to the seller so venue inventory
  does not remain stranded indefinitely.

## 5. Signed-Order Market Path

The repository now also includes a more mature secondary-market stack:

- `SignedOrderBook`: EIP-712 order hashing, signature validation, nonce
  invalidation, order cancellation, and cumulative fill tracking,
- `MatchingEngine`: maker/taker execution, fee checks, taker-side price
  constraints, and partial-fill validation,
- `SettlementRouter`: non-custodial transfer routing so inventory and
  settlement assets move directly between counterparties instead of sitting in
  venue custody,
- `MarketRiskControls`: settlement-asset whitelist, invalid order-class
  blocking, global fee caps, and trading halts.

The intended signed-order flow is:

1. the maker signs an EIP-712 sell or buy order off-chain,
2. the maker approves `SettlementRouter` for the relevant token leg,
3. the taker approves `SettlementRouter` for the counter-asset leg,
4. the taker calls `MatchingEngine.executeOrder(...)`,
5. `SignedOrderBook` validates the signature and updates fill state,
6. `MatchingEngine` enforces fee and price bounds,
7. `SettlementRouter` settles directly between the two counterparties.

This path is materially closer to a production trading facility than the
custodial listing venue, but it still does not claim deep liquidity or a
full off-chain matching network. It is best described as a non-custodial
signed-order execution layer rather than a complete exchange ecosystem.

### Order Lifecycle

For the signed-order path, the lifecycle is intentionally explicit:

1. the maker signs an order with `nonce`, `expiry`, `maxFeeBps`, and
   `orderClass`,
2. the order may rest off-chain without any on-chain custody,
3. the maker can cancel the exact order hash or invalidate a whole nonce range
   with `invalidateUpTo(...)`,
4. the taker submits the order for execution,
5. `SignedOrderBook` verifies the signature, nonce status, expiry, and
   cumulative fill state,
6. `MatchingEngine` enforces market policy and fee constraints,
7. `SettlementRouter` attempts exact token-for-token settlement,
8. if settlement succeeds, fill state remains committed; if settlement fails,
   the whole transaction reverts and fill state rolls back with it.

### Matching Trust Model

The current repository uses a taker-submitted matching model:

- the maker signs pricing and order constraints off-chain,
- the taker chooses when to submit against those constraints,
- `MatchingEngine` does not discover prices or run an off-chain auction,
- `MatchingEngine` only validates whether the submitted execution satisfies the
  signed order and the current risk controls.

This means the trust model is not "central matcher sets price". It is "maker
signs a price and taker accepts or rejects it on-chain".

### Fee Model

The fee model is protocol-level and explicit:

- `makerFeeBps` and `takerFeeBps` are stored in `MatchingEngine`,
- both are capped by `MarketRiskControls.maxProtocolFeeBps()`,
- each maker order can impose a stricter cap with `maxFeeBps`,
- fees are charged in the settlement asset and routed through
  `SettlementRouter` to the configured fee recipient.

### Partial-Fill and Rounding Rules

The signed-order path uses deterministic integer rules rather than implicit
decimal assumptions:

- the gross settlement amount is computed from token amount and unit price, then
  rounded **up** to the smallest settlement-unit increment so the trade never
  under-collects against the quoted price,
- maker and taker fees are then computed from that rounded gross settlement
  amount using integer basis-point math,
- fee amounts therefore round **down** when basis-point division leaves a
  remainder,
- seller proceeds equal `grossSettlementAmount - sellerFeeAmount`,
- buyer outflow equals `grossSettlementAmount + buyerFeeAmount`.

This precedence is intentional. Price coverage is protected first, then fees are
derived from the rounded settlement amount. Production reporting should not
assume that fee rounding is symmetric with price rounding.

### Settlement Failure Behaviour

Settlement is all-or-nothing. `SettlementRouter` requires exact balance deltas
for both product and settlement assets. As a result:

- unsupported or fee-on-transfer behaviour causes the transaction to revert,
- insufficient allowance or insufficient balance causes the transaction to
  revert,
- no partial state is left behind because `SignedOrderBook` fill updates and
  `SettlementRouter` transfers happen in one transaction.

### Policy Changes and Stale Orders

Signed orders are evaluated against **current** market policy at execution time,
not against the policy that existed when the order was signed. In practice:

- `invalidOrderClass` is checked when the taker calls `executeOrder(...)`,
- settlement-asset allowlist checks are also applied at execution time,
- the global fee ceiling and the live maker/taker fee model are applied at
  execution time,
- a maker order remains protected by its own `maxFeeBps`, so a later fee-model
  increase can make an older signed order non-executable rather than silently
  charging above the maker cap.

There is therefore no grandfathering rule for stale signed orders. The launch
boundary is fail-closed: if governance tightens policy after an order is
signed, the order may stop executing.

### Halts and Invalid Order Classes

The authority boundary is:

- `owner`, `riskAdmin`, or a role-managed market admin can set settlement-asset
  policy, invalid order classes, and fee caps,
- `emergencyGuardian` or a role-managed market guardian can halt trading,
- only `owner`, `riskAdmin`, or a role-managed market admin can resume trading.

`invalidOrderClass` is checked at execution time, not signature time. That
means an order that was valid when signed can still become non-executable later
if its class is invalidated before fill.

The same boundary applies to market halts and settlement-policy changes:

- a halted market does not consume or partially consume queued signed orders,
- disabling an order class does not rewrite or auto-cancel old signatures, it
  only makes them fail at execution time,
- removing a settlement asset from the live policy likewise blocks execution of
  any resting orders that depend on that asset,
- makers can still revoke stale intent by cancelling order hashes or bumping
  `minimumValidNonce`,
- because the signed-order path is non-custodial, "queued liquidity" is mainly
  off-chain intent plus token allowances, not escrowed inventory.

This means halted or policy-disabled liquidity is not trapped in venue custody,
but it is also not guaranteed to remain executable after risk-policy changes.

### Race and Stale-Price Boundary

The signed-order path does not claim to eliminate all market-structure risks.
Its boundary is narrower:

- `takerLimitPrice` protects the taker from worse-than-submitted pricing,
- `expiry` and nonce invalidation limit maker-side stale order risk,
- the system does not attempt to prevent all mempool observation or
  front-running patterns,
- production use would still require operational policy around venue access,
  market-making, and order-relay discipline.

## 6. Why Venue Exclusion Matters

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
For the signed-order stack, inventory is not held in venue custody during order
resting periods, so the exclusion issue is materially smaller.

## 7. Suggested AMM Configuration

For an AMM-style venue such as Uniswap v3, the suggested policy is:

- paired asset: the selected settlement token,
- illustrative fee tier: `0.30%`,
- reference lower band: `buybackPrice * 0.95`,
- reference upper band: `buybackPrice * 3.0`

These values are not forced by the protocol. They are provided as a structured
reference in `TransferVenueRegistry.recommendedAmmConfiguration()`.

If `BuybackVault.buybackPricePerToken()` is unset, the reference range returns
zero bounds, which means the issuer has not yet anchored an AMM reference floor
through the funded buyback path.

## 8. Buyback as Value-Support Logic

`BuybackVault` does not replace secondary trading. It adds an optional funded
exit path.

If the market price trades materially below the funded buyback reference price,
an arbitrageur or holder may:

1. acquire `SVT` on the secondary market,
2. approve `BuybackVault`,
3. redeem through the buyback module.

That mechanism can create an economic floor effect without claiming that the
issuer guarantees market price at all times.

## 9. Recommended Lifecycle

The intended lifecycle is:

1. primary issuance through `PrimaryIssuancePool`,
2. direct secondary listing and purchase through `SecondaryTradingVenue`, or
   signed-order trading through `SignedOrderBook` + `MatchingEngine`, or
   external venue-supported trading under `TransferVenueRegistry`,
3. revenue deposit into `RevenueDistributor`,
4. holder claim from `RevenueDistributor`,
5. optional funded redemption through `BuybackVault`.

This creates a full asset-to-market-to-exit chain rather than a token with only
primary issuance.
