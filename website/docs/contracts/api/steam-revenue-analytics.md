---
title: SteamRevenueAnalytics
description: Read-only analytics layer for inventory, reserve coverage, policy posture, and lifecycle inspection.
slug: /contracts/api/steam-revenue-analytics
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Governance and Operations

# SteamRevenueAnalytics
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5eadc81da59917cf025fa3c70a026882b1eb0ac/contracts/analytics/SteamRevenueAnalytics.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5eadc81da59917cf025fa3c70a026882b1eb0ac/contracts/analytics/SteamRevenueAnalytics.sol)
**Title:**
Steam Revenue Analytics

Read-only inspection helper for inventory, reserves, policy, and lifecycle-adjacent state.


## State Variables
### BPS_SCALE

```solidity
uint256 public constant BPS_SCALE = 10_000
```


### TOKEN

```solidity
SteamRevenueToken private immutable TOKEN
```


### PRIMARY_SALE_POOL

```solidity
PrimaryIssuancePool private immutable PRIMARY_SALE_POOL
```


### REVENUE_DISTRIBUTOR

```solidity
RevenueDistributor private immutable REVENUE_DISTRIBUTOR
```


### BUYBACK_VAULT

```solidity
BuybackVault private immutable BUYBACK_VAULT
```


## Functions
### constructor

Deploys the analytics helper against an existing product stack.


```solidity
constructor(
    address tokenAddress,
    address primarySalePoolAddress,
    address revenueDistributorAddress,
    address buybackVaultAddress
) ;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`tokenAddress`|`address`|Product token address.|
|`primarySalePoolAddress`|`address`|Primary issuance pool address.|
|`revenueDistributorAddress`|`address`|Revenue distributor address.|
|`buybackVaultAddress`|`address`|Buyback vault address.|


### token


```solidity
function token() external view returns (SteamRevenueToken);
```

### primarySalePool


```solidity
function primarySalePool() external view returns (PrimaryIssuancePool);
```

### revenueDistributor


```solidity
function revenueDistributor() external view returns (RevenueDistributor);
```

### buybackVault


```solidity
function buybackVault() external view returns (BuybackVault);
```

### treasuryInventory


```solidity
function treasuryInventory() public view returns (uint256);
```

### salePoolInventory


```solidity
function salePoolInventory() public view returns (uint256);
```

### circulatingSupply


```solidity
function circulatingSupply() public view returns (uint256);
```

### burnedSupply


```solidity
function burnedSupply() public view returns (uint256);
```

### claimLiquidityShortfall


```solidity
function claimLiquidityShortfall() public view returns (uint256);
```

### claimLiquidityCoverageBps


```solidity
function claimLiquidityCoverageBps() public view returns (uint256);
```

### buybackReserveShortfall


```solidity
function buybackReserveShortfall() public view returns (uint256);
```

### buybackLiquidityCoverageBps


```solidity
function buybackLiquidityCoverageBps() public view returns (uint256);
```

### inventoryState

Returns the current token inventory breakdown.


```solidity
function inventoryState()
    external
    view
    returns (
        uint256 totalSupply_,
        uint256 maxSupply_,
        uint256 burnedSupply_,
        uint256 treasuryInventory_,
        uint256 salePoolInventory_,
        uint256 circulatingSupply_
    );
```

### revenueState

Returns the current ordinary revenue accounting state.


```solidity
function revenueState()
    external
    view
    returns (
        uint256 totalRevenueDeposited_,
        uint256 totalRevenueClaimed_,
        uint256 totalClaimableRevenue_,
        uint256 payoutTokenAvailableForClaims_,
        uint256 eligibleSupply_,
        uint256 excludedVenueInventory_,
        uint256 claimLiquidityCoverageBps_,
        uint256 claimLiquidityShortfall_
    );
```

### buybackState

Returns the current buyback reserve and window state.


```solidity
function buybackState()
    external
    view
    returns (
        bool buybackActive_,
        bool buybackWindowOpen_,
        uint256 buybackPricePerToken_,
        uint256 buybackReserveBalance_,
        uint256 actualSettlementTokenBalance_,
        uint256 minimumBuybackNoticePeriod_,
        uint256 buybackLiquidityCoverageBps_,
        uint256 buybackReserveShortfall_
    );
```

### policyState

Returns the currently published disclosure URIs and revenue-policy state.


```solidity
function policyState()
    external
    view
    returns (
        string memory contractUri_,
        string memory assetDocumentUri_,
        string memory policyUri_,
        uint256 holderRevenueShareBps_,
        address residualRevenueRecipient_,
        address revenueOperator_
    );
```

### poolState

Returns primary-sale configuration and throughput state.


```solidity
function poolState()
    external
    view
    returns (
        address proceedsRecipient_,
        uint256 pricePerToken_,
        bool saleClosed_,
        uint256 totalPaymentsCollected_,
        uint256 totalTokensSold_,
        uint256 remainingInventory_
    );
```

### operationalState

Returns pause flags, distribution counters, treasury pointers, and settlement-token addresses.


```solidity
function operationalState()
    external
    view
    returns (
        bool tokenPaused_,
        bool distributorPaused_,
        bool buybackPaused_,
        uint256 distributionCount_,
        uint256 snapshotCount_,
        address treasury_,
        address distributor_,
        address settlementTokenForClaims_,
        address settlementTokenForBuyback_
    );
```

### governanceState

Returns the currently assigned operational and guardian roles across the core modules.


```solidity
function governanceState()
    external
    view
    returns (
        address metadataAdmin_,
        address treasuryAdmin_,
        address tokenPauseGuardian_,
        address saleAdmin_,
        address saleGuardian_,
        address distributionAdmin_,
        address venueRegistryAdmin_,
        address revenueOperator_,
        address distributorGuardian_,
        address buybackAdmin_,
        address reserveManager_,
        address buybackGuardian_
    );
```

### recoveryPolicyState

Returns the configured unsupported-token recovery delays across the core modules.


```solidity
function recoveryPolicyState()
    external
    view
    returns (
        uint256 tokenRecoveryDelay_,
        uint256 saleRecoveryDelay_,
        uint256 distributorRecoveryDelay_,
        uint256 buybackRecoveryDelay_
    );
```

### governanceDelayState

Returns the active governance-delay values across the core governed modules.


```solidity
function governanceDelayState()
    external
    view
    returns (uint256 tokenGovernanceDelay_, uint256 distributorGovernanceDelay_, uint256 buybackGovernanceDelay_);
```

### _coverageBps


```solidity
function _coverageBps(uint256 availableAmount, uint256 targetAmount) internal pure returns (uint256);
```
