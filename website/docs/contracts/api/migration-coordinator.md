---
title: MigrationCoordinator
description: Module deprecation, successor activation, cut-off signalling, and migration freeze coordination.
slug: /contracts/api/migration-coordinator
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Governance and Operations

# MigrationCoordinator
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/afe558cbad302315e0990b6ba9f89958a650f0c6/contracts/MigrationCoordinator.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/afe558cbad302315e0990b6ba9f89958a650f0c6/contracts/MigrationCoordinator.sol)
**Inherits:** `Owned`

**Title:**
Migration Coordinator

Coordinates successor activation, cut-off signalling, and ingress-freeze policy across replaceable protocol modules.


## State Variables
### MODULE_TOKEN

```solidity
bytes32 public constant MODULE_TOKEN = keccak256("TOKEN")
```


### MODULE_PRIMARY_ISSUANCE

```solidity
bytes32 public constant MODULE_PRIMARY_ISSUANCE = keccak256("PRIMARY_ISSUANCE")
```


### MODULE_REVENUE_DISTRIBUTOR

```solidity
bytes32 public constant MODULE_REVENUE_DISTRIBUTOR = keccak256("REVENUE_DISTRIBUTOR")
```


### MODULE_BUYBACK_VAULT

```solidity
bytes32 public constant MODULE_BUYBACK_VAULT = keccak256("BUYBACK_VAULT")
```


### MODULE_SECONDARY_VENUE

```solidity
bytes32 public constant MODULE_SECONDARY_VENUE = keccak256("SECONDARY_VENUE")
```


### MODULE_MATCHING_ENGINE

```solidity
bytes32 public constant MODULE_MATCHING_ENGINE = keccak256("MATCHING_ENGINE")
```


### MODULE_EMERGENCY_CONTROLLER

```solidity
bytes32 public constant MODULE_EMERGENCY_CONTROLLER = keccak256("EMERGENCY_CONTROLLER")
```


### _moduleRecords

```solidity
mapping(address => ModuleRecord) private _moduleRecords
```


### migrationFinalized

```solidity
mapping(address => bool) public migrationFinalized
```


### _migrationCompletionUris

```solidity
mapping(address => string) private _migrationCompletionUris
```


### activeModuleByType

```solidity
mapping(bytes32 => address) public activeModuleByType
```


## Functions
### constructor

Deploys the migration coordinator.


```solidity
constructor(address initialOwner) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over module registration and migration policy.|


### registerModule

Registers a module and optionally marks it as the active implementation for its type.


```solidity
function registerModule(bytes32 moduleType, address module, bool setActive) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`moduleType`|`bytes32`|Module-type identifier.|
|`module`|`address`|Module address to register.|
|`setActive`|`bool`|True to set the module as the active module for its type.|


### setActiveModule

Updates the active module for a given module type.


```solidity
function setActiveModule(bytes32 moduleType, address module) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`moduleType`|`bytes32`|Module-type identifier.|
|`module`|`address`|Registered module to set active.|


### deprecateModule

Marks a module as deprecated and records its successor and cut-off details.


```solidity
function deprecateModule(address module, address successor, uint256 cutOffTime, string calldata migrationURI)
    external
    onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`module`|`address`|Legacy module being deprecated.|
|`successor`|`address`|Successor module, or zero address if not yet assigned.|
|`cutOffTime`|`uint256`|Timestamp after which the legacy module should be treated as cut off.|
|`migrationURI`|`string`|URI to the migration notice or plan.|


### moduleState


```solidity
function moduleState(address module)
    external
    view
    returns (
        bytes32 moduleType,
        bool registered,
        bool deprecated,
        address successor,
        uint256 cutOffTime,
        string memory migrationURI
    );
```

### activeModuleState


```solidity
function activeModuleState(bytes32 moduleType)
    external
    view
    returns (
        address activeModule,
        bool registered,
        bool deprecated,
        address successor,
        uint256 cutOffTime,
        string memory migrationURI
    );
```

### migrationCompletionState


```solidity
function migrationCompletionState(address legacyModule)
    external
    view
    returns (bool finalized, string memory completionURI);
```

### moduleLifecycleState

Returns the interpreted lifecycle state for a module address.


```solidity
function moduleLifecycleState(address module) public view returns (ModuleLifecycleState);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`module`|`address`|Module address to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`ModuleLifecycleState`|Lifecycle state of the module inside migration coordination.|


### moduleLifecycleFacts


```solidity
function moduleLifecycleFacts(address module)
    external
    view
    returns (
        bytes32 moduleType,
        ModuleLifecycleState lifecycleState,
        bool isActive,
        bool deprecated,
        bool cutOffReached,
        bool successorActive,
        bool finalized,
        address successor,
        uint256 cutOffTime,
        string memory migrationURI,
        string memory completionURI
    );
```

### moduleOperationPolicy

Returns the operational routing posture for a module under the current migration state.


```solidity
function moduleOperationPolicy(address module)
    external
    view
    returns (
        bytes32 moduleType,
        ModuleLifecycleState lifecycleState,
        ModuleOperationMode operationMode,
        bool shouldRouteNewWritesHere,
        bool shouldRouteWritesToSuccessor,
        bool treatAsHistoricalOnly,
        bool contractAcceptsEconomicIngress,
        bool contractAllowsResidualUserExit,
        bool cutOffReached,
        bool successorActive,
        bool migrationGuardMismatch
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`module`|`address`|Module address to inspect.|


### setRevenueDistributorMigrationFreeze


```solidity
function setRevenueDistributorMigrationFreeze(address module, bool depositsFrozen, bool claimsFrozen)
    external
    onlyOwner;
```

### setBuybackVaultMigrationFreeze


```solidity
function setBuybackVaultMigrationFreeze(address module, bool fundingFrozen, bool redemptionFrozen)
    external
    onlyOwner;
```

### setPrimaryIssuanceMigrationStatus


```solidity
function setPrimaryIssuanceMigrationStatus(address module, bool closed) external onlyOwner;
```

### setSecondaryVenueMigrationStatus


```solidity
function setSecondaryVenueMigrationStatus(address module, bool closed) external onlyOwner;
```

### setMatchingEngineMigrationStatus


```solidity
function setMatchingEngineMigrationStatus(address module, bool closed) external onlyOwner;
```

### finalizeMigration

Finalises a legacy module migration after successor activation and ingress closure.


```solidity
function finalizeMigration(address legacyModule, string calldata completionURI) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`legacyModule`|`address`|Deprecated module being finalized.|
|`completionURI`|`string`|URI to the migration completion or reconciliation artifact.|


### _setActiveModule


```solidity
function _setActiveModule(bytes32 moduleType, address module) internal;
```

### _operationModeForLifecycle


```solidity
function _operationModeForLifecycle(ModuleLifecycleState lifecycleState)
    internal
    pure
    returns (ModuleOperationMode);
```

### _moduleCallSurface


```solidity
function _moduleCallSurface(address module, bytes32 moduleType)
    internal
    view
    returns (bool contractAcceptsEconomicIngress, bool contractAllowsResidualUserExit);
```

### _expectsIngressClosed


```solidity
function _expectsIngressClosed(ModuleOperationMode operationMode) internal pure returns (bool);
```

### _requireRegisteredModuleType


```solidity
function _requireRegisteredModuleType(address module, bytes32 expectedType) internal view;
```

## Events
### ModuleRegistered

```solidity
event ModuleRegistered(bytes32 indexed moduleType, address indexed module, bool setActive);
```

### ActiveModuleUpdated

```solidity
event ActiveModuleUpdated(bytes32 indexed moduleType, address indexed previousModule, address indexed newModule);
```

### ModuleDeprecated

```solidity
event ModuleDeprecated(
    address indexed module,
    bytes32 indexed moduleType,
    address indexed successor,
    uint256 cutOffTime,
    string migrationURI
);
```

### RevenueDistributorMigrationFreezeUpdated

```solidity
event RevenueDistributorMigrationFreezeUpdated(address indexed module, bool depositsFrozen, bool claimsFrozen);
```

### BuybackVaultMigrationFreezeUpdated

```solidity
event BuybackVaultMigrationFreezeUpdated(address indexed module, bool fundingFrozen, bool redemptionFrozen);
```

### PrimaryIssuanceMigrationStatusUpdated

```solidity
event PrimaryIssuanceMigrationStatusUpdated(address indexed module, bool closed);
```

### SecondaryVenueMigrationStatusUpdated

```solidity
event SecondaryVenueMigrationStatusUpdated(address indexed module, bool closed);
```

### MatchingEngineMigrationStatusUpdated

```solidity
event MatchingEngineMigrationStatusUpdated(address indexed module, bool closed);
```

### ModuleMigrationFinalized

```solidity
event ModuleMigrationFinalized(
    address indexed legacyModule, bytes32 indexed moduleType, address indexed successor, string completionURI
);
```

## Structs
### ModuleRecord

```solidity
struct ModuleRecord {
    bytes32 moduleType;
    bool registered;
    bool deprecated;
    address successor;
    uint256 cutOffTime;
    string migrationURI;
}
```

## Enums
### ModuleLifecycleState

```solidity
enum ModuleLifecycleState {
    UNREGISTERED,
    REGISTERED_STANDBY,
    ACTIVE,
    DEPRECATED_PRE_CUTOFF,
    DEPRECATED_POST_CUTOFF,
    FINALIZED_LEGACY
}
```

### ModuleOperationMode

```solidity
enum ModuleOperationMode {
    NOT_AVAILABLE,
    LIVE,
    UNWIND_ONLY,
    RECONCILIATION_ONLY,
    HISTORICAL_ONLY
}
```
