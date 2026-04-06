---
title: SecondaryTradingVenue
description: Custodial escrow-based listing venue for secondary trades and explicit venue inventory accounting.
slug: /contracts/api/secondary-trading-venue
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Market Layer

# SecondaryTradingVenue
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/afe558cbad302315e0990b6ba9f89958a650f0c6/contracts/SecondaryTradingVenue.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/afe558cbad302315e0990b6ba9f89958a650f0c6/contracts/SecondaryTradingVenue.sol)
**Inherits:** `Owned`, `ReentrancyGuard`, `TimelockedRecovery`, `ISecondaryTradingVenueMigrationControl`

**Title:**
Secondary Trading Venue

Escrow-based listing venue for secondary SVT transfers settled in an ERC-20 asset.

Listed venue inventory remains explicit on-chain so it can be excluded from holder claims when configured.


## State Variables
### PRODUCT_TOKEN

```solidity
IERC20 private immutable PRODUCT_TOKEN
```


### SETTLEMENT_TOKEN

```solidity
IERC20 private immutable SETTLEMENT_TOKEN
```


### PRODUCT_TOKEN_UNIT

```solidity
uint256 private immutable PRODUCT_TOKEN_UNIT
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


### marketClosed

```solidity
bool public marketClosed
```


### migrationMarketCloseLocked

```solidity
bool public migrationMarketCloseLocked
```


### nextListingId

```solidity
uint256 public nextListingId
```


### activeListingInventory

```solidity
uint256 public activeListingInventory
```


### totalTokenVolume

```solidity
uint256 public totalTokenVolume
```


### totalSettlementVolume

```solidity
uint256 public totalSettlementVolume
```


### _listings

```solidity
mapping(uint256 => Listing) private _listings
```


## Functions
### constructor

Deploys the custodial secondary-market venue for a product and settlement token pair.


```solidity
constructor(address initialOwner, address productTokenAddress, address settlementTokenAddress) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over market controls and recovery actions.|
|`productTokenAddress`|`address`|Product token listed on the venue.|
|`settlementTokenAddress`|`address`|Settlement token used to pay sellers.|


### productToken

Returns the product token listed on the venue.


```solidity
function productToken() public view returns (IERC20);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`IERC20`|The ERC-20 product token instance.|


### settlementToken

Returns the settlement token used to pay sellers.


```solidity
function settlementToken() public view returns (IERC20);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`IERC20`|The ERC-20 settlement token instance.|


### productTokenUnit

Returns the base unit used to convert between whole-token prices and token amounts.


```solidity
function productTokenUnit() public view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Product token unit derived from token decimals.|


### listingState

Returns the stored state for a listing.


```solidity
function listingState(uint256 listingId)
    external
    view
    returns (
        address seller,
        address proceedsRecipient,
        uint256 unitPrice,
        uint256 amountRemaining,
        uint256 expiry,
        bool active
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Listing identifier to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`seller`|`address`|Listing seller.|
|`proceedsRecipient`|`address`|Recipient of settlement-token proceeds.|
|`unitPrice`|`uint256`|Price per whole token unit.|
|`amountRemaining`|`uint256`|Unsold token amount still in escrow.|
|`expiry`|`uint256`|Optional listing expiry timestamp.|
|`active`|`bool`|True when the listing is still active.|


### productTokenBalance


```solidity
function productTokenBalance() public view returns (uint256);
```

### settlementTokenBalance


```solidity
function settlementTokenBalance() public view returns (uint256);
```

### isListingExpired


```solidity
function isListingExpired(uint256 listingId) public view returns (bool);
```

### quotePurchase

Quotes the settlement-token payment required for a listing purchase.


```solidity
function quotePurchase(uint256 listingId, uint256 tokenAmount) public view returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Listing identifier being purchased from.|
|`tokenAmount`|`uint256`|Token amount to purchase.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Settlement-token amount owed for the purchase.|


### setMarketAdmin


```solidity
function setMarketAdmin(address newAdmin) external onlyOwner;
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

### setEmergencyGuardian


```solidity
function setEmergencyGuardian(address newGuardian) external onlyOwner;
```

### setMarketClosed

Opens or closes the venue in response to operational or lifecycle needs.


```solidity
function setMarketClosed(bool closed) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`closed`|`bool`|True to close the venue, false to reopen it when permitted.|


### setMigrationMarketClosed


```solidity
function setMigrationMarketClosed(bool closed) external override;
```

### createListing

Creates a secondary listing by escrowing already issued SVT inventory.


```solidity
function createListing(uint256 tokenAmount, uint256 unitPrice, uint256 expiry, address proceedsRecipient)
    external
    nonReentrant
    returns (uint256 listingId);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`tokenAmount`|`uint256`|Token amount to list for sale.|
|`unitPrice`|`uint256`|Settlement-token price per whole token unit.|
|`expiry`|`uint256`|Optional listing expiry timestamp, or zero for no expiry.|
|`proceedsRecipient`|`address`|Recipient of settlement-token proceeds.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Newly created listing identifier.|


### updateListingPrice

Updates the unit price of an active listing.


```solidity
function updateListingPrice(uint256 listingId, uint256 newUnitPrice) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Listing identifier to update.|
|`newUnitPrice`|`uint256`|Replacement price per whole token unit.|


### updateListingExpiry

Updates the expiry of an active listing.


```solidity
function updateListingExpiry(uint256 listingId, uint256 newExpiry) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Listing identifier to update.|
|`newExpiry`|`uint256`|New expiry timestamp, or zero for no expiry.|


### cancelListing

Cancels an active listing and returns any unsold inventory to the seller.


```solidity
function cancelListing(uint256 listingId) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Listing identifier to cancel.|


### closeExpiredListing

Closes an expired listing and returns unsold inventory to the seller.


```solidity
function closeExpiredListing(uint256 listingId) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Listing identifier to close.|


### purchase

Purchases listed inventory and routes settlement directly to the seller's proceeds recipient.


```solidity
function purchase(uint256 listingId, uint256 tokenAmount, address recipient)
    external
    nonReentrant
    returns (uint256 settlementAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`listingId`|`uint256`|Listing identifier to purchase from.|
|`tokenAmount`|`uint256`|Token amount to purchase.|
|`recipient`|`address`|Recipient of the purchased product tokens.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`settlementAmount`|`uint256`|Settlement-token amount paid to the seller's proceeds recipient.|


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

### recoverUntrackedProductInventory

Recovers product inventory held by the venue that is not tied to active listings.


```solidity
function recoverUntrackedProductInventory(address recipient, uint256 amount) external onlyOwner nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`recipient`|`address`|Recipient of the recovered inventory.|
|`amount`|`uint256`|Untracked inventory amount to recover.|


### _ceilDiv


```solidity
function _ceilDiv(uint256 left, uint256 right) internal pure returns (uint256);
```

### _closeListing


```solidity
function _closeListing(Listing storage listing) internal returns (uint256 unsoldAmount);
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

### MarketStatusUpdated

```solidity
event MarketStatusUpdated(bool marketClosed);
```

### ListingCreated

```solidity
event ListingCreated(
    uint256 indexed listingId,
    address indexed seller,
    address indexed proceedsRecipient,
    uint256 tokenAmount,
    uint256 unitPrice,
    uint256 expiry
);
```

### ListingPriceUpdated

```solidity
event ListingPriceUpdated(uint256 indexed listingId, uint256 previousUnitPrice, uint256 newUnitPrice);
```

### ListingExpiryUpdated

```solidity
event ListingExpiryUpdated(uint256 indexed listingId, uint256 previousExpiry, uint256 newExpiry);
```

### ListingCancelled

```solidity
event ListingCancelled(uint256 indexed listingId, address indexed seller, uint256 unsoldAmount);
```

### ListingExpired

```solidity
event ListingExpired(
    uint256 indexed listingId, address indexed caller, address indexed seller, uint256 unsoldAmount
);
```

### ListingPurchased

```solidity
event ListingPurchased(
    uint256 indexed listingId,
    address indexed buyer,
    address indexed recipient,
    uint256 tokenAmount,
    uint256 settlementAmount
);
```

### UntrackedProductInventoryRecovered

```solidity
event UntrackedProductInventoryRecovered(address indexed recipient, uint256 amount);
```

## Structs
### Listing

```solidity
struct Listing {
    address seller;
    address proceedsRecipient;
    uint256 unitPrice;
    uint256 amountRemaining;
    uint256 expiry;
    bool active;
}
```
