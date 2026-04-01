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

The controller now exposes an explicit core-module view through
`moduleState()` and an advanced-market view through `advancedMarketState()`.
The postures below therefore apply to both the custodial listing venue and, if
configured, the signed-order market stack.

| Posture | Token Transfers | Primary Sale | Secondary Venue | Signed-Order Market | Revenue Claims | Buyback | Typical Trigger |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `DISTRIBUTOR_INCIDENT` | open | open | open | open | paused | open | accounting or claim issue isolated to `RevenueDistributor` |
| `BUYBACK_RESERVE_INCIDENT` | open | open | open | open | open | paused | reserve mismatch or buyback-policy incident |
| `SECONDARY_VENUE_INCIDENT` | open | open | closed | closed and halted | open | open | venue, routing, or market-access issue across secondary execution paths |
| `PRIMARY_AND_SECONDARY_MARKET_FREEZE` | open | closed | closed | closed and halted | open | open | market-access freeze without halting claims |
| `REVENUE_AND_BUYBACK_INCIDENT` | open | open | open | open | paused | paused | payout-stack issue across claims and redemption |
| `SETTLEMENT_TOKEN_INCIDENT` | open | closed | closed | closed and halted | paused | paused | settlement token paused, blacklisted, or operationally unsafe |
| `GOVERNANCE_INCIDENT` | paused | closed | closed | closed and halted | paused | paused | governance compromise or high-confidence admin incident |
| `FULL_STOP` | paused | closed | closed | closed and halted | paused | paused | generic system-wide containment posture |

`GOVERNANCE_INCIDENT` and `FULL_STOP` intentionally produce the same module
freeze pattern. The distinction is the recorded incident cause, which matters
for operational reporting and post-incident review.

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
5. if the signed-order stack is live, close `MatchingEngine`, halt
   `MarketRiskControls`, and publish the market successor path,
6. complete migration under governed procedures.

That migration story is intentionally described as an operational policy rather
than hard-coded proxy logic. See `docs/migration-playbook.md` for the expected
freeze, snapshot, replacement, and reconciliation sequence.
