# Settlement Token Policy

The system depends on an external ERC-20 for:

- primary-sale payments,
- holder revenue claims,
- optional buyback payouts,
- secondary-market settlement.

That dependency is a product policy issue as much as a coding issue.

## 1. Supported Class

The intended settlement token should have all of the following properties:

- standard ERC-20 transfer semantics,
- fixed decimals and no rebasing,
- no fee-on-transfer behaviour,
- no blacklist or pause behaviour that can selectively trap users,
- deep enough operational support that it can be monitored during incidents.

For coursework, a mock stablecoin or a well-known testnet stablecoin is a
reasonable stand-in. For production, the token should be approved formally
before launch.

## 2. Unsupported Class

The following token classes should be treated as unsupported:

- fee-on-transfer tokens,
- rebasing tokens,
- tokens with transfer hooks that materially change settlement semantics,
- tokens with blacklist powers that can freeze user balances unpredictably,
- tokens that can be paused or upgraded without a clear issuer policy.

The contracts already reject balance-delta mismatches in sale, venue,
distribution, and buyback flows, but those checks do not turn unsafe settlement
assets into safe ones.

## 3. Incident Response

If the settlement token is paused, blacklisted, upgraded unexpectedly, or
otherwise becomes unsafe:

- stop new primary issuance,
- stop secondary-venue settlement,
- pause revenue claims,
- pause buyback payouts,
- leave pure token transfers active only if governance decides they remain safe.

The repository codifies this through
`SystemEmergencyController.activateSettlementTokenIncidentPosture()`.

## 4. Market-Stack Consequences

For the signed-order market stack, settlement-token policy changes apply at
execution time rather than signature time.

Practical consequence:

- if a settlement asset is removed from the live allowlist, older signed orders
  using that asset stop executing,
- if a settlement asset remains supported but its operational risk profile
  changes, governance should prefer halting the market or disabling the relevant
  order class over silently allowing stale orders to continue,
- no automatic grandfathering is assumed for pre-existing off-chain orders,
- makers and operators should treat cancellation, nonce invalidation, and fresh
  re-signing under the new policy as the normal recovery path.

Rounding and fee handling also depend on the settlement asset's smallest unit:

- trade notional is rounded up to the smallest settlement-unit increment,
- maker and taker fees are derived from that rounded notional using integer
  basis-point math,
- settlement assets with unusual decimals are not automatically unsafe, but they
  do change the smallest possible rounding increment and should therefore be
  reviewed operationally before launch.

## 5. Governance Requirement

The selected settlement token and any later change to that policy should be
approved through the product's governed operating process, not through ad hoc
admin preference.
