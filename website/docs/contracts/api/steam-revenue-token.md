---
title: SteamRevenueToken
description: ERC-20 representation, treasury inventory release, metadata anchoring, and lifecycle-aware transfer controls.
slug: /contracts/api/steam-revenue-token
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Core Product Layer

# SteamRevenueToken
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5a0b67142856c182c2551b118849605a77e0bc3/contracts/SteamRevenueToken.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5a0b67142856c182c2551b118849605a77e0bc3/contracts/SteamRevenueToken.sol)
**Inherits:** `ERC20Base`, `Owned`, `TimelockedGovernance`, `TimelockedRecovery`

**Title:**
Steam Revenue Token

Fixed-supply ERC-20 representation of the SVT product with treasury inventory release,
metadata anchoring, lifecycle-aware transfer controls, and delayed admin recovery actions.

Revenue deposits, claims, and primary-sale pricing live in separate protocol modules.


## State Variables
### DEFAULT_GOVERNANCE_DELAY

```solidity
uint256 public constant DEFAULT_GOVERNANCE_DELAY = 1 days
```


### TREASURY_UPDATE

```solidity
bytes32 private constant TREASURY_UPDATE = keccak256("treasury")
```


### assetReference

```solidity
string public assetReference
```


### contractURI

```solidity
string public contractURI
```


### assetDocumentURI

```solidity
string public assetDocumentURI
```


### policyURI

```solidity
string public policyURI
```


### paused

```solidity
bool public paused
```


### treasury

```solidity
address public treasury
```


### revenueDistributor

```solidity
address public revenueDistributor
```


### pendingRevenueDistributor

```solidity
address public pendingRevenueDistributor
```


### revenueDistributorLocked

```solidity
bool public revenueDistributorLocked
```


### metadataAdmin

```solidity
address public metadataAdmin
```


### treasuryAdmin

```solidity
address public treasuryAdmin
```


### pauseGuardian

```solidity
address public pauseGuardian
```


### roleManager

```solidity
address public roleManager
```


### lifecycleController

```solidity
address public lifecycleController
```


### transferRestrictionsEnabled

```solidity
bool public transferRestrictionsEnabled
```


### pendingTreasuryUpdate

```solidity
PendingAddressUpdate public pendingTreasuryUpdate
```


### MAX_SUPPLY

```solidity
uint256 private immutable MAX_SUPPLY
```


## Functions
### constructor

Deploys the SVT representation layer and mints the full fixed supply to treasury.


```solidity
constructor(
    address initialOwner,
    address treasuryAddress,
    uint256 initialSupply,
    string memory assetReference_,
    string memory contractUri_,
    string memory assetDocumentUri_,
    string memory policyUri_
) ERC20Base("Steam Revenue Token", "SVT", 18) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over module configuration and delayed admin actions.|
|`treasuryAddress`|`address`|Treasury wallet that receives the initial fixed supply.|
|`initialSupply`|`uint256`|Fixed maximum supply minted at deployment.|
|`assetReference_`|`string`|Human-readable identifier for the underlying revenue pool.|
|`contractUri_`|`string`|URI for contract-level metadata.|
|`assetDocumentUri_`|`string`|URI for the product or asset disclosure document.|
|`policyUri_`|`string`|URI for the governing policy disclosure.|


### maxSupply

Returns the immutable maximum supply configured at deployment.


```solidity
function maxSupply() public view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|The fixed supply cap for SVT.|


### setMetadataAdmin


```solidity
function setMetadataAdmin(address newAdmin) external onlyOwner;
```

### setRoleManager


```solidity
function setRoleManager(address newRoleManager) external onlyOwner;
```

### setTransferRestrictionsEnabled

Enables or disables allowlist-based transfer restrictions for SVT transfers.


```solidity
function setTransferRestrictionsEnabled(bool enabled) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`enabled`|`bool`|True to require transfer participants to be eligible or bypass-listed.|


### setTreasuryAdmin


```solidity
function setTreasuryAdmin(address newAdmin) external onlyOwner;
```

### setPauseGuardian


```solidity
function setPauseGuardian(address newGuardian) external onlyOwner;
```

### setLifecycleController


```solidity
function setLifecycleController(address newController) external onlyOwner;
```

### setGovernanceDelay


```solidity
function setGovernanceDelay(uint256 newDelay) external onlyOwner;
```

### proposeRevenueDistributor

Proposes a `RevenueDistributor` instance to become the live distribution module.


```solidity
function proposeRevenueDistributor(address newDistributor) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newDistributor`|`address`|Distributor contract waiting to accept token binding.|


### acceptRevenueDistributor

Accepts token binding from the pending revenue distributor during the pre-live stage.


```solidity
function acceptRevenueDistributor() external;
```

### lockRevenueDistributor

Permanently locks the distributor binding once the intended distributor is in place.


```solidity
function lockRevenueDistributor() external onlyOwner;
```

### notifyRevenueDistributorActivated

Allows the live distributor to auto-lock the binding after activation starts.


```solidity
function notifyRevenueDistributorActivated() external;
```

### pause

Pauses token transfers while keeping mintless fixed-supply state unchanged.


```solidity
function pause() external;
```

### unpause

Restores token transfers after a pause.


```solidity
function unpause() external onlyOwner;
```

### setContractURI

Updates the contract-level metadata URI.


```solidity
function setContractURI(string calldata newContractURI) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newContractURI`|`string`|New URI for the contract metadata package.|


### setAssetDocumentURI

Updates the asset or product disclosure URI.


```solidity
function setAssetDocumentURI(string calldata newAssetDocumentURI) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newAssetDocumentURI`|`string`|New URI for the asset document.|


### setPolicyURI

Updates the protocol policy URI exposed by the token contract.


```solidity
function setPolicyURI(string calldata newPolicyURI) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newPolicyURI`|`string`|New URI for the active policy document.|


### setTreasury

Queues a treasury-address change behind the governance delay.


```solidity
function setTreasury(address newTreasury) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newTreasury`|`address`|Replacement treasury address that will hold unreleased inventory.|


### cancelTreasuryUpdate

Cancels a queued treasury rotation before execution.


```solidity
function cancelTreasuryUpdate() external;
```

### executeTreasuryUpdate

Executes a queued treasury rotation after the previous treasury inventory is migrated out.


```solidity
function executeTreasuryUpdate() external;
```

### releaseTreasuryInventory

Releases a treasury tranche into circulation or another protocol module without minting.


```solidity
function releaseTreasuryInventory(address recipient, uint256 amount, string calldata trancheLabel)
    external
    returns (bool);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`recipient`|`address`|Recipient of the treasury inventory release.|
|`amount`|`uint256`|Token amount to transfer from treasury inventory.|
|`trancheLabel`|`string`|Human-readable label describing the inventory release.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|True when the inventory release succeeds.|


### burn

Burns the caller's SVT balance.


```solidity
function burn(uint256 amount) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Token amount to burn.|


### burnFrom

Burns SVT from another account using the caller's allowance.


```solidity
function burnFrom(address account, uint256 amount) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`account`|`address`|Token holder whose balance will be burned.|
|`amount`|`uint256`|Token amount to burn from `account`.|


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

### _beforeTokenTransfer


```solidity
function _beforeTokenTransfer(address from, address to, uint256) internal view override;
```

### _afterTokenTransfer


```solidity
function _afterTokenTransfer(address from, address to, uint256 amount) internal override;
```

### _requireDistributorPreLive


```solidity
function _requireDistributorPreLive() internal view;
```

### _lockRevenueDistributor


```solidity
function _lockRevenueDistributor(bool automaticLock) internal;
```

### _hasRole


```solidity
function _hasRole(bytes32 role, address account) internal view returns (bool);
```

### _protocolState


```solidity
function _protocolState() internal view returns (uint8 state);
```

### _isTransferParticipantAllowed


```solidity
function _isTransferParticipantAllowed(address account) internal view returns (bool);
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

### TreasuryUpdated

```solidity
event TreasuryUpdated(address indexed previousTreasury, address indexed newTreasury);
```

### TreasuryInventoryReleased

```solidity
event TreasuryInventoryReleased(
    address indexed treasury, address indexed recipient, uint256 amount, string trancheLabel
);
```

### ContractURIUpdated

```solidity
event ContractURIUpdated(string previousURI, string newURI);
```

### AssetDocumentURIUpdated

```solidity
event AssetDocumentURIUpdated(string previousURI, string newURI);
```

### PolicyURIUpdated

```solidity
event PolicyURIUpdated(string previousURI, string newURI);
```

### MetadataAdminUpdated

```solidity
event MetadataAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
```

### TreasuryAdminUpdated

```solidity
event TreasuryAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
```

### PauseGuardianUpdated

```solidity
event PauseGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
```

### RoleManagerUpdated

```solidity
event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
```

### LifecycleControllerUpdated

```solidity
event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
```

### TransferRestrictionsUpdated

```solidity
event TransferRestrictionsUpdated(bool enabled);
```

### RevenueDistributorProposed

```solidity
event RevenueDistributorProposed(
    address indexed currentDistributor,
    address indexed previousPendingDistributor,
    address indexed newPendingDistributor
);
```

### RevenueDistributorUpdated

```solidity
event RevenueDistributorUpdated(address indexed previousDistributor, address indexed newDistributor);
```

### RevenueDistributorLocked

```solidity
event RevenueDistributorLocked(address indexed distributor, bool automaticLock);
```
