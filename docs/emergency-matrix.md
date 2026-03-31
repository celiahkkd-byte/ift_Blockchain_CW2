# Emergency State Matrix

This document explains how the production-style emergency posture is coordinated
across the modular system.

## 1. Why a System-Level Controller Exists

The system already includes local controls such as token pause, sale closure,
buyback activation, and distributor pause. Those controls are useful, but they
do not by themselves define a coordinated response to a broader operational or
infrastructure incident.

`SystemEmergencyController` provides that coordination layer. It is designed to
be assigned as the emergency guardian or pause guardian across the main
execution modules, so a single authorised emergency actor can move the product
into a known defensive posture without first reconfiguring module-level roles.

## 2. Coordinated Emergency Postures

### Secondary-Venue Incident

Trigger:
- an issue is isolated to `SecondaryTradingVenue`
- secondary listings or purchases should stop
- primary sale and revenue claims may continue

Controller action:
- close `SecondaryTradingVenue`

Unaffected modules:
- `SteamRevenueToken`
- `PrimaryIssuancePool`
- `RevenueDistributor`
- `BuybackVault`

### Primary-and-Secondary Market Freeze

Trigger:
- market-access operations should stop
- distribution and redemption logic may continue

Controller action:
- close `PrimaryIssuancePool`
- close `SecondaryTradingVenue`

Unaffected modules:
- `SteamRevenueToken`
- `RevenueDistributor`
- `BuybackVault`

### Revenue-and-Buyback Incident

Trigger:
- a cash-flow allocation or redemption issue affects payout modules
- token transferability and listing activity may continue temporarily

Controller action:
- pause `RevenueDistributor`
- pause `BuybackVault`

Unaffected modules:
- `SteamRevenueToken`
- `PrimaryIssuancePool`
- `SecondaryTradingVenue`

### Settlement-Token Incident

Trigger:
- the settlement token is paused, blacklisted, upgraded unexpectedly, or
  otherwise treated as unsafe for immediate settlement

Controller action:
- close `PrimaryIssuancePool`
- close `SecondaryTradingVenue`
- pause `RevenueDistributor`
- pause `BuybackVault`

Rationale:
- cash-flow settlement and redemption should stop
- new market entries should stop
- pure ERC-20 transferability can remain active while the issuer assesses the
  incident

### Full Stop

Trigger:
- severe protocol, custody, or accounting incident
- the safest response is to freeze all operational layers

Controller action:
- pause `SteamRevenueToken`
- close `PrimaryIssuancePool`
- close `SecondaryTradingVenue`
- pause `RevenueDistributor`
- pause `BuybackVault`

## 3. Governance Assumption

The controller does not remove the need for strong governance. It assumes:
- `owner` should be a multisig or governed administrative wallet in production,
- `emergencyOperator` may be assigned separately from `owner`,
- resumption from an emergency posture should follow formal review and, where
  appropriate, module-level owner action.

For coursework purposes, the controller demonstrates a coherent emergency
design even if the demo deployment still uses a single wallet.

## 4. Recovery and Migration Note

The emergency controller is a freeze-and-contain tool, not a full upgrade
framework. If a live module is found to be faulty, the expected production path
is:
1. activate the relevant emergency posture,
2. snapshot balances and state,
3. deploy the replacement module,
4. reconcile reserves, claims, and venue balances,
5. complete migration under governed procedures.

That migration story is intentionally described as an operational policy rather
than hard-coded proxy logic.
