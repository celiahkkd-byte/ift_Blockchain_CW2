# Migration Playbook

This project does not use proxy upgrades. If a live module is faulty, migration
must happen through an operational playbook rather than an in-place code swap.

## 1. Trigger Events

The playbook should be activated when any of the following occurs:

- `RevenueDistributor` accounting or claim logic is suspected to be wrong,
- `SecondaryTradingVenue` contains a listing or settlement flaw,
- `MatchingEngine`, `SettlementRouter`, or `MarketRiskControls` contain a
  routing, signature-validation, or market-policy flaw,
- `BuybackVault` reserve accounting or payout assumptions are compromised,
- governance credentials are suspected to be unsafe,
- the settlement token becomes paused, blacklisted, or operationally unstable.

## 2. Freeze First

Before any migration, activate the appropriate emergency posture:

- distributor issue: `activateDistributorIncidentPosture()`,
- buyback reserve issue: `activateBuybackReserveIncidentPosture()`,
- venue or signed-order market issue: `activateSecondaryVenueIncidentPosture()`,
- settlement-token issue: `activateSettlementTokenIncidentPosture()`,
- governance or system-wide issue: `activateGovernanceIncidentPosture()` or
  `activateFullStop()`.

The purpose of the controller is containment, not upgrade automation.

## 3. Module Lifecycle State Machine

`MigrationCoordinator` now exposes an explicit lifecycle view for each module.
The on-chain lifecycle is:

| State | On-chain meaning | Operational expectation |
| --- | --- | --- |
| `UNREGISTERED` | module has not been registered | not a valid live or successor source |
| `REGISTERED_STANDBY` | module is registered but not active and not deprecated | pre-live or successor-preparation state only |
| `ACTIVE` | module is the active source for its module family and is not deprecated | normal routed write target, subject to emergency controls |
| `DEPRECATED_PRE_CUTOFF` | legacy module is deprecated but the cut-off time has not yet passed | freeze new ingress, publish successor and user instructions, reconcile balances |
| `DEPRECATED_POST_CUTOFF` | legacy module is deprecated and the cut-off time has passed | no new user ingress; unwind and reconciliation only |
| `FINALIZED_LEGACY` | legacy module has been finalized after successor activation and cut-off | historical / audit source only |

Two additional facts matter during migration:

- `activeModuleByType` is the authoritative live write/read source for each
  module family,
- `moduleLifecycleFacts(...)` exposes whether a deprecated module's successor is
  already active, whether the cut-off has been reached, and which reconciliation
  artifact has finalized the hand-off,
- `moduleOperationPolicy(...)` exposes both the expected protocol mode
  (`LIVE`, `UNWIND_ONLY`, `RECONCILIATION_ONLY`, `HISTORICAL_ONLY`) and whether
  the legacy contract still accepts fresh economic ingress.

Freeze is a module-specific overlay rather than a separate lifecycle state. In
practice the production sequence is:

1. apply the relevant emergency or migration freeze,
2. mark the legacy module deprecated and publish `migrationURI`,
3. switch `activeModuleByType` to the successor when ready,
4. wait for or reach the cut-off,
5. call `finalizeMigration(...)` with a reconciliation `completionURI`.

## 4. Snapshot and Reconciliation Artifacts

Before deploying replacement modules, capture:

- token inventory split between treasury, sale pool, circulating holders, and
  burned supply,
- distributor state: total deposited, total claimed, unclaimed balance,
  eligible supply, excluded venue inventory, and formal snapshots,
- buyback state: reserve ledger, actual settlement-token balance, price, window,
  and pending withdrawals,
- venue state: `nextListingId`, `activeListingInventory`, and the set of live
  listings reconstructed from on-chain events,
- signed-order market state: registered settlement assets, invalid order
  classes, fee caps, matching-engine fee model, and any active venue registry
  entry for the market path,
- emergency posture and role assignments,
- all pending timelocked governance or recovery requests.

Artifact expectations:

- `migrationURI` should point to the migration notice, scope, snapshot source,
  successor address, cut-off time, and user-facing instructions,
- `completionURI` should point to the final reconciliation report, residual
  exception list, and explicit statement that the successor is the live source.

## 5. Replacement Sequence

The expected sequence is:

1. freeze affected modules,
2. publish incident notice and proposed migration scope,
3. snapshot state and reconcile balances,
4. deploy the replacement module,
5. wire the replacement through governed role changes,
6. if the market stack is affected, register the successor engine, publish the
   new venue-policy URI, and keep the legacy engine closed,
7. migrate or unwind inventory and reserves,
8. verify post-migration balances against the snapshot,
9. reopen only the modules that have been reviewed.

## 6. Module Call Policy by Migration Phase

The protocol is not fully automated, so front ends and operators need a clear
module-by-module rule set:

| Module | Freeze or `DEPRECATED_PRE_CUTOFF` | `DEPRECATED_POST_CUTOFF` / finalized expectation |
| --- | --- | --- |
| `PrimaryIssuancePool` | new `purchase(...)` and `purchaseExactTokens(...)` should revert once migration close is active | sale stays closed; only governed inventory recovery / successor routing should remain |
| `RevenueDistributor` | new deposits and/or claims should revert according to the selected freeze flags | no new live revenue operations against the legacy distributor; use successor or reconciliation process |
| `BuybackVault` | reserve funding and/or redemption should revert according to the selected freeze flags | legacy vault is reserve-reconciliation only until operators close it out |
| `SecondaryTradingVenue` | new listings and purchases should revert once migration close is active | seller unwind paths such as cancel / expiry cleanup may continue until escrow is cleared |
| `MatchingEngine` | `executeOrder(...)` should revert when the engine is closed or trading is halted | no legacy execution after cut-off; makers may still revoke stale intent through order-book cancel / nonce invalidation tooling |

This distinction is deliberate. Legacy modules should stop accepting fresh
economic ingress before they stop being useful for unwind, audit, or
reconciliation.

If `moduleOperationPolicy(...)` reports `migrationGuardMismatch = true`, the
protocol state machine and the legacy contract's actual ingress gate have
diverged. That should be treated as a migration misconfiguration rather than a
benign informational warning.

## 7. User-Facing Migration Sequence

The user-facing sequence should be disclosed explicitly:

1. incident notice is published and the affected module is frozen,
2. `migrationURI` is published with successor address and cut-off time,
3. front ends stop routing new writes to the legacy module,
4. users are told whether they must claim, cancel, unwind, or simply wait for
   successor cut-over,
5. governance switches `activeModuleByType` to the successor,
6. after cut-off and reconciliation, `finalizeMigration(...)` publishes the
   `completionURI`,
7. front ends treat the legacy module as read-only historical state.

## 8. Active Source Priority and Finalisation

Front ends, operators, and auditors should use the following priority rules:

1. `activeModuleByType` is the authoritative live read source for each module
   family,
2. a deprecated module remains the legacy source until governance explicitly
   switches `activeModuleByType` to the successor,
3. `finalizeMigration(...)` should be called only after the successor has been
   made active and the legacy cut-off time has passed,
4. after finalisation, the legacy module should be treated as historical /
   reconciliation-only rather than live operational state.

This does not automate state porting, but it does make the active read source
and migration completion point explicit on-chain.

## 9. Approval Standard

Production migration should require:

- multisig approval,
- timelocked notice for non-emergency rewiring,
- a published before/after state summary,
- and explicit confirmation of which claims, reserves, or listings were moved,
  cancelled, or honoured.

## 10. Limits of the Current Repo

The repository provides the controls needed to freeze, inspect, and replace
modules in an orderly way. It now also provides active-module priority and
migration finalisation markers, but it still does not provide automatic
state-porting for claims, listings, orders, or reserves. That limitation
should be disclosed clearly rather than hidden behind upgrade rhetoric.
