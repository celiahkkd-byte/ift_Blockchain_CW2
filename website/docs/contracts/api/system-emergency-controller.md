---
title: SystemEmergencyController
description: Cross-module emergency posture controller and threshold-based distress, liquidation, and closure logic.
slug: /contracts/api/system-emergency-controller
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Governance and Operations

# SystemEmergencyController
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/66cfbca75eebc51b602e2dfc2c8e9687a9e79885/contracts/SystemEmergencyController.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/66cfbca75eebc51b602e2dfc2c8e9687a9e79885/contracts/SystemEmergencyController.sol)
**Inherits:** `Owned`

**Title:**
System Emergency Controller

Cross-module incident and lifecycle controller for the SVT protocol.

The controller can activate named emergency postures and drive `Normal -> Distress -> Liquidation -> Closed`.


## State Variables
### POSTURE_DISTRIBUTOR_INCIDENT

```solidity
bytes32 public constant POSTURE_DISTRIBUTOR_INCIDENT = keccak256("DISTRIBUTOR_INCIDENT")
```


### POSTURE_BUYBACK_RESERVE_INCIDENT

```solidity
bytes32 public constant POSTURE_BUYBACK_RESERVE_INCIDENT = keccak256("BUYBACK_RESERVE_INCIDENT")
```


### POSTURE_GOVERNANCE_INCIDENT

```solidity
bytes32 public constant POSTURE_GOVERNANCE_INCIDENT = keccak256("GOVERNANCE_INCIDENT")
```


### POSTURE_SECONDARY_VENUE_INCIDENT

```solidity
bytes32 public constant POSTURE_SECONDARY_VENUE_INCIDENT = keccak256("SECONDARY_VENUE_INCIDENT")
```


### POSTURE_PRIMARY_AND_SECONDARY_MARKET_FREEZE

```solidity
bytes32 public constant POSTURE_PRIMARY_AND_SECONDARY_MARKET_FREEZE =
    keccak256("PRIMARY_AND_SECONDARY_MARKET_FREEZE")
```


### POSTURE_REVENUE_AND_BUYBACK_INCIDENT

```solidity
bytes32 public constant POSTURE_REVENUE_AND_BUYBACK_INCIDENT = keccak256("REVENUE_AND_BUYBACK_INCIDENT")
```


### POSTURE_SETTLEMENT_TOKEN_INCIDENT

```solidity
bytes32 public constant POSTURE_SETTLEMENT_TOKEN_INCIDENT = keccak256("SETTLEMENT_TOKEN_INCIDENT")
```


### POSTURE_FULL_STOP

```solidity
bytes32 public constant POSTURE_FULL_STOP = keccak256("FULL_STOP")
```


### POSTURE_PROTOCOL_DISTRESS

```solidity
bytes32 public constant POSTURE_PROTOCOL_DISTRESS = keccak256("PROTOCOL_DISTRESS")
```


### POSTURE_PROTOCOL_LIQUIDATION

```solidity
bytes32 public constant POSTURE_PROTOCOL_LIQUIDATION = keccak256("PROTOCOL_LIQUIDATION")
```


### POSTURE_PROTOCOL_CLOSED

```solidity
bytes32 public constant POSTURE_PROTOCOL_CLOSED = keccak256("PROTOCOL_CLOSED")
```


### TOKEN

```solidity
SteamRevenueToken private immutable TOKEN
```


### PRIMARY_SALE_POOL

```solidity
PrimaryIssuancePool private immutable PRIMARY_SALE_POOL
```


### REVENUE_DISTRIBUTOR

```solidity
RevenueDistributor private immutable REVENUE_DISTRIBUTOR
```


### BUYBACK_VAULT

```solidity
BuybackVault private immutable BUYBACK_VAULT
```


### SECONDARY_TRADING_VENUE

```solidity
SecondaryTradingVenue private immutable SECONDARY_TRADING_VENUE
```


### matchingEngine

```solidity
MatchingEngine public matchingEngine
```


### marketRiskControls

```solidity
MarketRiskControls public marketRiskControls
```


### emergencyOperator

```solidity
address public emergencyOperator
```


### roleManager

```solidity
address public roleManager
```


### protocolState

```solidity
ProtocolState public protocolState
```


### lastProtocolTrigger

```solidity
DistressTrigger public lastProtocolTrigger
```


### lastActivatedPosture

```solidity
bytes32 public lastActivatedPosture
```


### lastActivatedAt

```solidity
uint256 public lastActivatedAt
```


### postureActivationCount

```solidity
uint256 public postureActivationCount
```


### requiredClaimReserveFloor

```solidity
uint256 public requiredClaimReserveFloor
```


### requiredBuybackReserveFloor

```solidity
uint256 public requiredBuybackReserveFloor
```


### minimumClaimReserveCoverageBps

```solidity
uint256 public minimumClaimReserveCoverageBps
```


### minimumBuybackReserveCoverageBps

```solidity
uint256 public minimumBuybackReserveCoverageBps
```


### maxReportingDefaults

```solidity
uint256 public maxReportingDefaults
```


### distressCurePeriod

```solidity
uint256 public distressCurePeriod
```


### distressEnteredAt

```solidity
uint256 public distressEnteredAt
```


### liquidationEnteredAt

```solidity
uint256 public liquidationEnteredAt
```


### closedAt

```solidity
uint256 public closedAt
```


### distressClosedPrimarySale

```solidity
bool private distressClosedPrimarySale
```


### distressClosedSecondaryVenue

```solidity
bool private distressClosedSecondaryVenue
```


### distressClosedMatchingEngine

```solidity
bool private distressClosedMatchingEngine
```


### distressHaltedSignedOrderTrading

```solidity
bool private distressHaltedSignedOrderTrading
```


## Functions
### onlyEmergencyAuthority


```solidity
modifier onlyEmergencyAuthority() ;
```

### constructor

Deploys the emergency controller for the core SVT product stack.


```solidity
constructor(
    address initialOwner,
    address tokenAddress,
    address primarySalePoolAddress,
    address revenueDistributorAddress,
    address buybackVaultAddress,
    address secondaryTradingVenueAddress
) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over thresholds and emergency delegation.|
|`tokenAddress`|`address`|Product token address.|
|`primarySalePoolAddress`|`address`|Primary issuance pool address.|
|`revenueDistributorAddress`|`address`|Revenue distributor address.|
|`buybackVaultAddress`|`address`|Buyback vault address.|
|`secondaryTradingVenueAddress`|`address`|Secondary trading venue address.|


### productToken

Returns the product token controlled by this emergency layer.


```solidity
function productToken() external view returns (SteamRevenueToken);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`SteamRevenueToken`|The product token instance.|


### primarySalePool


```solidity
function primarySalePool() external view returns (PrimaryIssuancePool);
```

### revenueDistributor


```solidity
function revenueDistributor() external view returns (RevenueDistributor);
```

### buybackVault


```solidity
function buybackVault() external view returns (BuybackVault);
```

### secondaryTradingVenue


```solidity
function secondaryTradingVenue() external view returns (SecondaryTradingVenue);
```

### setEmergencyOperator


```solidity
function setEmergencyOperator(address newOperator) external onlyOwner;
```

### setRoleManager


```solidity
function setRoleManager(address newRoleManager) external onlyOwner;
```

### setReserveObligations

Updates the absolute reserve-floor obligations used by threshold evaluation.


```solidity
function setReserveObligations(uint256 newClaimReserveFloor, uint256 newBuybackReserveFloor) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newClaimReserveFloor`|`uint256`|Minimum claim-liquidity floor.|
|`newBuybackReserveFloor`|`uint256`|Minimum buyback-liquidity floor.|


### setDistressThresholds

Updates coverage thresholds, reporting-default tolerance, and cure-period length.


```solidity
function setDistressThresholds(
    uint256 newMinimumClaimReserveCoverageBps,
    uint256 newMinimumBuybackReserveCoverageBps,
    uint256 newMaxReportingDefaults,
    uint256 newDistressCurePeriod
) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMinimumClaimReserveCoverageBps`|`uint256`|Minimum claim-reserve coverage in basis points.|
|`newMinimumBuybackReserveCoverageBps`|`uint256`|Minimum buyback-reserve coverage in basis points.|
|`newMaxReportingDefaults`|`uint256`|Maximum allowed reporting defaults before distress.|
|`newDistressCurePeriod`|`uint256`|Seconds allowed to cure distress before liquidation becomes available.|


### setAdvancedMarketStack

Wires the optional signed-order market stack into emergency control.


```solidity
function setAdvancedMarketStack(address newMatchingEngine, address newMarketRiskControls) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMatchingEngine`|`address`|Matching engine address, or zero when not used.|
|`newMarketRiskControls`|`address`|Market-risk controls address, or zero when not used.|


### moduleState


```solidity
function moduleState()
    external
    view
    returns (
        bool tokenPaused,
        bool primarySaleClosed,
        bool distributorPaused,
        bool buybackPaused,
        bool secondaryVenueClosed
    );
```

### advancedMarketState


```solidity
function advancedMarketState()
    external
    view
    returns (
        bool matchingEngineConfigured,
        bool matchingEngineClosed,
        bool riskControlsConfigured,
        bool signedOrderTradingHalted
    );
```

### thresholdState

Returns the current reserve and reporting thresholds used for distress evaluation.


```solidity
function thresholdState()
    public
    view
    returns (
        uint256 claimLiquidityAvailable,
        uint256 claimReserveTarget,
        uint256 claimReserveCoverageBps,
        uint256 buybackLiquidityAvailable,
        uint256 buybackReserveTarget,
        uint256 buybackReserveCoverageBps,
        uint256 reportingDefaults,
        bool reserveCoverageBreached,
        bool revenueShortfallBreached,
        bool reportingDefaultBreached,
        bool curePeriodExpired
    );
```

### enterDistressFromThresholds

Enters `Distress` when the current thresholds indicate a live breach.


```solidity
function enterDistressFromThresholds() external;
```

### cureDistress

Restores the protocol to `Normal` once the active distress trigger has been cured.


```solidity
function cureDistress() external;
```

### enterLiquidationAfterCureFailure

Escalates from `Distress` to `Liquidation` after an uncured breach.


```solidity
function enterLiquidationAfterCureFailure() external;
```

### closeLiquidationProtocol

Closes the liquidation protocol once the distributor confirms reconciliation.


```solidity
function closeLiquidationProtocol() external;
```

### activateDistributorIncidentPosture

Activates the distributor-only incident posture.


```solidity
function activateDistributorIncidentPosture() external onlyEmergencyAuthority;
```

### activateBuybackReserveIncidentPosture

Activates the buyback-reserve incident posture.


```solidity
function activateBuybackReserveIncidentPosture() external onlyEmergencyAuthority;
```

### activateSecondaryVenueIncidentPosture

Activates the secondary-market incident posture across venue and signed-order paths.


```solidity
function activateSecondaryVenueIncidentPosture() external onlyEmergencyAuthority;
```

### activatePrimaryAndSecondaryMarketFreeze


```solidity
function activatePrimaryAndSecondaryMarketFreeze() external onlyEmergencyAuthority;
```

### activateRevenueAndBuybackIncidentPosture


```solidity
function activateRevenueAndBuybackIncidentPosture() external onlyEmergencyAuthority;
```

### activateSettlementTokenIncidentPosture


```solidity
function activateSettlementTokenIncidentPosture() external onlyEmergencyAuthority;
```

### activateGovernanceIncidentPosture

Activates the governance-compromise incident posture.


```solidity
function activateGovernanceIncidentPosture() external onlyEmergencyAuthority;
```

### activateFullStop

Activates the most restrictive emergency posture across the core product stack.


```solidity
function activateFullStop() external onlyEmergencyAuthority;
```

### _pauseTokenIfNeeded


```solidity
function _pauseTokenIfNeeded() internal;
```

### _closePrimarySaleIfOpen


```solidity
function _closePrimarySaleIfOpen() internal;
```

### _closeSecondaryVenueIfOpen


```solidity
function _closeSecondaryVenueIfOpen() internal;
```

### _freezeSecondaryMarkets


```solidity
function _freezeSecondaryMarkets() internal;
```

### _applyDistressRestrictions


```solidity
function _applyDistressRestrictions() internal;
```

### _applyLiquidationRestrictions


```solidity
function _applyLiquidationRestrictions() internal;
```

### _restoreDistressRestrictions


```solidity
function _restoreDistressRestrictions() internal;
```

### _closeMatchingEngineIfOpen


```solidity
function _closeMatchingEngineIfOpen() internal;
```

### _haltSignedOrderTradingIfNeeded


```solidity
function _haltSignedOrderTradingIfNeeded() internal;
```

### _pauseDistributorIfNeeded


```solidity
function _pauseDistributorIfNeeded() internal;
```

### _pauseBuybackVaultIfNeeded


```solidity
function _pauseBuybackVaultIfNeeded() internal;
```

### _recordEmergencyPosture


```solidity
function _recordEmergencyPosture(bytes32 posture) internal;
```

### _transitionProtocolState


```solidity
function _transitionProtocolState(ProtocolState newState, DistressTrigger trigger) internal;
```

### _currentThresholdTrigger


```solidity
function _currentThresholdTrigger() internal view returns (DistressTrigger trigger);
```

### _coverageBps


```solidity
function _coverageBps(uint256 availableAmount, uint256 targetAmount) internal pure returns (uint256);
```

### _onlyEmergencyAuthority


```solidity
function _onlyEmergencyAuthority() internal view;
```

## Events
### EmergencyOperatorUpdated

```solidity
event EmergencyOperatorUpdated(address indexed previousOperator, address indexed newOperator);
```

### RoleManagerUpdated

```solidity
event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
```

### ReserveObligationsUpdated

```solidity
event ReserveObligationsUpdated(
    uint256 previousClaimReserveFloor,
    uint256 newClaimReserveFloor,
    uint256 previousBuybackReserveFloor,
    uint256 newBuybackReserveFloor
);
```

### DistressThresholdsUpdated

```solidity
event DistressThresholdsUpdated(
    uint256 previousClaimCoverageBps,
    uint256 newClaimCoverageBps,
    uint256 previousBuybackCoverageBps,
    uint256 newBuybackCoverageBps,
    uint256 previousMaxReportingDefaults,
    uint256 newMaxReportingDefaults,
    uint256 previousCurePeriod,
    uint256 newCurePeriod
);
```

### AdvancedMarketStackUpdated

```solidity
event AdvancedMarketStackUpdated(
    address indexed previousMatchingEngine,
    address indexed newMatchingEngine,
    address indexed previousRiskControls,
    address newRiskControls
);
```

### EmergencyPostureActivated

```solidity
event EmergencyPostureActivated(bytes32 indexed posture, address indexed caller, uint256 activationCount);
```

### ProtocolStateTransition

```solidity
event ProtocolStateTransition(
    ProtocolState indexed previousState,
    ProtocolState indexed newState,
    DistressTrigger indexed trigger,
    address caller,
    uint256 timestamp
);
```

## Enums
### ProtocolState

```solidity
enum ProtocolState {
    Normal,
    Distress,
    Liquidation,
    Closed
}
```

### DistressTrigger

```solidity
enum DistressTrigger {
    None,
    ReserveCoverage,
    RevenueShortfall,
    ReportingDefault,
    CureFailure
}
```
