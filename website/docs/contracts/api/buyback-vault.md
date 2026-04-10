---
title: BuybackVault
description: Optional reserve-backed buyback and redemption path with notice windows and migration freezes.
slug: /contracts/api/buyback-vault
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Core Product Layer

# BuybackVault
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/BuybackVault.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/BuybackVault.sol)
**Inherits:** `Owned`, `ReentrancyGuard`, `TimelockedGovernance`, `TimelockedRecovery`, `IBuybackVaultMigrationControl`

**Title:**
Buyback Vault

Optional reserve-backed redemption module for SVT holders.

Buyback liquidity is intentionally kept separate from ordinary revenue-claim liquidity.


## State Variables
### DEFAULT_MINIMUM_BUYBACK_NOTICE_PERIOD

```solidity
uint256 public constant DEFAULT_MINIMUM_BUYBACK_NOTICE_PERIOD = 7 days
```


### DEFAULT_GOVERNANCE_DELAY

```solidity
uint256 public constant DEFAULT_GOVERNANCE_DELAY = 1 days
```


### BUYBACK_PRICE_UPDATE

```solidity
bytes32 private constant BUYBACK_PRICE_UPDATE = keccak256("buybackPricePerToken")
```


### MINIMUM_NOTICE_PERIOD_UPDATE

```solidity
bytes32 private constant MINIMUM_NOTICE_PERIOD_UPDATE = keccak256("minimumBuybackNoticePeriod")
```


### BUYBACK_WINDOW_UPDATE

```solidity
bytes32 private constant BUYBACK_WINDOW_UPDATE = keccak256("buybackWindow")
```


### TOKEN

```solidity
SteamRevenueToken private immutable TOKEN
```


### SETTLEMENT_TOKEN

```solidity
IERC20 private immutable SETTLEMENT_TOKEN
```


### paused

```solidity
bool public paused
```


### buybackPricePerToken

```solidity
uint256 public buybackPricePerToken
```


### buybackReserveBalance

```solidity
uint256 public buybackReserveBalance
```


### buybackActive

```solidity
bool public buybackActive
```


### buybackWindowStart

```solidity
uint256 public buybackWindowStart
```


### buybackWindowEnd

```solidity
uint256 public buybackWindowEnd
```


### minimumBuybackNoticePeriod

```solidity
uint256 public minimumBuybackNoticePeriod
```


### buybackAdmin

```solidity
address public buybackAdmin
```


### reserveManager

```solidity
address public reserveManager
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


### fundingFrozenForMigration

```solidity
bool public fundingFrozenForMigration
```


### redemptionFrozenForMigration

```solidity
bool public redemptionFrozenForMigration
```


### pendingBuybackPriceUpdate

```solidity
PendingUintUpdate public pendingBuybackPriceUpdate
```


### pendingMinimumNoticePeriodUpdate

```solidity
PendingUintUpdate public pendingMinimumNoticePeriodUpdate
```


### pendingBuybackWindowUpdate

```solidity
PendingWindowUpdate public pendingBuybackWindowUpdate
```


### pendingReserveWithdrawalRecipient

```solidity
address public pendingReserveWithdrawalRecipient
```


### pendingReserveWithdrawalAmount

```solidity
uint256 public pendingReserveWithdrawalAmount
```


### pendingReserveWithdrawalExecuteAfter

```solidity
uint256 public pendingReserveWithdrawalExecuteAfter
```


### reserveWithdrawalPending

```solidity
bool public reserveWithdrawalPending
```


## Functions
### constructor

Deploys the buyback vault for an existing product token and settlement asset pair.


```solidity
constructor(address initialOwner, address tokenAddress, address settlementTokenAddress) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over buyback policy and reserve management.|
|`tokenAddress`|`address`|Product token redeemable through the vault.|
|`settlementTokenAddress`|`address`|Settlement token paid out for redemptions.|


### productToken

Returns the product token redeemable through the vault.


```solidity
function productToken() public view returns (SteamRevenueToken);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`SteamRevenueToken`|The SVT token instance.|


### settlementToken

Returns the settlement token used for payouts and reserve accounting.


```solidity
function settlementToken() public view returns (IERC20);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`IERC20`|The settlement token instance.|


### settlementTokenBalance

Returns the actual settlement-token balance held by the vault.


```solidity
function settlementTokenBalance() public view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Current settlement-token balance.|


### setBuybackAdmin


```solidity
function setBuybackAdmin(address newAdmin) external onlyOwner;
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

### setReserveManager


```solidity
function setReserveManager(address newManager) external onlyOwner;
```

### setEmergencyGuardian


```solidity
function setEmergencyGuardian(address newGuardian) external onlyOwner;
```

### setGovernanceDelay


```solidity
function setGovernanceDelay(uint256 newDelay) external onlyOwner;
```

### pause

Pauses reserve funding and redemption actions during an incident.


```solidity
function pause() external;
```

### unpause

Restores buyback operations after a pause.


```solidity
function unpause() external onlyOwner;
```

### setBuybackPricePerToken

Queues a new price for reserve-backed redemption.


```solidity
function setBuybackPricePerToken(uint256 newPricePerToken) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newPricePerToken`|`uint256`|Settlement-token price per whole SVT unit.|


### cancelBuybackPricePerTokenUpdate


```solidity
function cancelBuybackPricePerTokenUpdate() external;
```

### executeBuybackPricePerTokenUpdate


```solidity
function executeBuybackPricePerTokenUpdate() external;
```

### setBuybackActive

Enables or disables reserve-backed redemption.


```solidity
function setBuybackActive(bool active) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`active`|`bool`|True when holders should be allowed to redeem subject to window and reserve checks.|


### setBuybackWindow

Queues a new buyback window behind the governance delay.


```solidity
function setBuybackWindow(uint256 newWindowStart, uint256 newWindowEnd) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newWindowStart`|`uint256`|Opening timestamp of the redemption window.|
|`newWindowEnd`|`uint256`|Closing timestamp of the redemption window.|


### cancelBuybackWindowUpdate


```solidity
function cancelBuybackWindowUpdate() external;
```

### executeBuybackWindowUpdate


```solidity
function executeBuybackWindowUpdate() external;
```

### setMinimumBuybackNoticePeriod

Queues a new minimum notice period required before a buyback window can open.


```solidity
function setMinimumBuybackNoticePeriod(uint256 newNoticePeriod) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newNoticePeriod`|`uint256`|Minimum notice period in seconds.|


### cancelMinimumBuybackNoticePeriodUpdate


```solidity
function cancelMinimumBuybackNoticePeriodUpdate() external;
```

### executeMinimumBuybackNoticePeriodUpdate


```solidity
function executeMinimumBuybackNoticePeriodUpdate() external;
```

### fundBuybackReserve

Funds the buyback reserve with settlement tokens.


```solidity
function fundBuybackReserve(uint256 amount) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Settlement-token amount to add to the reserve ledger.|


### withdrawBuybackReserve

Queues a reserve withdrawal behind the governance delay.


```solidity
function withdrawBuybackReserve(address recipient, uint256 amount) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`recipient`|`address`|Recipient of the reserve withdrawal.|
|`amount`|`uint256`|Reserve amount to withdraw.|


### cancelBuybackReserveWithdrawal


```solidity
function cancelBuybackReserveWithdrawal() external;
```

### executeBuybackReserveWithdrawal

Executes a queued reserve withdrawal once the governance delay has elapsed.


```solidity
function executeBuybackReserveWithdrawal() external nonReentrant;
```

### quoteBuyback

Quotes the settlement-token payout for redeeming a token amount.


```solidity
function quoteBuyback(uint256 tokenAmount) public view returns (uint256 payoutAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`tokenAmount`|`uint256`|Token amount to redeem.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`payoutAmount`|`uint256`|Settlement-token payout at the current buyback price.|


### isBuybackWindowOpen

Reports whether the current block timestamp is inside the active buyback window.


```solidity
function isBuybackWindowOpen() public view returns (bool);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|True when redemption is currently allowed by window timing.|


### redeemToBuyback

Burns SVT from the caller and pays settlement tokens from the reserve.


```solidity
function redeemToBuyback(uint256 tokenAmount) external nonReentrant returns (uint256 payoutAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`tokenAmount`|`uint256`|Token amount to redeem into settlement-token payout.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`payoutAmount`|`uint256`|Settlement-token amount transferred to the caller.|


### setRecoveryDelay


```solidity
function setRecoveryDelay(uint256 newDelay) external onlyOwner;
```

### setMigrationFreeze


```solidity
function setMigrationFreeze(bool fundingFrozen, bool redemptionFrozen) external override;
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

### _tokenUnit


```solidity
function _tokenUnit() internal view returns (uint256);
```

### _requireProposedBuybackWindow


```solidity
function _requireProposedBuybackWindow(uint256 newWindowStart, uint256 newWindowEnd) internal view;
```

### _clearPendingReserveWithdrawal


```solidity
function _clearPendingReserveWithdrawal() internal;
```

### _hasRole


```solidity
function _hasRole(bytes32 role, address account) internal view returns (bool);
```

### _protocolState


```solidity
function _protocolState() internal view returns (uint8 state);
```

## Events
### Paused

```solidity
event Paused(address indexed account);
```

### Unpaused

```solidity
event Unpaused(address indexed account);
```

### BuybackAdminUpdated

```solidity
event BuybackAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
```

### ReserveManagerUpdated

```solidity
event ReserveManagerUpdated(address indexed previousManager, address indexed newManager);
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

### MigrationFreezeUpdated

```solidity
event MigrationFreezeUpdated(bool fundingFrozen, bool redemptionFrozen);
```

### BuybackPriceUpdated

```solidity
event BuybackPriceUpdated(uint256 previousPricePerToken, uint256 newPricePerToken);
```

### BuybackStatusUpdated

```solidity
event BuybackStatusUpdated(bool buybackActive);
```

### BuybackWindowUpdated

```solidity
event BuybackWindowUpdated(
    uint256 previousWindowStart, uint256 previousWindowEnd, uint256 newWindowStart, uint256 newWindowEnd
);
```

### MinimumBuybackNoticePeriodUpdated

```solidity
event MinimumBuybackNoticePeriodUpdated(uint256 previousNoticePeriod, uint256 newNoticePeriod);
```

### BuybackReserveFunded

```solidity
event BuybackReserveFunded(address indexed caller, uint256 amount);
```

### BuybackReserveWithdrawn

```solidity
event BuybackReserveWithdrawn(address indexed recipient, uint256 amount);
```

### TokensRedeemed

```solidity
event TokensRedeemed(address indexed account, uint256 tokenAmount, uint256 payoutAmount);
```

### BuybackReserveWithdrawalQueued

```solidity
event BuybackReserveWithdrawalQueued(address indexed recipient, uint256 amount, uint256 executeAfter);
```

### BuybackReserveWithdrawalCancelled

```solidity
event BuybackReserveWithdrawalCancelled(address indexed recipient, uint256 amount);
```
