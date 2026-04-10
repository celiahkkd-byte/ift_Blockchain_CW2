---
title: CoreTimelock
description: Delayed governance execution for high-risk configuration and ownership actions.
slug: /contracts/api/core-timelock
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Governance and Operations

# CoreTimelock
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/48172d28e69b09bdd1df3e7e13ef1c660ad972ae/contracts/CoreTimelock.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/48172d28e69b09bdd1df3e7e13ef1c660ad972ae/contracts/CoreTimelock.sol)
**Inherits:** `Owned`

**Title:**
Core Timelock

Delayed governance executor for high-risk protocol changes.

Proposal, execution, and cancellation roles can be separated from the owner once bootstrap is complete.


## State Variables
### MINIMUM_DELAY

```solidity
uint256 public constant MINIMUM_DELAY = 1 hours
```


### OPERATION_GRACE_PERIOD

```solidity
uint256 public constant OPERATION_GRACE_PERIOD = 14 days
```


### _EXECUTED_TIMESTAMP

```solidity
uint256 private constant _EXECUTED_TIMESTAMP = 1
```


### minDelay

```solidity
uint256 public minDelay
```


### ownerBypassDisabled

```solidity
bool public ownerBypassDisabled
```


### operationTimestamps

```solidity
mapping(bytes32 => uint256) public operationTimestamps
```


### operationLabels

```solidity
mapping(bytes32 => string) public operationLabels
```


### proposers

```solidity
mapping(address => bool) public proposers
```


### executors

```solidity
mapping(address => bool) public executors
```


### cancellers

```solidity
mapping(address => bool) public cancellers
```


## Functions
### onlyProposer


```solidity
modifier onlyProposer() ;
```

### onlyExecutor


```solidity
modifier onlyExecutor() ;
```

### onlyCanceller


```solidity
modifier onlyCanceller() ;
```

### constructor

Deploys the timelock and optionally seeds proposer, executor, and canceller roles.


```solidity
constructor(
    address initialOwner,
    uint256 initialDelay,
    address initialProposer,
    address initialExecutor,
    address initialCanceller
) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over bootstrap role assignment.|
|`initialDelay`|`uint256`|Minimum execution delay for scheduled operations.|
|`initialProposer`|`address`|Optional proposer role to grant at deployment.|
|`initialExecutor`|`address`|Optional executor role to grant at deployment.|
|`initialCanceller`|`address`|Optional canceller role to grant at deployment.|


### receive


```solidity
receive() external payable;
```

### hashOperation

Hashes a single-call operation into its canonical identifier.


```solidity
function hashOperation(address target, uint256 value, bytes calldata data, bytes32 salt)
    public
    pure
    returns (bytes32 operationId);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`target`|`address`|Target contract to call.|
|`value`|`uint256`|Native token value to send.|
|`data`|`bytes`|Calldata payload to execute.|
|`salt`|`bytes32`|Salt that distinguishes otherwise identical operations.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`operationId`|`bytes32`|Canonical identifier for the operation.|


### hashOperationBatch


```solidity
function hashOperationBatch(
    address[] calldata targets,
    uint256[] calldata values,
    bytes[] calldata data,
    bytes32 salt
) public pure returns (bytes32 operationId);
```

### isOperationPending


```solidity
function isOperationPending(bytes32 operationId) public view returns (bool);
```

### isOperationReady


```solidity
function isOperationReady(bytes32 operationId) public view returns (bool);
```

### isOperationExpired


```solidity
function isOperationExpired(bytes32 operationId) public view returns (bool);
```

### isOperationExecuted


```solidity
function isOperationExecuted(bytes32 operationId) public view returns (bool);
```

### operationState

Returns the interpreted lifecycle state of an operation identifier.


```solidity
function operationState(bytes32 operationId) public view returns (OperationState);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`operationId`|`bytes32`|Operation identifier to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`OperationState`|Current lifecycle state of the operation.|


### operationScheduleInfo


```solidity
function operationScheduleInfo(bytes32 operationId)
    external
    view
    returns (uint256 executeAfter, uint256 expiresAfter, OperationState state_);
```

### schedule

Schedules a single-call operation for later execution.


```solidity
function schedule(address target, uint256 value, bytes calldata data, bytes32 salt)
    external
    onlyProposer
    returns (bytes32 operationId);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`target`|`address`|Target contract to call.|
|`value`|`uint256`|Native token value to send.|
|`data`|`bytes`|Calldata payload to execute.|
|`salt`|`bytes32`|Salt that distinguishes otherwise identical operations.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`operationId`|`bytes32`|Identifier of the scheduled operation.|


### scheduleBatch


```solidity
function scheduleBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
    external
    onlyProposer
    returns (bytes32 operationId);
```

### scheduleWithLabel


```solidity
function scheduleWithLabel(address target, uint256 value, bytes calldata data, bytes32 salt, string calldata label)
    external
    onlyProposer
    returns (bytes32 operationId);
```

### scheduleBatchWithLabel


```solidity
function scheduleBatchWithLabel(
    address[] calldata targets,
    uint256[] calldata values,
    bytes[] calldata data,
    bytes32 salt,
    string calldata label
) external onlyProposer returns (bytes32 operationId);
```

### cancel


```solidity
function cancel(address target, uint256 value, bytes calldata data, bytes32 salt)
    external
    onlyCanceller
    returns (bytes32 operationId);
```

### cancelBatch


```solidity
function cancelBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
    external
    onlyCanceller
    returns (bytes32 operationId);
```

### execute

Executes a ready single-call operation.


```solidity
function execute(address target, uint256 value, bytes calldata data, bytes32 salt)
    external
    payable
    onlyExecutor
    returns (bytes memory result);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`target`|`address`|Target contract to call.|
|`value`|`uint256`|Native token value to send.|
|`data`|`bytes`|Calldata payload to execute.|
|`salt`|`bytes32`|Salt that distinguishes the operation.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`result`|`bytes`|Raw returndata from the executed call.|


### executeBatch

Executes a ready batch operation.


```solidity
function executeBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
    external
    payable
    onlyExecutor
    returns (bytes[] memory results);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`targets`|`address[]`|Target contracts to call.|
|`values`|`uint256[]`|Native token values to send with each call.|
|`data`|`bytes[]`|Calldata payloads to execute.|
|`salt`|`bytes32`|Salt that distinguishes the batch.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`results`|`bytes[]`|Raw returndata for each executed call.|


### disableOwnerBypass

Permanently disables the owner's direct proposer, executor, and canceller bypass.


```solidity
function disableOwnerBypass() external onlyOwner;
```

### updateDelay

Updates the minimum governance delay through a timelocked self-call.


```solidity
function updateDelay(uint256 newDelay) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newDelay`|`uint256`|New minimum delay in seconds.|


### setProposer


```solidity
function setProposer(address account, bool enabled) external onlyOwner;
```

### setExecutor


```solidity
function setExecutor(address account, bool enabled) external onlyOwner;
```

### setCanceller


```solidity
function setCanceller(address account, bool enabled) external onlyOwner;
```

### govUpdateProposer


```solidity
function govUpdateProposer(address account, bool enabled) external;
```

### govUpdateExecutor


```solidity
function govUpdateExecutor(address account, bool enabled) external;
```

### govUpdateCanceller


```solidity
function govUpdateCanceller(address account, bool enabled) external;
```

### _onlyProposer


```solidity
function _onlyProposer() internal view;
```

### _onlyExecutor


```solidity
function _onlyExecutor() internal view;
```

### _onlyCanceller


```solidity
function _onlyCanceller() internal view;
```

### _validateBatchInputs


```solidity
function _validateBatchInputs(address[] calldata targets, uint256[] calldata values, bytes[] calldata data)
    internal
    pure;
```

### _ownerBypassDisabled


```solidity
function _ownerBypassDisabled() internal view returns (bool);
```

## Events
### ProposerUpdated

```solidity
event ProposerUpdated(address indexed account, bool enabled);
```

### ExecutorUpdated

```solidity
event ExecutorUpdated(address indexed account, bool enabled);
```

### CancellerUpdated

```solidity
event CancellerUpdated(address indexed account, bool enabled);
```

### OwnerBypassDisabled

```solidity
event OwnerBypassDisabled();
```

### MinDelayUpdated

```solidity
event MinDelayUpdated(uint256 previousDelay, uint256 newDelay);
```

### OperationScheduled

```solidity
event OperationScheduled(
    bytes32 indexed operationId,
    address indexed target,
    uint256 value,
    bytes data,
    bytes32 indexed salt,
    uint256 executeAfter
);
```

### OperationCancelled

```solidity
event OperationCancelled(bytes32 indexed operationId);
```

### OperationExecuted

```solidity
event OperationExecuted(bytes32 indexed operationId, address indexed target, uint256 value, bytes data);
```

### BatchOperationScheduled

```solidity
event BatchOperationScheduled(
    bytes32 indexed operationId, uint256 operationCount, bytes32 indexed salt, uint256 executeAfter
);
```

### BatchOperationCancelled

```solidity
event BatchOperationCancelled(bytes32 indexed operationId);
```

### BatchOperationExecuted

```solidity
event BatchOperationExecuted(bytes32 indexed operationId, uint256 operationCount);
```

## Enums
### OperationState

```solidity
enum OperationState {
    Unknown,
    Pending,
    Ready,
    Expired,
    Executed
}
```
