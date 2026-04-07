---
title: Lifecycle
description: The coherent chain from issuance preparation through reporting, distress, liquidation, closure, and redemption.
---

# Lifecycle

The SVT protocol manages the on-chain lifecycle of the **tokenised revenue-right product**. This lifecycle covers issuance preparation, treasury inventory release, primary sale, holder transfer paths, formal revenue period obligations, revenue deposits and claims, distress handling, liquidation accounting, closure, and redemption. The underlying steam-network business continues off-chain; the protocol governs the token product layer — its rules, its obligations, and its defined terminal states.

## Lifecycle Overview

![Lifecycle overview diagram](../_diagrams/lifecycle-overview.drawio.svg)

*Diagram: the active product path, distress escalation path, and redemption branch are separated so the lifecycle reads as an ordered operational system rather than a single tangled loop.*

## Protocol State Machine

The protocol defines four formal states. Transitions are controlled by `SystemEmergencyController` based on threshold monitoring and cure outcomes.

![Lifecycle state machine](../_diagrams/lifecycle-state-machine.drawio.svg)

*Diagram: normal operation, distress, liquidation, and closure each have a different operational meaning, with cure returning the protocol to normal and uncured distress escalating downward.*

| State | What is active | What is restricted |
| --- | --- | --- |
| **Normal** | Issuance, trading, revenue deposits, claims, buyback | — |
| **Distress** | Revenue deposits, claims, reporting, cure deposits | New issuance, venue trading, buyback redemption |
| **Liquidation** | Liquidation deposits, liquidation claims | All issuance, all trading, ordinary buyback |
| **Closed** | Historical claims if balance remains | All operational activity |

## 1. Creation And Issuance Preparation

The lifecycle starts with deployment and product binding:

- `SteamRevenueToken` is deployed with fixed supply minted to treasury
- metadata and policy URIs are anchored on-chain
- `PrimaryIssuancePool` is deployed for staged primary sale inventory
- `RevenueDistributor` is bound to the token through the two-step token binding flow
- optional modules such as `BuybackVault`, `TransferVenueRegistry`, `SecondaryTradingVenue`, and the signed-order stack are wired
- `SystemEmergencyController` is configured if lifecycle thresholds and coordinated incident postures are in scope

At this stage, the product exists, but inventory may still be entirely in treasury and no live revenue distribution may have started yet.

## 2. Treasury Inventory Release

Treasury inventory is the unsold portion of the fixed supply. To support issuance, the treasury releases a tranche into `PrimaryIssuancePool`.

This matters for the product narrative:

- supply does not expand
- treasury inventory simply moves into a sale-ready state
- the financing path remains consistent with fixed-supply discipline

## 3. Primary Issuance

Once `PrimaryIssuancePool` holds inventory, buyers can acquire `SVT` by paying the configured settlement token amount.

Primary issuance covers:

- price quotation
- payment collection
- proceeds routing
- optional investor-eligibility checks
- sale open or close state

At this stage, inventory moves from sale pool to circulating holder balances.

## 4. Holder Acquisition And Custody

After purchase, holders control `SVT` as an ERC-20 balance. They can:

- hold the token for future revenue claims
- transfer directly to another wallet if transfers are open
- list through a custodial venue
- trade through the non-custodial signed-order stack if enabled
- redeem through buyback if funded and active

## 5. Transfer And Secondary Market Paths

The protocol supports three distinct secondary paths:

- direct ERC-20 wallet transfers
- escrowed listings in `SecondaryTradingVenue`
- signed maker-taker execution through `SignedOrderBook`, `MatchingEngine`, and `SettlementRouter`

`TransferVenueRegistry` can also register supported venues and mark venue inventory as excluded from claimable supply where that is operationally necessary.

## 6. Revenue Period Obligations And Reporting

The upgraded lifecycle introduces formal revenue periods. For each period, the operator can:

- schedule an obligation with a due date and minimum deposit expectation
- file a report with URI, hash, and hash-algorithm metadata
- attest compliance-related fields where required

This creates an explicit operator-side duty structure rather than relying on off-chain narrative alone.

## 7. Revenue Deposit And Holder Claims

Revenue is deposited into `RevenueDistributor`, either as direct holder revenue or through the gross-split path. The distributor:

- records the deposit
- computes holder share and residual allocations
- excludes treasury and sale-pool inventory from claimable supply
- preserves historical claims through magnified accounting corrections

Holders then claim against the funded distributor balance. The claim lifecycle is separate from the token contract itself.

## 8. Distress State

![Distress escalation diagram](../_diagrams/lifecycle-distress-path.drawio.svg)

*Diagram: multiple failure families converge into one distress posture; the branching logic is then governed by whether the cure window is satisfied.*

The lifecycle controller can move the protocol from Normal to Distress when thresholds show serious weakness, including:

- reporting default accumulation
- reserve coverage weakness
- revenue shortfall against required support
- uncured operational stress

In Distress:

- issuance closes
- venue-led trading is closed or halted
- reporting and corrective deposits remain possible
- holder claims can remain available
- ordinary buyback redemption is restricted

The design aims to freeze expansion and trading risk while still permitting remediation and reconciliation.

## 9. Liquidation State

If distress is not cured within the configured window, the controller can enter Liquidation.

The liquidation model works through the revenue distributor:

- new issuance is prohibited
- market activity is restricted
- liquidation proceeds can be deposited into `RevenueDistributor`
- holders claim residual value through dedicated liquidation accounting
- closure is deferred until the reconciliation state is acceptable

## 10. Closure And Final State

The terminal state is Closed. In that state:

- the ordinary product lifecycle has ended
- the distributor records protocol closure
- no normal issuance, venue trading, or ordinary operational lifecycle should be treated as live

Closure is the protocol's explicit recognition that the tokenised product has reached its end-state.

## 11. Burn Or Redemption

Two supply-reduction paths remain relevant across the lifecycle:

- direct token burning by holders or approved spenders
- reserve-backed buyback redemption through `BuybackVault`

These mechanisms reduce supply without breaking the original fixed-supply issuance discipline. In practice, the product can therefore end through a mixture of claims, redemption, liquidation accounting, and closure rather than through a single simplistic terminal action.
