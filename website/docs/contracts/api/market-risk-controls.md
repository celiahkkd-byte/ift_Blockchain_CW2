---
title: MarketRiskControls
description: Settlement-asset allowlist, invalid order-class policy, fee ceilings, and market halts.
slug: /contracts/api/market-risk-controls
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Market Layer

# MarketRiskControls
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/MarketRiskControls.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/MarketRiskControls.sol)
**Inherits:** `Owned`

**Title:**
Market Risk Controls

Policy module for the non-custodial market stack covering settlement assets, fee ceilings, and halts.


## State Variables
### BPS_SCALE

```solidity
uint256 public constant BPS_SCALE = 10_000
```


### riskAdmin

```solidity
address public riskAdmin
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


### tradingHalted

```solidity
bool public tradingHalted
```


### maxProtocolFeeBps

```solidity
uint256 public maxProtocolFeeBps
```


### marketPolicyURI

```solidity
string public marketPolicyURI
```


### settlementAssetAllowed

```solidity
mapping(address => bool) public settlementAssetAllowed
```


### invalidOrderClass

```solidity
mapping(bytes32 => bool) public invalidOrderClass
```


## Functions
### constructor

Deploys the market-risk policy module.


```solidity
constructor(address initialOwner, address initialSettlementAsset, string memory marketPolicyUri_)
    Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over market policy.|
|`initialSettlementAsset`|`address`|Optional settlement asset to allow from deployment.|
|`marketPolicyUri_`|`string`|URI to the published market policy disclosure.|


### setRiskAdmin


```solidity
function setRiskAdmin(address newAdmin) external onlyOwner;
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

### setTradingHalted

Halts or restores signed-order execution.


```solidity
function setTradingHalted(bool halted) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`halted`|`bool`|True to halt trading, false to restore trading when permitted.|


### setSettlementAssetAllowed

Allows or disallows a settlement asset for signed-order execution.


```solidity
function setSettlementAssetAllowed(address settlementAsset, bool allowed) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`settlementAsset`|`address`|Settlement asset to update.|
|`allowed`|`bool`|True when the asset should be executable in the market stack.|


### setInvalidOrderClass

Marks an order class as valid or invalid for execution.


```solidity
function setInvalidOrderClass(bytes32 orderClass, bool invalidated) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`orderClass`|`bytes32`|Order-class identifier to update.|
|`invalidated`|`bool`|True when orders in this class should not execute.|


### setMaxProtocolFeeBps

Updates the global fee ceiling for protocol-level market fees.


```solidity
function setMaxProtocolFeeBps(uint256 newMaxFeeBps) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMaxFeeBps`|`uint256`|New maximum fee in basis points.|


### setMarketPolicyURI

Updates the URI that publishes the active market policy.


```solidity
function setMarketPolicyURI(string calldata newMarketPolicyURI) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMarketPolicyURI`|`string`|New URI for the market policy document.|


### _hasRole


```solidity
function _hasRole(bytes32 role, address account) internal view returns (bool);
```

## Events
### RiskAdminUpdated

```solidity
event RiskAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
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

### TradingHaltUpdated

```solidity
event TradingHaltUpdated(bool halted);
```

### SettlementAssetPolicyUpdated

```solidity
event SettlementAssetPolicyUpdated(address indexed settlementAsset, bool allowed);
```

### InvalidOrderClassUpdated

```solidity
event InvalidOrderClassUpdated(bytes32 indexed orderClass, bool invalidated);
```

### MaxProtocolFeeBpsUpdated

```solidity
event MaxProtocolFeeBpsUpdated(uint256 previousMaxFeeBps, uint256 newMaxFeeBps);
```

### MarketPolicyURIUpdated

```solidity
event MarketPolicyURIUpdated(string previousURI, string newURI);
```
