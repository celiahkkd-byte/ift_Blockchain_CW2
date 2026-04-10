---
title: SignedOrderBook
description: EIP-712 order hashing, maker signature validation, nonce invalidation, and partial-fill tracking.
slug: /contracts/api/signed-order-book
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Market Layer

# SignedOrderBook
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/SignedOrderBook.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/fca718826d6752f4984dbace86ebc1fc8662b95f/contracts/SignedOrderBook.sol)
**Inherits:** `Owned`

**Title:**
Signed Order Book

EIP-712 order registry for the non-custodial SVT market stack.

Signature validation, nonce invalidation, and cumulative fill tracking are kept separate from settlement execution.


## State Variables
### ORDER_TYPEHASH

```solidity
bytes32 public constant ORDER_TYPEHASH = keccak256(
    "MakerOrder(address maker,address authorizedTaker,address productToken,address settlementToken,uint256 totalTokenAmount,uint256 limitPrice,uint256 minFillAmount,uint256 expiry,uint256 nonce,uint256 maxFeeBps,uint8 side,bytes32 orderClass)"
)
```


### _DOMAIN_TYPEHASH

```solidity
bytes32 private constant _DOMAIN_TYPEHASH =
    keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)")
```


### _NAME_HASH

```solidity
bytes32 private constant _NAME_HASH = keccak256("Steam Revenue Signed Order Book")
```


### _VERSION_HASH

```solidity
bytes32 private constant _VERSION_HASH = keccak256("1")
```


### BPS_SCALE

```solidity
uint256 public constant BPS_SCALE = 10_000
```


### matchingEngine

```solidity
address public matchingEngine
```


### filledTokenAmount

```solidity
mapping(bytes32 => uint256) public filledTokenAmount
```


### cancelledOrders

```solidity
mapping(bytes32 => bool) public cancelledOrders
```


### cancelledNonces

```solidity
mapping(address => mapping(uint256 => bool)) public cancelledNonces
```


### minimumValidNonce

```solidity
mapping(address => uint256) public minimumValidNonce
```


## Functions
### onlyMatchingEngine


```solidity
modifier onlyMatchingEngine() ;
```

### constructor

Deploys the signed-order registry.


```solidity
constructor(address initialOwner) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over the matching-engine binding.|


### setMatchingEngine

Sets the matching engine allowed to consume fills.


```solidity
function setMatchingEngine(address newMatchingEngine) external onlyOwner;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMatchingEngine`|`address`|Matching engine contract, or zero address to clear it.|


### domainSeparator

Returns the current EIP-712 domain separator for order signing.


```solidity
function domainSeparator() public view returns (bytes32);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bytes32`|Current domain separator.|


### hashOrderStruct

Hashes the EIP-712 struct payload for a maker order.


```solidity
function hashOrderStruct(MarketTypes.MakerOrder memory order) public pure returns (bytes32);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`order`|`MarketTypes.MakerOrder`|Maker order to hash.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bytes32`|Struct hash used inside the EIP-712 digest.|


### hashOrder

Computes the full EIP-712 digest for a maker order.


```solidity
function hashOrder(MarketTypes.MakerOrder memory order) public view returns (bytes32 digest);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`order`|`MarketTypes.MakerOrder`|Maker order to hash.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`digest`|`bytes32`|Final EIP-712 digest for signature verification.|


### validateOrder

Validates an order's fields, signature, nonce state, expiry, and remaining fill amount.


```solidity
function validateOrder(MarketTypes.MakerOrder calldata order, bytes calldata signature)
    public
    view
    returns (bytes32 orderHash, uint256 currentFilledAmount, uint256 remainingTokenAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`order`|`MarketTypes.MakerOrder`|Maker order being inspected.|
|`signature`|`bytes`|Maker signature over the EIP-712 order digest.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`orderHash`|`bytes32`|Hash of the validated order.|
|`currentFilledAmount`|`uint256`|Amount already consumed from the order.|
|`remainingTokenAmount`|`uint256`|Amount still available to fill.|


### consumeOrderFill

Consumes a fill amount from a validated order.


```solidity
function consumeOrderFill(MarketTypes.MakerOrder calldata order, bytes calldata signature, uint256 fillAmount)
    external
    onlyMatchingEngine
    returns (bytes32 orderHash, uint256 totalFilledAmount, uint256 remainingAfterFill);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`order`|`MarketTypes.MakerOrder`|Maker order being filled.|
|`signature`|`bytes`|Maker signature over the order digest.|
|`fillAmount`|`uint256`|Token amount to consume from the order.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`orderHash`|`bytes32`|Hash of the filled order.|
|`totalFilledAmount`|`uint256`|Total filled amount after this execution.|
|`remainingAfterFill`|`uint256`|Remaining token amount after this execution.|


### cancelNonce

Cancels a specific nonce for the caller.


```solidity
function cancelNonce(uint256 nonce) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`nonce`|`uint256`|Nonce to cancel.|


### invalidateUpTo

Invalidates all caller nonces below a new minimum.


```solidity
function invalidateUpTo(uint256 newMinimumNonce) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newMinimumNonce`|`uint256`|New floor below which all nonces are invalid.|


### cancelOrder

Cancels a specific order by its canonical order contents.


```solidity
function cancelOrder(MarketTypes.MakerOrder calldata order) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`order`|`MarketTypes.MakerOrder`|Maker order to cancel.|


### _validateStaticFields


```solidity
function _validateStaticFields(MarketTypes.MakerOrder calldata order) internal pure;
```

### _onlyMatchingEngine


```solidity
function _onlyMatchingEngine() internal view;
```

### _domainSeparator


```solidity
function _domainSeparator() internal view returns (bytes32 separator);
```

### _hashOrderStruct


```solidity
function _hashOrderStruct(MarketTypes.MakerOrder memory order) internal pure returns (bytes32 structHash);
```

## Events
### MatchingEngineUpdated

```solidity
event MatchingEngineUpdated(address indexed previousEngine, address indexed newEngine);
```

### MinimumValidNonceUpdated

```solidity
event MinimumValidNonceUpdated(address indexed maker, uint256 previousMinimumNonce, uint256 newMinimumNonce);
```

### NonceCancelled

```solidity
event NonceCancelled(address indexed maker, uint256 indexed nonce);
```

### OrderCancelled

```solidity
event OrderCancelled(bytes32 indexed orderHash, address indexed maker);
```

### OrderFilled

```solidity
event OrderFilled(bytes32 indexed orderHash, address indexed maker, uint256 fillAmount, uint256 totalFilledAmount);
```
