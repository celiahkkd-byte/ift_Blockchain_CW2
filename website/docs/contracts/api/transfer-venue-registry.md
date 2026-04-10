---
title: TransferVenueRegistry
description: Venue governance, claim-exclusion policy, settlement-asset approval, and reference AMM configuration.
slug: /contracts/api/transfer-venue-registry
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Market Layer

# TransferVenueRegistry
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/TransferVenueRegistry.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/TransferVenueRegistry.sol)
**Inherits:** `Owned`

**Title:**
Transfer Venue Registry

Registry and policy layer for supported SVT transfer venues and market-access metadata.

The registry can coordinate claim exclusion for venue-held inventory through `RevenueDistributor`.


## State Variables
### BPS_SCALE

```solidity
uint256 public constant BPS_SCALE = 10_000
```


### DEFAULT_AMM_FEE_TIER

```solidity
uint24 public constant DEFAULT_AMM_FEE_TIER = 3_000
```


### DEFAULT_LOWER_BOUND_BPS

```solidity
uint256 public constant DEFAULT_LOWER_BOUND_BPS = 9_500
```


### DEFAULT_UPPER_BOUND_BPS

```solidity
uint256 public constant DEFAULT_UPPER_BOUND_BPS = 30_000
```


### TOKEN

```solidity
SteamRevenueToken private immutable TOKEN
```


### REVENUE_DISTRIBUTOR

```solidity
RevenueDistributor private immutable REVENUE_DISTRIBUTOR
```


### BUYBACK_VAULT

```solidity
BuybackVault private immutable BUYBACK_VAULT
```


### DEFAULT_SETTLEMENT_TOKEN

```solidity
IERC20 private immutable DEFAULT_SETTLEMENT_TOKEN
```


### registryAdmin

```solidity
address public registryAdmin
```


### transferVenuePolicyURI

```solidity
string public transferVenuePolicyURI
```


### _venuePolicies

```solidity
mapping(address => VenuePolicy) private _venuePolicies
```


### settlementAssetAllowed

```solidity
mapping(address => bool) public settlementAssetAllowed
```


## Functions
### constructor

Deploys the transfer-venue registry for an existing product stack.


```solidity
constructor(
    address initialOwner,
    address tokenAddress,
    address revenueDistributorAddress,
    address buybackVaultAddress,
    address settlementTokenAddress,
    string memory transferVenuePolicyUri_
) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over venue policy.|
|`tokenAddress`|`address`|Product token whose venues are being governed.|
|`revenueDistributorAddress`|`address`|Distributor used for claim-exclusion updates.|
|`buybackVaultAddress`|`address`|Buyback vault used for reference AMM configuration.|
|`settlementTokenAddress`|`address`|Default settlement asset for registered venues.|
|`transferVenuePolicyUri_`|`string`|URI to the published transfer-venue policy.|


### productToken

Returns the product token governed by this registry.


```solidity
function productToken() public view returns (SteamRevenueToken);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`SteamRevenueToken`|The SVT token instance.|


### revenueDistributor

Returns the revenue distributor updated when claim-exclusion policy changes.


```solidity
function revenueDistributor() public view returns (RevenueDistributor);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`RevenueDistributor`|The live revenue distributor instance.|


### buybackVault

Returns the buyback vault used for reference pricing hints.


```solidity
function buybackVault() public view returns (BuybackVault);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`BuybackVault`|The live buyback vault instance.|


### defaultSettlementToken

Returns the default settlement asset for registered venues.


```solidity
function defaultSettlementToken() public view returns (IERC20);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`IERC20`|The default settlement token instance.|


### setRegistryAdmin


```solidity
function setRegistryAdmin(address newAdmin) external onlyOwner;
```

### setTransferVenuePolicyURI


```solidity
function setTransferVenuePolicyURI(string calldata newTransferVenuePolicyURI) external;
```

### setSettlementAssetAllowed


```solidity
function setSettlementAssetAllowed(address settlementAsset, bool allowed) external;
```

### registerVenue

Registers or refreshes policy for a supported venue.


```solidity
function registerVenue(
    address venue,
    VenueKind kind,
    bool active,
    bool claimExcluded,
    address settlementAsset,
    uint24 feeTier,
    uint256 lowerPriceBound,
    uint256 upperPriceBound,
    string calldata venuePolicyURI
) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`venue`|`address`|Venue contract address.|
|`kind`|`VenueKind`|Venue kind such as orderbook or AMM.|
|`active`|`bool`|True when the venue should be treated as active.|
|`claimExcluded`|`bool`|True when venue-held inventory should be excluded from claims.|
|`settlementAsset`|`address`|Settlement asset used by the venue.|
|`feeTier`|`uint24`|Fee tier hint for AMM-style venues.|
|`lowerPriceBound`|`uint256`|Lower reference price bound for AMM-style venues.|
|`upperPriceBound`|`uint256`|Upper reference price bound for AMM-style venues.|
|`venuePolicyURI`|`string`|URI to the venue-specific policy artifact.|


### setVenueActive

Activates or deactivates a registered venue.


```solidity
function setVenueActive(address venue, bool active) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`venue`|`address`|Venue address to update.|
|`active`|`bool`|True when the venue should be treated as active.|


### setVenueDeprecated

Deprecates or un-deprecates a registered venue and refreshes its policy URI.


```solidity
function setVenueDeprecated(address venue, bool deprecated, string calldata venuePolicyURI) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`venue`|`address`|Venue address to update.|
|`deprecated`|`bool`|True when the venue should be treated as deprecated.|
|`venuePolicyURI`|`string`|Updated venue policy URI.|


### setVenueClaimExclusion

Toggles whether a registered venue's inventory is excluded from holder claims.


```solidity
function setVenueClaimExclusion(address venue, bool excluded) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`venue`|`address`|Venue address to update.|
|`excluded`|`bool`|True when the venue inventory should be claim-excluded.|


### setVenuePolicyURI


```solidity
function setVenuePolicyURI(address venue, string calldata venuePolicyURI) external;
```

### isVenueTransferEnabled


```solidity
function isVenueTransferEnabled(address venue) external view returns (bool);
```

### venueState

Returns the full stored policy state for a venue.


```solidity
function venueState(address venue)
    external
    view
    returns (
        bool registered,
        bool active,
        bool deprecated,
        bool claimExcluded,
        VenueKind kind,
        address settlementAsset,
        uint24 feeTier,
        uint256 lowerPriceBound,
        uint256 upperPriceBound,
        string memory venuePolicyURI
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`venue`|`address`|Venue address to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`registered`|`bool`|True when the venue has been registered.|
|`active`|`bool`|True when the venue is active.|
|`deprecated`|`bool`|True when the venue has been deprecated.|
|`claimExcluded`|`bool`|True when venue-held inventory is excluded from claims.|
|`kind`|`VenueKind`|Venue kind classification.|
|`settlementAsset`|`address`|Settlement asset used by the venue.|
|`feeTier`|`uint24`|Fee tier hint for AMM-style venues.|
|`lowerPriceBound`|`uint256`|Lower reference price bound.|
|`upperPriceBound`|`uint256`|Upper reference price bound.|
|`venuePolicyURI`|`string`|URI to the venue-specific policy artifact.|


### recommendedAmmConfiguration

Returns a reference AMM configuration anchored to the current buyback floor when available.


```solidity
function recommendedAmmConfiguration()
    external
    view
    returns (
        address settlementAsset,
        uint24 feeTier,
        uint256 referenceBuybackPrice,
        uint256 lowerPriceBound,
        uint256 upperPriceBound
    );
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`settlementAsset`|`address`|Default settlement asset for the suggested venue.|
|`feeTier`|`uint24`|Suggested AMM fee tier.|
|`referenceBuybackPrice`|`uint256`|Current buyback reference price.|
|`lowerPriceBound`|`uint256`|Suggested lower price bound.|
|`upperPriceBound`|`uint256`|Suggested upper price bound.|


## Events
### RegistryAdminUpdated

```solidity
event RegistryAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
```

### TransferVenuePolicyURIUpdated

```solidity
event TransferVenuePolicyURIUpdated(string previousURI, string newURI);
```

### SettlementAssetPolicyUpdated

```solidity
event SettlementAssetPolicyUpdated(address indexed settlementAsset, bool allowed);
```

### VenueRegistered

```solidity
event VenueRegistered(
    address indexed venue,
    VenueKind kind,
    bool active,
    bool claimExcluded,
    address indexed settlementAsset,
    uint24 feeTier,
    uint256 lowerPriceBound,
    uint256 upperPriceBound,
    string venuePolicyURI
);
```

### VenueStatusUpdated

```solidity
event VenueStatusUpdated(address indexed venue, bool active);
```

### VenueDeprecationUpdated

```solidity
event VenueDeprecationUpdated(address indexed venue, bool deprecated, string venuePolicyURI);
```

### VenueClaimExclusionUpdated

```solidity
event VenueClaimExclusionUpdated(address indexed venue, bool excluded);
```

### VenuePolicyURIUpdated

```solidity
event VenuePolicyURIUpdated(address indexed venue, string previousURI, string newURI);
```

## Structs
### VenuePolicy

```solidity
struct VenuePolicy {
    bool registered;
    bool active;
    bool deprecated;
    bool claimExcluded;
    VenueKind kind;
    address settlementAsset;
    uint24 feeTier;
    uint256 lowerPriceBound;
    uint256 upperPriceBound;
    string venuePolicyURI;
}
```

## Enums
### VenueKind

```solidity
enum VenueKind {
    ORDERBOOK,
    AMM,
    OTHER
}
```
