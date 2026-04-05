# SVT Protocol V2 Design Note

## Purpose

`SVT Protocol V2` is a redeploy-required upgrade of the existing revenue-right
architecture. It preserves the ERC-20 product structure and the modular sale,
distribution, buyback, market, governance, and analytics layers, but adds two
new product controls:

- explicit issuer/operator obligations for each revenue period, and
- a threshold-based distress and liquidation lifecycle.

This version is not a parameter-only revision. It should be treated as a fresh
deployment version with new wiring and new operator expectations.

## 1. New Obligation Model

The holder-side economics remain the same: investors receive pro-rata exposure
to eligible revenue rights and claim settlement-token distributions. The major
change is that issuer/operator responsibilities are now represented directly in
protocol state rather than only in documentation.

### Period obligations

`RevenueDistributor` now supports a formal period-obligation schedule:

- `schedulePeriodObligation(...)` creates a due date and a minimum deposit
  expectation for a named period,
- `filePeriodReport(...)` binds `periodLabel`, `reportURI`, `reportHash`, and
  the report-hash algorithm,
- optional transfer-compliance and venue-compliance attestations can be
  required per period,
- missing reporting or insufficient deposit progress is observable on-chain
  through `periodObligationState(...)` and `reportingDefaultCount()`.

### Coverage obligations

`SystemEmergencyController` now tracks threshold-style protocol obligations:

- required claim-reserve support,
- required buyback-reserve support,
- minimum coverage ratios for both paths,
- maximum tolerated reporting defaults,
- a cure window before Distress escalates to Liquidation.

## 2. Protocol Lifecycle

The lifecycle model is:

1. `Normal`
2. `Distress`
3. `Liquidation`
4. `Closed`

### Normal

- ordinary issuance remains open,
- ordinary secondary-market activity remains open,
- ordinary revenue deposits and holder claims remain available.

### Distress

- issuance is closed,
- venue-led trading is closed or halted,
- direct reporting and corrective deposits remain available,
- holder claims remain available,
- buyback reserve restoration remains available,
- ordinary buyback redemption is restricted.

### Liquidation

- new issuance is prohibited,
- ordinary transfer/trading surfaces are restricted,
- liquidation proceeds can be deposited into `RevenueDistributor`,
- holders claim residual distributable value through a dedicated liquidation
  accounting path,
- the controller can only move to `Closed` after outstanding ordinary and
  liquidation balances are reconciled.

### Closed

- ordinary operation has ended,
- the distributor records protocol closure,
- no further normal issuance, venue trading, or claims workflow should be
  treated as active.

## 3. Trigger Families

The implemented trigger families are:

- reserve coverage weakness,
- revenue shortfall against required claim support,
- reporting default across scheduled periods,
- failed cure after the configured distress window.

The lifecycle controller exposes these conditions through
`thresholdState()` and records the active transition cause through
`lastProtocolTrigger`.

## 4. Module Dependencies

### Primary modified modules

- `SteamRevenueToken`
  Lifecycle-aware transfer restrictions now observe the controller state.
- `RevenueDistributor`
  Adds period obligations, reporting/default detection, liquidation deposits,
  liquidation claims, and closure state.
- `BuybackVault`
  Allows reserve restoration in Distress but restricts ordinary redemption
  outside `Normal`.
- `SystemEmergencyController`
  Adds protocol state, thresholds, cure logic, and liquidation/closure
  orchestration.

### Supporting modified modules

- `PrimaryIssuancePool`
  Restricts purchase flow outside `Normal` and accepts controller-led reopening
  after a successful cure.
- `SecondaryTradingVenue`
  Restricts venue operations outside `Normal` and accepts controller-led
  reopening after cure.
- `MatchingEngine`
  Restricts execution outside `Normal` and accepts controller-led reopening
  after cure.
- `MarketRiskControls`
  Accepts controller-led trading-halt restoration after cure.

### Operationally affected modules

- `TransferVenueRegistry`
  No major architectural rewrite, but its registered venues are now subject to
  lifecycle-driven restrictions.
- `SettlementRouter`
  No material logic change, but its matching-engine caller path depends on the
  lifecycle state of the market stack.
- `SteamRevenueAnalytics`
  Remains a read-only inspection layer; it should be interpreted together with
  the lifecycle controller and distributor state in V2.

## 5. Deployment and Redeployment Implications

This version should be deployed as a new system. The intended operator posture
is to redeploy the full module suite:

- `SteamRevenueToken`
- `PrimaryIssuancePool`
- `RevenueDistributor`
- `BuybackVault`
- `TransferVenueRegistry`
- `SecondaryTradingVenue`
- `SystemEmergencyController`
- `SignedOrderBook`
- `MarketRiskControls`
- `SettlementRouter`
- `MatchingEngine`
- `SteamRevenueAnalytics`

That full redeployment posture is preferred because lifecycle-controller wiring,
distress-threshold configuration, and obligation-state expectations are now part
of the versioned protocol design rather than optional post-hoc tweaks.

## 6. Environment and Bootstrap Requirements

The new deployment version requires these additional environment variables:

- `REQUIRED_CLAIM_RESERVE_FLOOR`
- `REQUIRED_BUYBACK_RESERVE_FLOOR`
- `MIN_CLAIM_RESERVE_COVERAGE_BPS`
- `MIN_BUYBACK_RESERVE_COVERAGE_BPS`
- `MAX_REPORTING_DEFAULTS`
- `DISTRESS_CURE_PERIOD`

Owner-led deployment wires them during `Deploy.s.sol`. Governed deployment
wires them during the governed bootstrap batch so the timelock-owned system
enters service with the same lifecycle configuration.

## 7. Liquidation Settlement Treatment

Protocol V2 does not require a mandatory liquidation burn path. Liquidation is
implemented through:

- a dedicated liquidation-proceeds deposit path,
- per-holder liquidation claim accounting,
- residual-value routing to the configured residual recipient where applicable,
- explicit closure once the remaining ordinary and liquidation balances have
  been reconciled.

The economic unwind therefore relies on settlement and distribution logic rather
than token destruction.
