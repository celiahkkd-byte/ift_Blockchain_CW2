---
title: Contracts / API Reference
description: Overview of the generated contract reference and how it is built.
---

# Contracts / API Reference

The pages in this section are generated automatically from the latest Solidity source in `contracts/`. They are not hand-maintained write-ups. The generation pipeline reads NatSpec-rich source via `forge doc`, transforms the markdown into Docusaurus-ready pages, and groups the result by protocol layer.

## What Is Included

The generated reference covers the major externally relevant protocol modules:

- token, issuance, distribution, and buyback
- custodial and non-custodial market layers
- venue and market-risk policy
- timelock governance, roles, migration, emergency control, and analytics

Each page is intended to expose:

- the contract description
- public and external function signatures
- parameter and return documentation where NatSpec is present
- relevant state variables and events surfaced by the generator

## Regeneration Rule

These pages should never be edited directly. Instead:

1. update Solidity and NatSpec in `contracts/`
2. run `npm run docs:generate` from `website/`
3. rebuild the site

The publish workflow does this automatically on every deployment build.

## Layer Structure

### Core Product Layer

- `SteamRevenueToken`
- `PrimaryIssuancePool`
- `RevenueDistributor`
- `BuybackVault`

### Market Layer

- `SecondaryTradingVenue`
- `SignedOrderBook`
- `MatchingEngine`
- `SettlementRouter`
- `MarketRiskControls`
- `TransferVenueRegistry`

### Governance And Operations

- `CoreTimelock`
- `RoleManager`
- `MigrationCoordinator`
- `SystemEmergencyController`
- `SteamRevenueAnalytics`

Use the sidebar to open the individual generated pages.
