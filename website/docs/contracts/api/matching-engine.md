---
title: MatchingEngine
description: Maker-taker trade execution, fee policy enforcement, and lifecycle-aware market controls.
slug: /contracts/api/matching-engine
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Market Layer

# MatchingEngine
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/66cfbca75eebc51b602e2dfc2c8e9687a9e79885/contracts/MatchingEngine.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/66cfbca75eebc51b602e2dfc2c8e9687a9e79885/contracts/MatchingEngine.sol)
**Inherits:** `Owned`, `ReentrancyGuard`, `IMatchingEngineMigrationControl`

**Title:**
Matching Engine

Executes signed maker-taker trades for the non-custodial SVT market stack.

Order validation lives in `SignedOrderBook` and settlement transfer logic lives in `SettlementRouter`.


## State Variables
### BPS_SCALE

```solidity
uint256 public constant BPS_SCALE = 10_000
```


### ORDER_BOOK

```solidity
SignedOrderBook public immutable ORDER_BOOK
```


### SETTLEMENT_ROUTER

```solidity
SettlementRouter public immutable SETTLEMENT_ROUTER
```


### RISK_CONTROLS

```solidity
MarketRiskControls public immutable RISK_CONTROLS
```


### marketAdmin

```solidity
address public marketAdmin
```


### emergencyGuardian

```solidity
address public emergencyGuardian
```


### roleManager

```solidity
address public roleManager
```


### lifecycleController

```solidity
address public lifecycleController
```


### migrationCoordinator

```solidity
address public migrationCoordinator
```


### feeRecipient

```solidity
address public feeRecipient
```


### marketClosed

```solidity
bool public marketClosed
```


### migrationMarketCloseLocked

```solidity
bool public migrationMarketCloseLocked
```


### makerFeeBps

```solidity
uint256 public makerFeeBps
```


### takerFeeBps

```solidity
uint256 public takerFeeBps
```


### totalMatchedTokenVolume

```solidity
uint256 public totalMatchedTokenVolume
```


### totalMatchedSettlementVolume

```solidity
uint256 public totalMatchedSettlementVolume
```


## Functions
### constructor

Deploys the matching engine for a specific signed-order market stack.


```solidity
constructor(
    address initialOwner,
    address orderBookAddress,
    address settlementRouterAddress,
    address riskControlsAddress,
    address initialFeeRecipient
) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over market policy and lifecycle wiring.|
|`orderBookAddress`|`address`|Signed-order registry used for order validation and fill tracking.|
|`settlementRouterAddress`|`address`|Settlement router used to move product and settlement tokens.|
|`riskControlsAddress`|`address`|Market-risk policy module used at execution time.|
|`initialFeeRecipient`|`address`|Recipient of maker and taker fees.|


### setMarketAdmin


```solidity
function setMarketAdmin(address newAdmin) external onlyOwner;
```

### setEmergencyGuardian


```solidity
function setEmergencyGuardian(address newGuardian) external onlyOwner;
```

### setRoleManager


```solidity
function setRoleManager(address newRoleManager) external onlyOwner;
```

### setLifecycleController


```solidity
function setLifecycleController(address newController) external onlyOwner;
```

### setMigrationCoordinator


```solidity
function setMigrationCoordinator(address newCoordinator) external onlyOwner;
```

### setFeeRecipient


```solidity
function setFeeRecipient(address newFeeRecipient) external onlyOwner;
```

### setFeeModel

Updates the maker and taker fee model within the risk-control ceiling.


```solidity
function setFeeModel(uint256 newMakerFeeBps, uint256 newTakerFeeBps) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMakerFeeBps`|`uint256`|Maker fee in basis points.|
|`newTakerFeeBps`|`uint256`|Taker fee in basis points.|


### setMarketClosed

Opens or closes the signed-order market in response to operational or lifecycle needs.


```solidity
function setMarketClosed(bool closed) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`closed`|`bool`|True to close the market, false to reopen it when permitted.|


### setMigrationMarketClosed


```solidity
function setMigrationMarketClosed(bool closed) external override;
```

### quoteExecution

Quotes settlement notional and fee amounts for a prospective execution.


```solidity
function quoteExecution(MarketTypes.MakerOrder calldata order, uint256 tokenAmount)
    external
    view
    returns (uint256 grossSettlementAmount, uint256 makerFeeAmount, uint256 takerFeeAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`order`|`MarketTypes.MakerOrder`|Maker order to quote against.|
|`tokenAmount`|`uint256`|Token amount to execute.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`grossSettlementAmount`|`uint256`|Settlement notional before fees.|
|`makerFeeAmount`|`uint256`|Fee charged to the maker side.|
|`takerFeeAmount`|`uint256`|Fee charged to the taker side.|


### executeOrder

Executes a maker-taker trade through the order book and settlement router.


```solidity
function executeOrder(
    MarketTypes.MakerOrder calldata order,
    bytes calldata signature,
    uint256 tokenAmount,
    uint256 takerLimitPrice,
    address productRecipient,
    address settlementRecipient
) external nonReentrant returns (bytes32 orderHash, uint256 grossSettlementAmount, uint256 buyerTotalOutflow);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`order`|`MarketTypes.MakerOrder`|Maker order being executed.|
|`signature`|`bytes`|Maker signature over the order.|
|`tokenAmount`|`uint256`|Token amount to trade.|
|`takerLimitPrice`|`uint256`|Taker-side protection price.|
|`productRecipient`|`address`|Recipient of the purchased product tokens.|
|`settlementRecipient`|`address`|Recipient of settlement proceeds when the taker is selling.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`orderHash`|`bytes32`|Hash of the matched order.|
|`grossSettlementAmount`|`uint256`|Settlement notional before fees.|
|`buyerTotalOutflow`|`uint256`|Total settlement-token outflow charged to the buyer.|


### _quoteSettlementAmount


```solidity
function _quoteSettlementAmount(address productTokenAddress, uint256 tokenAmount, uint256 unitPrice)
    internal
    view
    returns (uint256);
```

### _ceilDiv


```solidity
function _ceilDiv(uint256 numerator, uint256 denominator) internal pure returns (uint256);
```

### _hasRole


```solidity
function _hasRole(bytes32 role, address account) internal view returns (bool);
```

### _settleExecution


```solidity
function _settleExecution(
    MarketTypes.MakerOrder calldata order,
    ExecutionContext memory context,
    uint256 tokenAmount,
    uint256 grossSettlementAmount
) internal returns (uint256 buyerTotalOutflow);
```

### _emitOrderMatched


```solidity
function _emitOrderMatched(
    bytes32 orderHash,
    MarketTypes.MakerOrder calldata order,
    address taker,
    uint256 tokenAmount,
    uint256 grossSettlementAmount,
    ExecutionContext memory context
) internal;
```

### _validateExecution


```solidity
function _validateExecution(
    MarketTypes.MakerOrder calldata order,
    uint256 tokenAmount,
    uint256 takerLimitPrice,
    address taker
) internal view;
```

### _buildExecutionContext


```solidity
function _buildExecutionContext(
    MarketTypes.MakerOrder calldata order,
    uint256 grossSettlementAmount,
    uint256 takerLimitPrice,
    address productRecipient,
    address settlementRecipient,
    address taker
) internal view returns (ExecutionContext memory context);
```

### _protocolState


```solidity
function _protocolState() internal view returns (uint8 state);
```

## Events
### MarketAdminUpdated

```solidity
event MarketAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
```

### EmergencyGuardianUpdated

```solidity
event EmergencyGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
```

### RoleManagerUpdated

```solidity
event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
```

### LifecycleControllerUpdated

```solidity
event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
```

### MigrationCoordinatorUpdated

```solidity
event MigrationCoordinatorUpdated(address indexed previousCoordinator, address indexed newCoordinator);
```

### MigrationMarketCloseLockUpdated

```solidity
event MigrationMarketCloseLockUpdated(bool locked);
```

### FeeRecipientUpdated

```solidity
event FeeRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
```

### FeeModelUpdated

```solidity
event FeeModelUpdated(
    uint256 previousMakerFeeBps, uint256 newMakerFeeBps, uint256 previousTakerFeeBps, uint256 newTakerFeeBps
);
```

### MarketStatusUpdated

```solidity
event MarketStatusUpdated(bool marketClosed);
```

### OrderMatched

```solidity
event OrderMatched(
    bytes32 indexed orderHash,
    address indexed maker,
    address indexed taker,
    MarketTypes.Side side,
    uint256 tokenAmount,
    uint256 grossSettlementAmount,
    uint256 makerFeeAmount,
    uint256 takerFeeAmount,
    address productRecipient,
    address settlementRecipient
);
```

## Structs
### ExecutionContext

```solidity
struct ExecutionContext {
    address seller;
    address buyer;
    address productRecipient;
    address settlementRecipient;
    uint256 sellerFeeAmount;
    uint256 buyerFeeAmount;
    uint256 makerFeeAmountForEvent;
    uint256 takerFeeAmountForEvent;
}
```
