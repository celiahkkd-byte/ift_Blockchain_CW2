---
title: Architecture
description: System map, module boundaries, fund flows, and high-level architecture narrative for the SVT protocol.
---

# Architecture

The SVT protocol is deliberately modular. The architecture is a structured system with distinct layers for representation, issuance, revenue distribution, buyback, market activity, governance, migration, and emergency control.

## System Architecture Diagram

![System architecture map](../_diagrams/architecture-system-map.drawio.svg)

*Diagram: the protocol is organised into governance, core product, market, and operations layers, with panel-to-panel arrows showing the dominant authority and dependency directions.*

## Fund Flow Diagram

This diagram shows how settlement tokens (payments) and SVT tokens flow through the system.

![Fund flow diagram](../_diagrams/architecture-fund-flow.drawio.svg)

*Diagram: issuance, distribution, and exit flows use different operational lanes even though they all sit inside the same protocol shell.*

**Flow legend:**

| Step | Path | Description |
| --- | --- | --- |
| ① | Treasury → PrimaryIssuancePool | Treasury releases SVT inventory into the sale pool |
| ② | Investor ↔ PrimaryIssuancePool | Investor pays settlement tokens, receives SVT |
| ③ | Operator → RevenueDistributor | Revenue operator deposits period revenue |
| ④ | RevenueDistributor → Investor | Holder claims their pro-rata distribution |
| ⑤ | Investor ↔ BuybackVault | Holder redeems SVT for settlement tokens (SVT is burned) |
| ⑥ | Investor ↔ SecondaryTradingVenue | Custodial escrow listing and secondary purchase |
| ⑦ | Investor ↔ MatchingEngine → SettlementRouter | Signed-order execution with non-custodial settlement |

## Layer Narrative

### Token Layer

`SteamRevenueToken` is the representation layer. It defines fixed supply, treasury inventory, metadata anchors, burn behaviour, transfer restrictions, and lifecycle-aware transfer discipline. It holds the product identity and supply accounting, while claim liquidity and primary-sale pricing logic live in separate modules.

### Issuance Layer

`PrimaryIssuancePool` holds sale inventory, quotes price, receives settlement tokens, routes proceeds, and enforces sale-state controls. It exists so issuance is operationally separate from treasury custody and from revenue distribution.

### Distribution Layer

`RevenueDistributor` is where the product becomes more than a basic token sale. It records formal revenue periods, binds disclosure artifacts, accepts deposits, calculates claimable balances, tracks reporting defaults, excludes non-circulating inventory, and handles liquidation proceeds.

### Buyback / Exit Layer

`BuybackVault` is an optional but important exit component. It keeps reserve-backed redemptions separate from distribution liquidity and allows price, notice, and window controls to be governed explicitly.

### Market / Transfer Layer

The architecture provides both custodial and non-custodial secondary-market paths:

![Market path comparison](../_diagrams/architecture-market-paths.drawio.svg)

*Diagram: the custodial venue and the signed-order stack solve secondary movement differently, with policy modules sitting above both execution paths.*

- `SecondaryTradingVenue` supports escrowed listings and direct settlement to sellers.
- `SignedOrderBook`, `MatchingEngine`, and `SettlementRouter` support a non-custodial maker-taker path.
- `MarketRiskControls` governs the signed-order execution surface.
- `TransferVenueRegistry` governs venue approval, settlement-asset approval, and claim exclusion policy.

### Emergency / Liquidation Layer

`SystemEmergencyController` coordinates both named incident postures and threshold-based lifecycle transitions. It orchestrates coherent system-level containment and state transitions across modules that would otherwise each need separate emergency handling.

### Governance / Role / Migration Layer

`CoreTimelock`, `RoleManager`, and `MigrationCoordinator` provide the operational control surface:

- `CoreTimelock` delays high-risk owner actions
- `RoleManager` centralises day-to-day roles
- `MigrationCoordinator` provides successor, deprecation, and cut-off state

Together, they make the system governed infrastructure with explicit ownership, role assignment, and successor coordination.

### Analytics Layer

`SteamRevenueAnalytics` is an inspection helper that packages inventory, reserve coverage, policy posture, and lifecycle visibility into a read-only layer useful in demonstrations and audits.

## Dependency Boundaries

![Dependency boundary map](../_diagrams/architecture-dependency-map.drawio.svg)

*Diagram: the token layer is the upstream spine, while governance and emergency control sit above the contracts that change operational posture.*

The main dependency logic is:

- the token layer is upstream of issuance, distribution, buyback, and market modules
- the distributor depends on the token and primary-sale pool to compute claimable circulating supply
- market modules depend on the token, settlement token, and governance policy modules
- the emergency controller depends on the core stateful modules to orchestrate system-wide postures
- governance and migration modules sit above operational modules

That separation keeps cash-flow logic, market logic, and governance logic in distinct, independently auditable contracts.

## Why The Architecture Matters

This modular shape supports three goals at once:

- the product behaves as a coherent protocol with distinct, inspectable layers
- each module can be reasoned about, tested, and demonstrated independently
- the project covers the full arc from token issuance through governance, migration, distress, and validation
