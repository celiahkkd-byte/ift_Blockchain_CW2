---
title: PrimaryIssuancePool
description: Primary issuance inventory custody, pricing, purchase flow, and sale-state controls.
slug: /contracts/api/primary-issuance-pool
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Core Product Layer

# PrimaryIssuancePool
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/48172d28e69b09bdd1df3e7e13ef1c660ad972ae/contracts/PrimaryIssuancePool.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/48172d28e69b09bdd1df3e7e13ef1c660ad972ae/contracts/PrimaryIssuancePool.sol)
**Inherits:** `Owned`, `ReentrancyGuard`, `TimelockedRecovery`, `IPrimaryIssuancePoolMigrationControl`

**Title:**
Primary Issuance Pool

Primary-market inventory and purchase module for selling pre-minted SVT against a settlement token.

The pool distributes already existing treasury inventory and never mints new product tokens.


## State Variables
### SALE_TOKEN

```solidity
IERC20 private immutable SALE_TOKEN
```


### PAYMENT_TOKEN

```solidity
IERC20 private immutable PAYMENT_TOKEN
```


### SALE_TOKEN_UNIT

```solidity
uint256 private immutable SALE_TOKEN_UNIT
```


### proceedsRecipient

```solidity
address public proceedsRecipient
```


### pricePerToken

```solidity
uint256 public pricePerToken
```


### saleClosed

```solidity
bool public saleClosed
```


### migrationSaleCloseLocked

```solidity
bool public migrationSaleCloseLocked
```


### totalPaymentsCollected

```solidity
uint256 public totalPaymentsCollected
```


### totalTokensSold

```solidity
uint256 public totalTokensSold
```


### saleAdmin

```solidity
address public saleAdmin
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


### investorEligibilityEnforced

```solidity
bool public investorEligibilityEnforced
```


## Functions
### constructor

Deploys the primary-sale pool for an existing product token and settlement asset pair.


```solidity
constructor(
    address initialOwner,
    address saleTokenAddress,
    address paymentTokenAddress,
    address initialProceedsRecipient,
    uint256 initialPricePerToken
) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over sale policy and recovery actions.|
|`saleTokenAddress`|`address`|Product token being sold from pool inventory.|
|`paymentTokenAddress`|`address`|Settlement token used to purchase SVT.|
|`initialProceedsRecipient`|`address`|Recipient of collected settlement-token proceeds.|
|`initialPricePerToken`|`uint256`|Initial settlement-token price per whole SVT unit.|


### saleToken

Returns the product token sold by this pool.


```solidity
function saleToken() public view returns (IERC20);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`IERC20`|The ERC-20 sale token instance.|


### paymentToken

Returns the settlement token collected for purchases.


```solidity
function paymentToken() public view returns (IERC20);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`IERC20`|The ERC-20 payment token instance.|


### saleTokenUnit

Returns the token-unit scalar derived from the sale token decimals.


```solidity
function saleTokenUnit() public view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|The base unit used for price and quote calculations.|


### quoteTokens

Quotes how many product tokens a payment amount buys at the current price.


```solidity
function quoteTokens(uint256 paymentAmount) public view returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`paymentAmount`|`uint256`|Settlement-token amount offered by the buyer.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Token amount purchasable at the current price.|


### quotePayment

Quotes the payment needed to purchase an exact product-token amount.


```solidity
function quotePayment(uint256 tokenAmount) public view returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`tokenAmount`|`uint256`|Desired SVT amount.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Settlement-token payment required, rounded up to preserve price discipline.|


### setSaleAdmin


```solidity
function setSaleAdmin(address newAdmin) external onlyOwner;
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

### setInvestorEligibilityEnforced


```solidity
function setInvestorEligibilityEnforced(bool enabled) external;
```

### setEmergencyGuardian


```solidity
function setEmergencyGuardian(address newGuardian) external onlyOwner;
```

### remainingInventory

Returns the unsold pool inventory currently held by the contract.


```solidity
function remainingInventory() external view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Remaining sale inventory.|


### purchase

Purchases as many SVT tokens as a payment amount will buy at the current price.


```solidity
function purchase(uint256 paymentAmount, address recipient) external nonReentrant returns (uint256 tokenAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`paymentAmount`|`uint256`|Settlement-token amount to spend.|
|`recipient`|`address`|Recipient of the purchased SVT.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`tokenAmount`|`uint256`|Product-token amount delivered to the recipient.|


### purchaseExactTokens

Purchases an exact SVT amount by charging the quoted payment amount.


```solidity
function purchaseExactTokens(uint256 tokenAmount, address recipient)
    external
    nonReentrant
    returns (uint256 paymentAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`tokenAmount`|`uint256`|Exact product-token amount requested.|
|`recipient`|`address`|Recipient of the purchased SVT.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`paymentAmount`|`uint256`|Settlement-token amount charged for the purchase.|


### setProceedsRecipient

Updates the wallet that receives primary-sale proceeds.


```solidity
function setProceedsRecipient(address newRecipient) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newRecipient`|`address`|New proceeds recipient.|


### setPricePerToken

Updates the settlement-token price used by the pool.


```solidity
function setPricePerToken(uint256 newPricePerToken) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newPricePerToken`|`uint256`|New price per whole SVT unit.|


### setSaleClosed

Opens or closes the primary sale based on operational or lifecycle needs.


```solidity
function setSaleClosed(bool closed) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`closed`|`bool`|True to close the sale, false to reopen it when permitted.|


### setMigrationSaleClosed

Forces the migration-specific sale-close state used during successor cut-over.


```solidity
function setMigrationSaleClosed(bool closed) external override;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`closed`|`bool`|True to lock the sale closed for migration, false to release the lock when owner-controlled.|


### withdrawUnsoldInventory

Withdraws unsold inventory from the pool.


```solidity
function withdrawUnsoldInventory(address recipient, uint256 amount) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`recipient`|`address`|Recipient of the withdrawn inventory.|
|`amount`|`uint256`|Amount of unsold SVT to withdraw.|


### setRecoveryDelay


```solidity
function setRecoveryDelay(uint256 newDelay) external onlyOwner;
```

### queueUnsupportedTokenRecovery


```solidity
function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external onlyOwner;
```

### cancelUnsupportedTokenRecovery


```solidity
function cancelUnsupportedTokenRecovery() external onlyOwner;
```

### executeUnsupportedTokenRecovery


```solidity
function executeUnsupportedTokenRecovery() external onlyOwner;
```

### _processPurchase


```solidity
function _processPurchase(address buyer, address recipient, uint256 paymentAmount, uint256 tokenAmount) internal;
```

### _ceilDiv


```solidity
function _ceilDiv(uint256 left, uint256 right) internal pure returns (uint256);
```

### _hasRole


```solidity
function _hasRole(bytes32 role, address account) internal view returns (bool);
```

### _isEligibleInvestor


```solidity
function _isEligibleInvestor(address account) internal view returns (bool);
```

### _protocolState


```solidity
function _protocolState() internal view returns (uint8 state);
```

## Events
### ProceedsRecipientUpdated

```solidity
event ProceedsRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
```

### PriceUpdated

```solidity
event PriceUpdated(uint256 previousPrice, uint256 newPrice);
```

### SaleStatusUpdated

```solidity
event SaleStatusUpdated(bool saleClosed);
```

### SaleAdminUpdated

```solidity
event SaleAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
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

### MigrationSaleCloseLockUpdated

```solidity
event MigrationSaleCloseLockUpdated(bool locked);
```

### InvestorEligibilityEnforcementUpdated

```solidity
event InvestorEligibilityEnforcementUpdated(bool enabled);
```

### TokensPurchased

```solidity
event TokensPurchased(address indexed buyer, address indexed recipient, uint256 paymentAmount, uint256 tokenAmount);
```

### UnsoldInventoryWithdrawn

```solidity
event UnsoldInventoryWithdrawn(address indexed recipient, uint256 amount);
```
