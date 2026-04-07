---
title: SettlementRouter
description: Non-custodial token and settlement transfers for matched signed-order executions.
slug: /contracts/api/settlement-router
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Market Layer

# SettlementRouter
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5a0b67142856c182c2551b118849605a77e0bc3/contracts/SettlementRouter.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5a0b67142856c182c2551b118849605a77e0bc3/contracts/SettlementRouter.sol)
**Inherits:** `Owned`, `ReentrancyGuard`

**Title:**
Settlement Router

Non-custodial settlement router for matched signed-order trades.

The router only moves tokens during matching-engine execution and rejects balance-delta mismatches.


## State Variables
### matchingEngine

```solidity
address public matchingEngine
```


## Functions
### onlyMatchingEngine


```solidity
modifier onlyMatchingEngine() ;
```

### constructor

Deploys the settlement router.


```solidity
constructor(address initialOwner) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over the matching-engine binding.|


### setMatchingEngine

Sets the matching engine allowed to route settlements through this contract.


```solidity
function setMatchingEngine(address newMatchingEngine) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMatchingEngine`|`address`|Matching engine contract, or zero address to clear it.|


### settleMatchedOrder

Settles a matched trade by moving product tokens, seller proceeds, and fees.


```solidity
function settleMatchedOrder(SettlementInstruction calldata instruction)
    external
    onlyMatchingEngine
    nonReentrant
    returns (uint256 sellerNetProceeds, uint256 buyerTotalOutflow);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`instruction`|`SettlementInstruction`|Full settlement instruction prepared by the matching engine.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`sellerNetProceeds`|`uint256`|Settlement-token amount delivered to the seller side.|
|`buyerTotalOutflow`|`uint256`|Total settlement-token amount charged to the buyer side.|


### _transferExactFrom


```solidity
function _transferExactFrom(
    IERC20 token,
    address sender,
    address recipient,
    uint256 amount,
    string memory errorMessage
) internal;
```

### _onlyMatchingEngine


```solidity
function _onlyMatchingEngine() internal view;
```

## Events
### MatchingEngineUpdated

```solidity
event MatchingEngineUpdated(address indexed previousEngine, address indexed newEngine);
```

### TradeSettled

```solidity
event TradeSettled(
    address indexed seller,
    address indexed buyer,
    address indexed productRecipient,
    address settlementRecipient,
    uint256 tokenAmount,
    uint256 grossSettlementAmount,
    uint256 sellerFeeAmount,
    uint256 buyerFeeAmount
);
```

## Structs
### SettlementInstruction

```solidity
struct SettlementInstruction {
    address productTokenAddress;
    address settlementTokenAddress;
    address seller;
    address buyer;
    address productRecipient;
    address settlementRecipient;
    address feeRecipient;
    uint256 tokenAmount;
    uint256 grossSettlementAmount;
    uint256 sellerFeeAmount;
    uint256 buyerFeeAmount;
}
```
