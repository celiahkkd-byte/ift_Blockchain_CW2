---
title: RoleManager
description: Central role registry for admins, guardians, operators, allowlist users, and emergency delegates.
slug: /contracts/api/role-manager
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Governance and Operations

# RoleManager
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5eadc81da59917cf025fa3c70a026882b1eb0ac/contracts/RoleManager.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5eadc81da59917cf025fa3c70a026882b1eb0ac/contracts/RoleManager.sol)
**Inherits:** `Owned`

**Title:**
Role Manager

Central role registry for operational, compliance, guardian, and allowlist roles across the protocol.


## State Variables
### _roles

```solidity
mapping(bytes32 => mapping(address => bool)) private _roles
```


## Functions
### constructor

Deploys the central role registry.


```solidity
constructor(address initialOwner) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over role assignment.|


### hasRole

Returns whether an account currently holds a role.


```solidity
function hasRole(bytes32 role, address account) external view returns (bool);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`role`|`bytes32`|Role identifier to inspect.|
|`account`|`address`|Account whose membership is being queried.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|True when `account` currently holds `role`.|


### setRole

Grants or revokes a role for one account.


```solidity
function setRole(bytes32 role, address account, bool enabled) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`role`|`bytes32`|Role identifier to update.|
|`account`|`address`|Account whose membership is being updated.|
|`enabled`|`bool`|True to grant the role, false to revoke it.|


### setRoleBatch

Grants or revokes a role for a batch of accounts.


```solidity
function setRoleBatch(bytes32 role, address[] calldata accounts, bool enabled) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`role`|`bytes32`|Role identifier to update.|
|`accounts`|`address[]`|Accounts whose membership is being updated.|
|`enabled`|`bool`|True to grant the role, false to revoke it.|


## Events
### RoleUpdated

```solidity
event RoleUpdated(bytes32 indexed role, address indexed account, bool enabled);
```
