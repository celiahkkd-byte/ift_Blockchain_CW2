# 007 blockchain

Independent repository prepared for IFTE0007 coursework on asset tokenisation.

This project implements a professional ERC-20 prototype for tokenised
industrial steam-network cash-flow rights. The system is deliberately split into
representation, sale, revenue-distribution, and buyback layers so the product
reads as a structured financial design rather than a single monolithic token
contract.

It should be positioned as a `production-aware prototype`, not as finished
institutional-grade market infrastructure. The repo hardens governance,
recovery, emergency, and accounting paths, but a real launch would still
require a multisig owner, a formal migration playbook, and an approved
settlement-token policy.
The governed rollout is therefore a fail-closed, workflow-enforced launch path,
not a claim that the protocol is already impossible to misconfigure on-chain.

The current codebase now includes the on-chain governance and migration layers
expected in a serious deployment path:

- a central `CoreTimelock` for high-risk governance execution,
- a central `RoleManager` for operational and compliance roles,
- a `MigrationCoordinator` for deprecation, successor, and cut-off signalling,
- optional allowlist enforcement in both the token and the primary-sale layer.

Execution-oriented governed rollout steps now live in
[`docs/governed-operator-guide.md`](/Users/celiawong/Desktop/BH_007blockchain_CW2/docs/governed-operator-guide.md).

## Project Overview

- Asset abstraction: ring-fenced net cash flows from an industrial steam
  network.
- Product token: fixed-supply ERC-20 `Steam Revenue Token` (`SVT`).
- Issuer assumption: an `SPV issuer` structures the product and manages the
  treasury, sale, reporting, and optional buyback path.
- Settlement asset: an existing ERC-20 such as Sepolia USDC is used for
  demonstration payments, revenue claims, and optional redemptions.

## Product At a Glance

- `SteamRevenueToken`: token representation layer.
- `PrimaryIssuancePool`: primary-market sale layer.
- `RevenueDistributor`: revenue deposit, disclosure, and claim layer.
- `BuybackVault`: optional funded redemption layer.
- `TransferVenueRegistry`: transfer-venue governance, settlement-asset policy,
  claim-exclusion, and AMM-reference layer.
- `SecondaryTradingVenue`: deployable secondary-market execution venue for
  escrowed peer-to-peer listings settled in the chosen ERC-20 asset.
- `SignedOrderBook`: EIP-712 order hashing, signature validation, nonce
  invalidation, cancellation, and fill tracking.
- `MatchingEngine`: maker/taker execution, partial fills, fee checks, and
  price-constraint validation for signed orders.
- `SettlementRouter`: non-custodial token and settlement transfer routing for
  matched trades.
- `MarketRiskControls`: settlement-asset whitelist, order-class blocking, fee
  caps, and trading halts for the signed-order path.
- `CoreTimelock`: central timelock for governed execution of high-risk actions.
- `RoleManager`: central registry for admin, guardian, operator, and investor
  eligibility roles.
- `MigrationCoordinator`: chain-level registry for active modules, deprecated
  modules, successors, migration cut-offs, and coordinated freeze signals,
  including matching-engine shutdown during market migration.
- `SystemEmergencyController`: optional coordinated emergency layer for
  market, cash-flow, settlement-token, and full-stop incident postures across
  both `SecondaryTradingVenue` and the signed-order market stack.
- `SteamRevenueAnalytics`: optional read-only inspection layer.

## Why This Is an FT

`SVT` is a fungible token because each unit represents the same economic claim
on the same pooled revenue stream. The product is therefore a divisible
revenue-right instrument rather than an NFT-style register of distinct assets.

## Why Tokenise This Asset

- Industrial steam-network cash-flow rights are difficult to divide into small,
  standardised units through traditional private contracting.
- Transfer and administration of this type of exposure are usually less
  efficient than wallet-based token transfer.
- Periodic revenue reporting and allocation can be opaque when handled only
  off-chain.
- Tokenisation converts the exposure into a more divisible, transferable, and
  auditable format without pretending that the physical asset itself has moved
  on-chain.

## What SVT Holders Receive / Do Not Receive

### What SVT Holders Receive

- Pro-rata claims on eligible net cash flows deposited into
  `RevenueDistributor`.
- ERC-20 transferability and wallet-based custody.
- Potential secondary-market exit if counterparties or venues exist.
- Optional access to a funded buyback / redemption path if the issuer activates
  `BuybackVault`.

### What SVT Holders Do Not Receive

- Direct legal ownership of boilers, pipes, land, or other physical assets.
- Governance control over day-to-day steam-network operations.
- Guaranteed liquidity or guaranteed future price appreciation.
- Automatic entitlement to unsold treasury inventory or sale-pool inventory.

## Role Assumption

The default role assumption is that the product is issued by an `SPV issuer`.
Within the on-chain system:

- `CoreTimelock` should own the core product modules in a governed deployment.
- `RoleManager` should hold the active admin, guardian, operator, bypass, and
  eligible-investor assignments.
- `treasury` holds unreleased inventory and releases labelled sale tranches.
- `revenueOperator` may deposit revenue and upload disclosure-linked
  distributions.
- investors hold circulating `SVT`, claim distributions, transfer tokens, and
  may optionally redeem through the buyback vault.

For production, the timelock owner should be a multisig or equivalent governed
wallet rather than a single EOA.

## Core Mechanics

- Fixed supply at deployment, with no post-launch mint path.
- Explicit treasury inventory release for staged financing without changing
  `totalSupply`.
- Optional allowlist enforcement for both `SVT` transfers and primary-market
  purchases through the central `RoleManager`.
- Delegated admin roles for metadata, treasury, sale, distribution, reserve,
  emergency, and compliance actions.
- Revenue distributions handled by a separate `RevenueDistributor`, not by the
  token contract itself.
- Buyback reserves held in a separate `BuybackVault`, not mixed with claim
  liquidity.
- High-risk owner actions can be routed through `CoreTimelock` instead of being
  executed directly by an EOA.
- Revenue and buyback modules both support emergency pause controls.
- A dedicated `SystemEmergencyController` can coordinate venue closure, sale
  closure, signed-order market shutdown, distributor pause, buyback pause, and
  full-stop posture from a single emergency authority.
- Sensitive distribution and buyback policy changes are queued behind a
  governance delay before execution.
- Treasury-address changes and reserve withdrawals are also delayed through
  queued governance rather than immediate admin actions.
- Period uniqueness, report URI / hash anchoring, and distribution snapshots in
  the revenue layer.
- Historical revenue claims remain with the pre-transfer holder; they do not
  silently travel with tokens sold after a distribution has already been
  recorded.
- Optional secondary-market venue addresses can be excluded from claimable
  supply so AMM or LP inventory does not trap revenue claims.
- Formal period labels are treated as canonical identifiers, so padded or
  whitespace-variant labels are rejected rather than treated as different
  accounting periods.
- Report proofs can record an explicit hash algorithm when a hash is supplied.
- Two-step distributor binding: owner proposes, distributor accepts, and the
  binding stays editable only during the pre-live stage.
- Buyback price, notice period, and redemption window handled in the buyback
  layer.
- The distributor binding can be locked manually after verification and is also
  auto-locked by the first formal revenue deposit.
- `MigrationCoordinator` can mark live modules as deprecated, publish successor
  modules and migration cut-off times, and push migration freeze signals into
  distributor, sale, buyback, custodial-venue, and matching-engine layers. It
  also exposes explicit module lifecycle states plus migration-plan and
  reconciliation artifacts for front ends and operators, together with a
  read-only operation policy view that flags deprecated modules still accepting
  fresh ingress.
- Unsupported third-party token recovery uses a queued, delayed governance flow
  rather than immediate owner extraction.
- Recovery-sensitive modules default to a `3 day` recovery delay and do not
  allow configuration below `1 day`.
- The settlement token is assumed to be a standard ERC-20 with stable transfer
  semantics. Fee-on-transfer, rebasing, blacklist-controlled, or unexpectedly
  paused settlement tokens should be treated as unsupported for production use.
- Pause, burn, metadata, and treasury migration discipline kept in the token
  layer.

## Inventory States

The fixed-supply narrative is explained through four inventory states:

- Treasury inventory: unreleased fixed-supply inventory still held by the
  treasury.
- Sale-pool inventory: tokens already moved into `PrimaryIssuancePool` but not
  yet sold.
- Circulating supply: investor-held inventory that participates in revenue
  claims and optional redemptions.
- Burned supply: supply permanently removed through `burn(...)` or
  `redeemToBuyback(...)`.

## Value, Price, and Liquidity

The core source of token value is the expected stream of eligible net cash flows
generated by the underlying steam-network business. The primary sale price is
only the issuer's entry price. Secondary-market price may later diverge because
of operating performance, sentiment, and market conditions.

Tokenisation improves transferability and potential market access, but it does
not by itself guarantee deep secondary-market liquidity.

Secondary-market access is intentionally split into two parts:

- `SecondaryTradingVenue` provides a deployable escrow-and-purchase execution
  venue for secondary trades inside the project repository.
- `TransferVenueRegistry` records supported venues, whitelists settlement
  assets, publishes AMM reference parameters, and marks venue inventory as
  excluded from claimable supply.
- `SignedOrderBook + MatchingEngine + SettlementRouter + MarketRiskControls`
  provide a more mature signed-order path with non-custodial settlement,
  partial fills, maker/taker fees, and explicit trading halts.

This means the project now supports both a primary market and a deployable
secondary market without forcing hard-coded Uniswap router logic into the core
token, distribution, or buyback contracts.

The magnified-correction revenue model means accrued historical claims remain
with the seller after a post-distribution transfer. If an issuer later supports
an AMM venue, the pool address can be registered as an excluded
secondary-market venue so pool inventory stays outside eligible claim supply.

The current repo therefore supports three secondary-market paths:

- a deployable on-chain listing venue through `SecondaryTradingVenue`, and
- a signed-order maker/taker path through `SignedOrderBook`, `MatchingEngine`,
  `SettlementRouter`, and `MarketRiskControls`, and
- optional external venue support, including AMM policies for Uniswap v3 or
  other supported venues through `TransferVenueRegistry`.

If a supported AMM or LP venue is used, the pool address can be registered as
claim-excluded so venue-held inventory does not absorb holder distributions.

The two in-repo execution paths now have different roles. `SecondaryTradingVenue`
remains the conservative custodial listing venue with partial fills and
expired-listing cleanup. The signed-order stack is the more mature market path:
it supports EIP-712 orders, nonce cancellation, maker/taker fees, settlement
asset controls, and non-custodial settlement routing. Even so, neither path
guarantees deep liquidity or replaces external market making.

The optional buyback path is an auxiliary value-support extension rather than
the core source of token value. The main economic logic remains revenue
participation plus transferability.

## Main Risks

- Off-chain enforceability risk.
- Customer concentration and operating-performance risk.
- Input-cost volatility and distributable-cash-flow risk.
- Liquidity risk and price/value divergence risk.
- Smart-contract, wallet, and operational-governance risk.
- Infrastructure risk affecting Ethereum, RPC providers, or settlement tokens.
- Settlement-token compatibility risk if a non-standard, fee-on-transfer, or
  heavily admin-controlled ERC-20 is selected.
- Reserve-ledger and physical-liquidity mismatches remain an operational risk,
  which is why the buyback vault checks both the booked reserve and the actual
  settlement-token balance.
- Governance centralisation remains a residual risk unless `owner` is assigned
  to a multisig and high-risk actions follow a formal process.
- Live-module failures still require an operational migration procedure rather
  than proxy-style in-place upgrades.

## Demonstration Path

The recommended submission path is `Remix + MetaMask + Sepolia`.

1. Deploy `SteamRevenueToken`.
2. Deploy `PrimaryIssuancePool`.
3. Deploy `RevenueDistributor`.
4. Deploy `BuybackVault`.
5. Deploy `SecondaryTradingVenue`.
6. Deploy `SystemEmergencyController`.
7. Optionally deploy `TransferVenueRegistry`.
8. Optionally deploy `SignedOrderBook`, `MarketRiskControls`,
   `SettlementRouter`, and `MatchingEngine`.
9. Optionally deploy `SteamRevenueAnalytics`.
10. Bind the token to the distributor through
   `proposeRevenueDistributor(...) -> acceptTokenBinding()`.
11. Assign `SystemEmergencyController` as the token pause guardian and the
    emergency guardian on the sale, distributor, buyback, and secondary-venue
    layers.
12. Connect `TransferVenueRegistry` as the distributor's `venueRegistryAdmin`
    and register the deployed `SecondaryTradingVenue` as an excluded orderbook
    venue.
13. If the signed-order stack is deployed, connect `SettlementRouter` and
    `SignedOrderBook` to `MatchingEngine`, approve the router, and test one
    maker/taker fill.
14. Optionally call `lockRevenueDistributor()` once the binding has been checked.
15. Release a treasury tranche into `PrimaryIssuancePool`.
16. Execute an investor purchase.
17. List part of the purchased position in `SecondaryTradingVenue` or fill a
    signed order through `MatchingEngine`.
18. Deposit revenue with disclosure metadata through `RevenueDistributor`.
19. Claim revenue from holder wallets.
20. Optionally fund `BuybackVault`, open a buyback window, and redeem part of a
    holder position.

For classroom or Sepolia demonstrations, the repo uses the minimum supported
governance delay rather than disabling timelocks entirely. `governanceDelay`
cannot be reduced below `1 hours`, so queued governance remains structurally
present even in a faster demo configuration.

If treasury rotation or reserve withdrawal is demonstrated, queue the action
first, wait the configured governance delay if non-zero, and then execute it.

## Submission Evidence

- Testnet: `Sepolia`
- Product token contract address: `[to be inserted after deployment]`
- Primary sale contract address: `[to be inserted after deployment]`
- Revenue distributor contract address: `[to be inserted after deployment]`
- Buyback vault contract address: `[to be inserted after deployment]`
- Secondary trading venue contract address: `[to be inserted after deployment]`
- Transfer venue registry contract address: `[optional, to be inserted after deployment]`
- Core timelock contract address: `[optional, to be inserted after deployment]`
- Role manager contract address: `[optional, to be inserted after deployment]`
- Migration coordinator contract address: `[optional, to be inserted after deployment]`
- Analytics contract address: `[optional, to be inserted after deployment]`
- Settlement token used in demo: `Sepolia USDC` or another existing Sepolia
  ERC-20 used consistently in the submission
- Demo flow: `deploy -> fund sale pool -> purchase -> secondary listing -> secondary purchase -> deposit revenue -> claim -> optional buyback`

## Where the Detail Lives

- `docs/architecture.md`: contract responsibilities, fund flows, inventory
  states, trust boundaries, and lifecycle logic.
- `docs/product-spec.md`: full product design, tokenomics, risks, and lifecycle.
- `docs/secondary-market.md`: execution venue design, transfer-venue policy,
  claim-exclusion logic, buyback-floor interpretation, and secondary-market
  lifecycle.
- `docs/governance-posture.md`: production governance baseline and recovery
  posture.
- `docs/migration-playbook.md`: freeze, snapshot, replacement, and reconciliation
  sequence for live-module incidents.
- `docs/settlement-token-policy.md`: supported and unsupported settlement-asset
  classes.
- `docs/emergency-matrix.md`: coordinated emergency postures and how they map
  to each module.
- `docs/remix-deployment.md`: detailed Remix deployment and demo steps.
- `docs/foundry-deployment.md`: supplementary Foundry workflow.
- `docs/validation-checklist.md`: self-review checklist for build, test, and
  deployment validation.
- `metadata/`: contract, asset, policy, transfer-venue policy, and report JSON
  templates for IPFS.

`SteamRevenueAnalytics` remains optional. It is a read-only inspection helper,
not a system-critical layer, and larger read bundles are best consumed through
off-chain aggregation or tools such as Multicall3.

## Test Structure

The Foundry suite is organised by module rather than as a loose set of function
checks:

- `test/SteamRevenueToken.t.sol`: fixed supply, treasury release, pause / burn,
  and treasury migration.
- `test/PrimaryIssuancePool.t.sol`: quote, purchase, exact-token purchase, sale
  closure, and unsold-inventory withdrawal.
- `test/RevenueDistributor.t.sol`: revenue deposit, period uniqueness, gross
  split, holder claims, residual routing, claims-liquidity limits, and
  timelocked policy updates.
- `test/BuybackVault.t.sol`: reserve funding, notice period, buyback window,
  redemption, reserve-insufficiency behaviour, and timelocked buyback updates.
- `test/TransferVenueRegistry.t.sol`: venue registration, claim-exclusion
  routing, settlement-asset policy, and AMM reference-band logic.
- `test/SecondaryTradingVenue.t.sol`: escrow listings, secondary purchases,
  market-closure behaviour, inventory return, and venue recovery constraints.
- `test/MatchingEngine.t.sol`: signed-order hashing, maker/taker execution,
  fee accounting, nonce invalidation, trading halts, and blocked-order classes.
- `test/SystemEmergencyController.t.sol`: coordinated emergency posture
  activation across token, sale, distributor, buyback, and secondary venue.
- `test/ProductionArchitecture.t.sol`: timelock-owned deployment, central role
  assignments, allowlist enforcement, migration coordination, and central
  emergency-operator control.
- `test/SystemLifecycle.t.sol`: end-to-end lifecycle flow across sale,
  secondary trading, distribution, redemption, and inventory state.
- `test/SteamRevenueAnalytics.t.sol`: read-only analytics coverage for
  inventory, policy, revenue, and buyback state.

## Current Validation

- `forge build --offline` passes.
- `forge test -q --offline` passes.
- `zsh script/validate-clean.sh` provides a stable local validation path using
  Foundry's offline mode.
- The test suite is split into token, sale, distributor, buyback, analytics,
  and cross-module lifecycle layers.
