---
title: RevenueDistributor
description: Revenue deposits, formal period obligations, claims accounting, liquidation proceeds, and holder payout logic.
slug: /contracts/api/revenue-distributor
---

> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.

**Module Area:** Core Product Layer

# RevenueDistributor
> Source: [https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5a0b67142856c182c2551b118849605a77e0bc3/contracts/RevenueDistributor.sol](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/b5a0b67142856c182c2551b118849605a77e0bc3/contracts/RevenueDistributor.sol)
**Inherits:** `Owned`, `ReentrancyGuard`, `IRevenueDistributorHook`, `TimelockedGovernance`, `TimelockedRecovery`, `IRevenueDistributorMigrationControl`

**Title:**
Revenue Distributor

Revenue, reporting, claim, and liquidation accounting module for the SVT product lifecycle.

Treasury inventory, sale-pool inventory, and optionally excluded venue inventory do not
participate in holder claims.


## State Variables
### MAGNITUDE

```solidity
uint256 public constant MAGNITUDE = 2 ** 128
```


### BPS_SCALE

```solidity
uint256 public constant BPS_SCALE = 10_000
```


### DEFAULT_GOVERNANCE_DELAY

```solidity
uint256 public constant DEFAULT_GOVERNANCE_DELAY = 1 days
```


### MAX_SIGNED_MAGNITUDE

```solidity
uint256 private constant MAX_SIGNED_MAGNITUDE = type(uint256).max >> 1
```


### MAGNITUDE_INT

```solidity
int256 private constant MAGNITUDE_INT = 2 ** 128
```


### HOLDER_REVENUE_SHARE_UPDATE

```solidity
bytes32 private constant HOLDER_REVENUE_SHARE_UPDATE = keccak256("holderRevenueShareBps")
```


### RESIDUAL_RECIPIENT_UPDATE

```solidity
bytes32 private constant RESIDUAL_RECIPIENT_UPDATE = keccak256("residualRevenueRecipient")
```


### TOKEN

```solidity
SteamRevenueToken private immutable TOKEN
```


### PRIMARY_SALE_POOL

```solidity
PrimaryIssuancePool private immutable PRIMARY_SALE_POOL
```


### SETTLEMENT_TOKEN

```solidity
IERC20 private immutable SETTLEMENT_TOKEN
```


### paused

```solidity
bool public paused
```


### revenueOperator

```solidity
address public revenueOperator
```


### distributionAdmin

```solidity
address public distributionAdmin
```


### venueRegistryAdmin

```solidity
address public venueRegistryAdmin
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


### holderRevenueShareBps

```solidity
uint256 public holderRevenueShareBps
```


### residualRevenueRecipient

```solidity
address public residualRevenueRecipient
```


### excludedVenueInventory

```solidity
uint256 public excludedVenueInventory
```


### depositsFrozenForMigration

```solidity
bool public depositsFrozenForMigration
```


### claimsFrozenForMigration

```solidity
bool public claimsFrozenForMigration
```


### pendingHolderRevenueShareUpdate

```solidity
PendingUintUpdate public pendingHolderRevenueShareUpdate
```


### pendingResidualRevenueRecipientUpdate

```solidity
PendingAddressUpdate public pendingResidualRevenueRecipientUpdate
```


### totalGrossRevenueReported

```solidity
uint256 public totalGrossRevenueReported
```


### totalRevenueDeposited

```solidity
uint256 public totalRevenueDeposited
```


### totalRevenueClaimed

```solidity
uint256 public totalRevenueClaimed
```


### totalResidualRevenueAllocated

```solidity
uint256 public totalResidualRevenueAllocated
```


### magnifiedRevenuePerShare

```solidity
uint256 public magnifiedRevenuePerShare
```


### liquidationActive

```solidity
bool public liquidationActive
```


### protocolClosed

```solidity
bool public protocolClosed
```


### liquidationActivatedAt

```solidity
uint256 public liquidationActivatedAt
```


### protocolClosedAt

```solidity
uint256 public protocolClosedAt
```


### totalLiquidationGrossReported

```solidity
uint256 public totalLiquidationGrossReported
```


### totalLiquidationDeposited

```solidity
uint256 public totalLiquidationDeposited
```


### totalLiquidationClaimed

```solidity
uint256 public totalLiquidationClaimed
```


### totalLiquidationResidualAllocated

```solidity
uint256 public totalLiquidationResidualAllocated
```


### magnifiedLiquidationPerShare

```solidity
uint256 public magnifiedLiquidationPerShare
```


### magnifiedRevenueCorrections

```solidity
mapping(address => int256) public magnifiedRevenueCorrections
```


### magnifiedLiquidationCorrections

```solidity
mapping(address => int256) public magnifiedLiquidationCorrections
```


### withdrawnRevenue

```solidity
mapping(address => uint256) public withdrawnRevenue
```


### withdrawnLiquidationRevenue

```solidity
mapping(address => uint256) public withdrawnLiquidationRevenue
```


### secondaryMarketVenueExcluded

```solidity
mapping(address => bool) public secondaryMarketVenueExcluded
```


### _processedDistributionPeriods

```solidity
mapping(bytes32 => bool) private _processedDistributionPeriods
```


### _periodObligations

```solidity
mapping(bytes32 => PeriodObligation) private _periodObligations
```


### _distributionHistory

```solidity
DistributionRecord[] private _distributionHistory
```


### _distributionSnapshots

```solidity
DistributionSnapshot[] private _distributionSnapshots
```


### _periodObligationKeys

```solidity
bytes32[] private _periodObligationKeys
```


## Functions
### onlyOwnerOrRevenueOperator


```solidity
modifier onlyOwnerOrRevenueOperator() ;
```

### whenNotPaused


```solidity
modifier whenNotPaused() ;
```

### constructor

Deploys the revenue distribution layer for an existing SVT product stack.


```solidity
constructor(
    address initialOwner,
    address tokenAddress,
    address primarySalePoolAddress,
    address settlementTokenAddress,
    address initialRevenueOperator,
    address initialResidualRevenueRecipient
) Owned(initialOwner);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialOwner`|`address`|Owner with authority over distributor policy and delayed admin actions.|
|`tokenAddress`|`address`|SVT token contract whose balances define holder participation.|
|`primarySalePoolAddress`|`address`|Sale pool whose unsold inventory is excluded from claims.|
|`settlementTokenAddress`|`address`|Settlement token used for deposits and payouts.|
|`initialRevenueOperator`|`address`|Operator allowed to file reports and make deposits.|
|`initialResidualRevenueRecipient`|`address`|Recipient of the non-holder portion of gross revenue.|


### productToken

Returns the bound SVT token contract.


```solidity
function productToken() external view returns (SteamRevenueToken);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`SteamRevenueToken`|The live product token instance.|


### primarySalePool

Returns the primary-sale pool whose inventory is excluded from claims.


```solidity
function primarySalePool() external view returns (PrimaryIssuancePool);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`PrimaryIssuancePool`|The primary issuance pool instance.|


### settlementToken

Returns the settlement token used for revenue deposits and holder payouts.


```solidity
function settlementToken() external view returns (IERC20);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`IERC20`|The live settlement token instance.|


### pause

Pauses claim-facing distributor actions during an incident.


```solidity
function pause() external;
```

### unpause

Restores distributor operations after a pause.


```solidity
function unpause() external onlyOwner;
```

### acceptTokenBinding

Accepts token binding after the token contract has proposed this distributor.


```solidity
function acceptTokenBinding() external onlyOwner;
```

### isLiveOperationStarted

Reports whether ordinary live distribution activity has already started.


```solidity
function isLiveOperationStarted() external view returns (bool);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|True when deposits or claims have already occurred.|


### setDistributionAdmin


```solidity
function setDistributionAdmin(address newAdmin) external onlyOwner;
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

### setGovernanceDelay


```solidity
function setGovernanceDelay(uint256 newDelay) external onlyOwner;
```

### setVenueRegistryAdmin


```solidity
function setVenueRegistryAdmin(address newAdmin) external onlyOwner;
```

### setEmergencyGuardian


```solidity
function setEmergencyGuardian(address newGuardian) external onlyOwner;
```

### schedulePeriodObligation

Schedules a formal reporting and deposit obligation for a revenue period.


```solidity
function schedulePeriodObligation(
    string calldata periodLabel,
    uint256 dueAt,
    uint256 minimumDepositAmount,
    bool transferComplianceRequired,
    bool venueComplianceRequired
) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`periodLabel`|`string`|Canonical label identifying the reporting period.|
|`dueAt`|`uint256`|Deadline timestamp for the obligation.|
|`minimumDepositAmount`|`uint256`|Minimum expected deposit for the period.|
|`transferComplianceRequired`|`bool`|Whether transfer-compliance attestation is required.|
|`venueComplianceRequired`|`bool`|Whether venue-compliance attestation is required.|


### filePeriodReport

Files the report metadata and compliance attestations for a scheduled period.


```solidity
function filePeriodReport(
    string calldata periodLabel,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm,
    bool transferComplianceAttested,
    bool venueComplianceAttested
) external onlyOwnerOrRevenueOperator whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`periodLabel`|`string`|Canonical label of the period being reported.|
|`reportUri_`|`string`|URI to the period report or disclosure artifact.|
|`reportHash`|`bytes32`|Hash of the report artifact.|
|`reportHashAlgorithm`|`ReportHashAlgorithm`|Algorithm used to produce `reportHash`.|
|`transferComplianceAttested`|`bool`|True when transfer-compliance obligations were satisfied.|
|`venueComplianceAttested`|`bool`|True when venue-compliance obligations were satisfied.|


### setRevenueOperator

Updates the operator authorised to make revenue deposits and file reports.


```solidity
function setRevenueOperator(address newOperator) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newOperator`|`address`|Replacement revenue operator address.|


### setSecondaryMarketVenueExcluded

Marks or unmarks a venue address as excluded from claimable holder supply.


```solidity
function setSecondaryMarketVenueExcluded(address venue, bool excluded) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`venue`|`address`|Venue address to include or exclude from holder claims.|
|`excluded`|`bool`|True to exclude the venue inventory from claimable supply.|


### setHolderRevenueShareBps


```solidity
function setHolderRevenueShareBps(uint256 newShareBps) external;
```

### cancelHolderRevenueShareBpsUpdate


```solidity
function cancelHolderRevenueShareBpsUpdate() external;
```

### executeHolderRevenueShareBpsUpdate


```solidity
function executeHolderRevenueShareBpsUpdate() external;
```

### setResidualRevenueRecipient


```solidity
function setResidualRevenueRecipient(address newRecipient) external;
```

### cancelResidualRevenueRecipientUpdate


```solidity
function cancelResidualRevenueRecipientUpdate() external;
```

### executeResidualRevenueRecipientUpdate


```solidity
function executeResidualRevenueRecipientUpdate() external;
```

### setMigrationFreeze


```solidity
function setMigrationFreeze(bool freezeDeposits, bool freezeClaims) external override;
```

### claimableSupply

Computes the supply eligible to participate in holder claims.


```solidity
function claimableSupply() public view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Eligible circulating supply after inventory exclusions.|


### withdrawableRevenueOf

Returns the ordinary revenue currently withdrawable by an account.


```solidity
function withdrawableRevenueOf(address account) public view returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`account`|`address`|Account whose claimable revenue is being queried.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Withdrawable ordinary revenue for `account`.|


### accumulativeRevenueOf

Returns the cumulative ordinary revenue allocated to an account.


```solidity
function accumulativeRevenueOf(address account) public view returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`account`|`address`|Account whose lifetime revenue allocation is being queried.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Total ordinary revenue attributed to `account`.|


### unclaimedRevenueBalance


```solidity
function unclaimedRevenueBalance() public view returns (uint256);
```

### accumulativeLiquidationRevenueOf


```solidity
function accumulativeLiquidationRevenueOf(address account) public view returns (uint256);
```

### withdrawableLiquidationRevenueOf


```solidity
function withdrawableLiquidationRevenueOf(address account) public view returns (uint256);
```

### unclaimedLiquidationBalance


```solidity
function unclaimedLiquidationBalance() public view returns (uint256);
```

### periodObligationCount


```solidity
function periodObligationCount() external view returns (uint256);
```

### reportingDefaultCount


```solidity
function reportingDefaultCount() public view returns (uint256 defaults);
```

### periodObligationState

Returns the stored obligation record and current default status for a period.


```solidity
function periodObligationState(string calldata periodLabel)
    external
    view
    returns (PeriodObligation memory obligation, bool inDefault);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`periodLabel`|`string`|Canonical period label to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`obligation`|`PeriodObligation`|Stored obligation record for the period.|
|`inDefault`|`bool`|True when the period is currently in default.|


### settlementTokenBalance


```solidity
function settlementTokenBalance() public view returns (uint256);
```

### payoutTokenAvailableForClaims


```solidity
function payoutTokenAvailableForClaims() public view returns (uint256);
```

### depositRevenue

Deposits revenue directly to holders without a residual split.


```solidity
function depositRevenue(
    uint256 amount,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash
) external onlyOwnerOrRevenueOperator whenNotPaused nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Settlement-token amount to distribute to holders.|
|`periodLabel`|`string`|Canonical period label for the deposit.|
|`distributionMemo`|`string`|Human-readable memo describing the distribution.|
|`reportUri_`|`string`|URI to the associated report artifact.|
|`reportHash`|`bytes32`|Hash of the associated report artifact.|


### depositRevenueWithHashAlgorithm

Deposits revenue directly to holders while explicitly declaring the hash algorithm.


```solidity
function depositRevenueWithHashAlgorithm(
    uint256 amount,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
) public onlyOwnerOrRevenueOperator whenNotPaused nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Settlement-token amount to distribute to holders.|
|`periodLabel`|`string`|Canonical period label for the deposit.|
|`distributionMemo`|`string`|Human-readable memo describing the distribution.|
|`reportUri_`|`string`|URI to the associated report artifact.|
|`reportHash`|`bytes32`|Hash of the associated report artifact.|
|`reportHashAlgorithm`|`ReportHashAlgorithm`|Algorithm used to produce `reportHash`.|


### _depositRevenue


```solidity
function _depositRevenue(
    uint256 amount,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
) internal;
```

### depositGrossRevenue

Deposits gross revenue and splits it between holders and the residual recipient.


```solidity
function depositGrossRevenue(
    uint256 grossAmount,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash
)
    external
    onlyOwnerOrRevenueOperator
    whenNotPaused
    nonReentrant
    returns (uint256 holderAmount, uint256 residualAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`grossAmount`|`uint256`|Total settlement-token amount entering the distributor.|
|`periodLabel`|`string`|Canonical period label for the deposit.|
|`distributionMemo`|`string`|Human-readable memo describing the distribution.|
|`reportUri_`|`string`|URI to the associated report artifact.|
|`reportHash`|`bytes32`|Hash of the associated report artifact.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`holderAmount`|`uint256`|Amount allocated to claimable holders.|
|`residualAmount`|`uint256`|Amount routed to the residual recipient.|


### depositGrossRevenueWithHashAlgorithm

Deposits gross revenue while explicitly declaring the report-hash algorithm.


```solidity
function depositGrossRevenueWithHashAlgorithm(
    uint256 grossAmount,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
)
    public
    onlyOwnerOrRevenueOperator
    whenNotPaused
    nonReentrant
    returns (uint256 holderAmount, uint256 residualAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`grossAmount`|`uint256`|Total settlement-token amount entering the distributor.|
|`periodLabel`|`string`|Canonical period label for the deposit.|
|`distributionMemo`|`string`|Human-readable memo describing the distribution.|
|`reportUri_`|`string`|URI to the associated report artifact.|
|`reportHash`|`bytes32`|Hash of the associated report artifact.|
|`reportHashAlgorithm`|`ReportHashAlgorithm`|Algorithm used to produce `reportHash`.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`holderAmount`|`uint256`|Amount allocated to claimable holders.|
|`residualAmount`|`uint256`|Amount routed to the residual recipient.|


### _depositGrossRevenue


```solidity
function _depositGrossRevenue(
    uint256 grossAmount,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
) internal returns (uint256 holderAmount, uint256 residualAmount);
```

### claimRevenue

Claims ordinary revenue for the caller.


```solidity
function claimRevenue() external whenNotPaused nonReentrant returns (uint256 claimedAmount);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`claimedAmount`|`uint256`|Settlement-token amount transferred to the caller.|


### claimRevenueFor

Claims ordinary revenue for another account while paying that account directly.


```solidity
function claimRevenueFor(address account) external whenNotPaused nonReentrant returns (uint256 claimedAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`account`|`address`|Beneficiary account whose accrued revenue will be claimed.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`claimedAmount`|`uint256`|Settlement-token amount transferred to `account`.|


### activateLiquidation

Switches the distributor into liquidation accounting mode.


```solidity
function activateLiquidation() external;
```

### depositLiquidationProceeds

Deposits liquidation proceeds and allocates the holder share for liquidation claims.


```solidity
function depositLiquidationProceeds(
    uint256 grossAmount,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash
)
    external
    onlyOwnerOrRevenueOperator
    whenNotPaused
    nonReentrant
    returns (uint256 holderAmount, uint256 residualAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`grossAmount`|`uint256`|Total settlement-token proceeds entering liquidation accounting.|
|`periodLabel`|`string`|Canonical period label for the liquidation deposit.|
|`distributionMemo`|`string`|Human-readable memo for the liquidation deposit.|
|`reportUri_`|`string`|URI to the liquidation report or reconciliation artifact.|
|`reportHash`|`bytes32`|Hash of the liquidation report or reconciliation artifact.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`holderAmount`|`uint256`|Amount allocated to liquidation claimants.|
|`residualAmount`|`uint256`|Amount routed to the residual recipient, including rounding dust.|


### claimLiquidationRevenue

Claims liquidation proceeds for the caller.


```solidity
function claimLiquidationRevenue() external whenNotPaused nonReentrant returns (uint256 claimedAmount);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`claimedAmount`|`uint256`|Settlement-token amount transferred to the caller.|


### claimLiquidationRevenueFor

Claims liquidation proceeds for another account while paying that account directly.


```solidity
function claimLiquidationRevenueFor(address account)
    external
    whenNotPaused
    nonReentrant
    returns (uint256 claimedAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`account`|`address`|Beneficiary account whose liquidation claim will be withdrawn.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`claimedAmount`|`uint256`|Settlement-token amount transferred to `account`.|


### closeProtocol

Closes the protocol after ordinary and liquidation claims are fully reconciled.


```solidity
function closeProtocol() external;
```

### distributionCount


```solidity
function distributionCount() external view returns (uint256);
```

### snapshotCount


```solidity
function snapshotCount() external view returns (uint256);
```

### isDistributionPeriodProcessed


```solidity
function isDistributionPeriodProcessed(string calldata periodLabel) external view returns (bool);
```

### distributionAt

Returns the holder-side record for a distribution index.


```solidity
function distributionAt(uint256 index)
    external
    view
    returns (
        uint256 amount,
        uint256 timestamp,
        string memory periodLabel,
        string memory distributionMemo,
        string memory reportURI,
        bytes32 reportHash
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`index`|`uint256`|Distribution index to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Holder amount allocated in the distribution.|
|`timestamp`|`uint256`|Timestamp when the distribution was recorded.|
|`periodLabel`|`string`|Canonical period label.|
|`distributionMemo`|`string`|Human-readable memo attached to the distribution.|
|`reportURI`|`string`|URI to the associated report artifact.|
|`reportHash`|`bytes32`|Hash of the associated report artifact.|


### distributionBreakdownAt

Returns the full gross-versus-holder breakdown for a distribution.


```solidity
function distributionBreakdownAt(uint256 index)
    external
    view
    returns (
        uint256 grossAmount,
        uint256 holderAmount,
        uint256 residualAmount,
        uint256 eligibleSupplyAtDeposit,
        uint256 timestamp,
        string memory periodLabel,
        string memory distributionMemo,
        string memory reportURI,
        bytes32 reportHash
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`index`|`uint256`|Distribution index to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`grossAmount`|`uint256`|Total amount reported for the distribution.|
|`holderAmount`|`uint256`|Portion allocated to claimable holders.|
|`residualAmount`|`uint256`|Portion allocated away from holders.|
|`eligibleSupplyAtDeposit`|`uint256`|Claimable supply used when the distribution was recorded.|
|`timestamp`|`uint256`|Timestamp when the distribution was recorded.|
|`periodLabel`|`string`|Canonical period label.|
|`distributionMemo`|`string`|Human-readable memo attached to the distribution.|
|`reportURI`|`string`|URI to the associated report artifact.|
|`reportHash`|`bytes32`|Hash of the associated report artifact.|


### distributionHashAlgorithmAt


```solidity
function distributionHashAlgorithmAt(uint256 index)
    external
    view
    returns (ReportHashAlgorithm reportHashAlgorithm);
```

### snapshotAt

Returns the snapshot metadata captured for a recorded distribution.


```solidity
function snapshotAt(uint256 index)
    external
    view
    returns (
        uint256 distributionIndex,
        uint256 totalSupplyAtSnapshot,
        uint256 treasuryInventoryAtSnapshot,
        uint256 salePoolInventoryAtSnapshot,
        uint256 eligibleSupplyAtSnapshot,
        uint256 holderRevenueShareBpsAtSnapshot,
        uint256 timestamp,
        string memory periodLabel
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`index`|`uint256`|Snapshot index to inspect.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`distributionIndex`|`uint256`|Distribution index tied to the snapshot.|
|`totalSupplyAtSnapshot`|`uint256`|Total token supply at snapshot time.|
|`treasuryInventoryAtSnapshot`|`uint256`|Treasury inventory excluded at snapshot time.|
|`salePoolInventoryAtSnapshot`|`uint256`|Sale-pool inventory excluded at snapshot time.|
|`eligibleSupplyAtSnapshot`|`uint256`|Claimable supply used for the snapshot.|
|`holderRevenueShareBpsAtSnapshot`|`uint256`|Holder share basis points active at snapshot time.|
|`timestamp`|`uint256`|Snapshot timestamp.|
|`periodLabel`|`string`|Canonical period label attached to the snapshot.|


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

### handleTokenTransfer


```solidity
function handleTokenTransfer(address from, address to, uint256 amount) external override;
```

### _claimRevenueFor


```solidity
function _claimRevenueFor(address caller, address account) internal returns (uint256 claimedAmount);
```

### _claimLiquidationRevenueFor


```solidity
function _claimLiquidationRevenueFor(address caller, address account) internal returns (uint256 claimedAmount);
```

### _allocateHolderRevenue


```solidity
function _allocateHolderRevenue(uint256 amount, uint256 eligibleSupply) internal;
```

### _allocateLiquidationRevenue


```solidity
function _allocateLiquidationRevenue(uint256 amount, uint256 eligibleSupply)
    internal
    returns (uint256 allocatedAmount, uint256 roundingDust);
```

### _accumulativeRevenueOf


```solidity
function _accumulativeRevenueOf(
    address account,
    uint256 magnifiedPerShare,
    mapping(address => int256) storage corrections
) internal view returns (uint256);
```

### _withdrawableRevenueOf


```solidity
function _withdrawableRevenueOf(uint256 accumulative, uint256 alreadyWithdrawn) internal pure returns (uint256);
```

### _recordDistribution


```solidity
function _recordDistribution(
    uint256 grossAmount,
    uint256 holderAmount,
    uint256 residualAmount,
    uint256 eligibleSupply,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
) internal;
```

### _recordDistributionSnapshot


```solidity
function _recordDistributionSnapshot(uint256 distributionIndex, uint256 eligibleSupply, string calldata periodLabel)
    internal;
```

### _finalizeGrossDistribution


```solidity
function _finalizeGrossDistribution(
    uint256 grossAmount,
    uint256 holderAmount,
    uint256 residualAmount,
    uint256 eligibleSupply,
    string calldata periodLabel,
    string calldata distributionMemo,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
) internal;
```

### _recordObligationDeposit


```solidity
function _recordObligationDeposit(string calldata periodLabel, uint256 depositedAmount) internal;
```

### _enforcePeriodObligationReport


```solidity
function _enforcePeriodObligationReport(
    string calldata periodLabel,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
) internal view;
```

### _registerDistributionPeriod


```solidity
function _registerDistributionPeriod(string calldata periodLabel) internal;
```

### _requireDistributionMetadata


```solidity
function _requireDistributionMetadata(
    string calldata periodLabel,
    string calldata reportUri_,
    bytes32 reportHash,
    ReportHashAlgorithm reportHashAlgorithm
) internal pure;
```

### _distributionPeriodKey


```solidity
function _distributionPeriodKey(string calldata periodLabel) internal pure returns (bytes32 periodKey);
```

### _requireCanonicalPeriodLabel


```solidity
function _requireCanonicalPeriodLabel(string calldata periodLabel) internal pure;
```

### _periodInDefault


```solidity
function _periodInDefault(bytes32 periodKey) internal view returns (bool);
```

### _onlyPauseAuthority


```solidity
function _onlyPauseAuthority() internal view;
```

### _onlyOwnerOrRevenueOperator


```solidity
function _onlyOwnerOrRevenueOperator() internal view;
```

### _onlyDistributionAuthority


```solidity
function _onlyDistributionAuthority() internal view;
```

### _onlyVenueRegistryAuthority


```solidity
function _onlyVenueRegistryAuthority() internal view;
```

### _onlyOwnerOrMigrationCoordinator


```solidity
function _onlyOwnerOrMigrationCoordinator() internal view;
```

### _onlyOwnerOrLifecycleController


```solidity
function _onlyOwnerOrLifecycleController() internal view;
```

### _requireDepositsOpen


```solidity
function _requireDepositsOpen() internal view;
```

### _requireClaimsOpen


```solidity
function _requireClaimsOpen() internal view;
```

### _requireLiquidationOpen


```solidity
function _requireLiquidationOpen() internal view;
```

### _whenNotPaused


```solidity
function _whenNotPaused() internal view;
```

### _defaultReportHashAlgorithm


```solidity
function _defaultReportHashAlgorithm(bytes32 reportHash) internal pure returns (ReportHashAlgorithm);
```

### _isWhitespace


```solidity
function _isWhitespace(bytes1 character) internal pure returns (bool);
```

### _requireEligibleSupply


```solidity
function _requireEligibleSupply() internal view returns (uint256 eligibleSupply);
```

### _maxSafeMagnifiedRevenuePerShare


```solidity
function _maxSafeMagnifiedRevenuePerShare() internal view returns (uint256);
```

### _requireActiveBinding


```solidity
function _requireActiveBinding() internal view;
```

### _collectSettlementToken


```solidity
function _collectSettlementToken(uint256 amount) internal;
```

### _lockTokenBindingIfNeeded


```solidity
function _lockTokenBindingIfNeeded() internal;
```

### _splitHolderAndResidualAmounts


```solidity
function _splitHolderAndResidualAmounts(uint256 grossAmount)
    internal
    view
    returns (uint256 holderAmount, uint256 residualAmount);
```

### _isExcludedHolder


```solidity
function _isExcludedHolder(address account) internal view returns (bool);
```

### _updateExcludedVenueInventory


```solidity
function _updateExcludedVenueInventory(address from, address to, uint256 amount) internal;
```

### _hasRole


```solidity
function _hasRole(bytes32 role, address account) internal view returns (bool);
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

### RevenueOperatorUpdated

```solidity
event RevenueOperatorUpdated(address indexed previousOperator, address indexed newOperator);
```

### DistributionAdminUpdated

```solidity
event DistributionAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
```

### VenueRegistryAdminUpdated

```solidity
event VenueRegistryAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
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

### MigrationFreezeUpdated

```solidity
event MigrationFreezeUpdated(bool depositsFrozen, bool claimsFrozen);
```

### HolderRevenueShareUpdated

```solidity
event HolderRevenueShareUpdated(uint256 previousShareBps, uint256 newShareBps);
```

### ResidualRevenueRecipientUpdated

```solidity
event ResidualRevenueRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
```

### SecondaryMarketVenueExclusionUpdated

```solidity
event SecondaryMarketVenueExclusionUpdated(
    address indexed venue, bool indexed excluded, uint256 venueBalance, uint256 excludedVenueInventory
);
```

### RevenueDeposited

```solidity
event RevenueDeposited(
    uint256 indexed index,
    uint256 amount,
    string periodLabel,
    string distributionMemo,
    string reportURI,
    bytes32 indexed reportHash,
    ReportHashAlgorithm reportHashAlgorithm
);
```

### GrossRevenueProcessed

```solidity
event GrossRevenueProcessed(
    uint256 indexed index,
    uint256 grossAmount,
    uint256 holderAmount,
    uint256 residualAmount,
    string periodLabel,
    string distributionMemo,
    string reportURI,
    bytes32 indexed reportHash,
    ReportHashAlgorithm reportHashAlgorithm
);
```

### RevenueClaimed

```solidity
event RevenueClaimed(address indexed caller, address indexed account, uint256 amount);
```

### PeriodObligationScheduled

```solidity
event PeriodObligationScheduled(
    bytes32 indexed periodKey,
    string periodLabel,
    uint256 dueAt,
    uint256 minimumDepositAmount,
    bool transferComplianceRequired,
    bool venueComplianceRequired
);
```

### PeriodReportFiled

```solidity
event PeriodReportFiled(
    bytes32 indexed periodKey,
    string periodLabel,
    string reportURI,
    bytes32 indexed reportHash,
    ReportHashAlgorithm reportHashAlgorithm,
    bool transferComplianceAttested,
    bool venueComplianceAttested
);
```

### PeriodDepositProgress

```solidity
event PeriodDepositProgress(
    bytes32 indexed periodKey,
    string periodLabel,
    uint256 depositedAmount,
    uint256 minimumDepositAmount,
    bool satisfied
);
```

### LiquidationActivated

```solidity
event LiquidationActivated(address indexed caller, uint256 activatedAt);
```

### LiquidationProceedsDeposited

```solidity
event LiquidationProceedsDeposited(
    uint256 grossAmount,
    uint256 holderAmount,
    uint256 residualAmount,
    string periodLabel,
    string reportURI,
    bytes32 indexed reportHash,
    ReportHashAlgorithm reportHashAlgorithm
);
```

### LiquidationClaimed

```solidity
event LiquidationClaimed(address indexed caller, address indexed account, uint256 amount);
```

### ProtocolClosed

```solidity
event ProtocolClosed(address indexed caller, uint256 closedAt);
```

### DistributionPeriodRegistered

```solidity
event DistributionPeriodRegistered(string periodLabel, bytes32 indexed periodKey);
```

### DistributionSnapshotRecorded

```solidity
event DistributionSnapshotRecorded(
    uint256 indexed snapshotIndex,
    uint256 indexed distributionIndex,
    string periodLabel,
    uint256 totalSupplyAtSnapshot,
    uint256 treasuryInventoryAtSnapshot,
    uint256 salePoolInventoryAtSnapshot,
    uint256 eligibleSupplyAtSnapshot,
    uint256 holderRevenueShareBpsAtSnapshot
);
```

## Errors
### ZeroAddress

```solidity
error ZeroAddress();
```

### NotContract

```solidity
error NotContract();
```

### PoolTokenMismatch

```solidity
error PoolTokenMismatch();
```

### Unauthorized

```solidity
error Unauthorized();
```

### AlreadyPaused

```solidity
error AlreadyPaused();
```

### NotPaused

```solidity
error NotPaused();
```

### NotPendingBinding

```solidity
error NotPendingBinding();
```

### InvalidDueAt

```solidity
error InvalidDueAt();
```

### ObligationExists

```solidity
error ObligationExists();
```

### ProtocolClosedState

```solidity
error ProtocolClosedState();
```

### ObligationMissing

```solidity
error ObligationMissing();
```

### ReportAlreadyFiled

```solidity
error ReportAlreadyFiled();
```

### ComplianceMissing

```solidity
error ComplianceMissing();
```

### InvalidVenue

```solidity
error InvalidVenue();
```

### VenueExclusionUnchanged

```solidity
error VenueExclusionUnchanged();
```

### ExcludedInventoryUnderflow

```solidity
error ExcludedInventoryUnderflow();
```

### ShareOutOfRange

```solidity
error ShareOutOfRange();
```

### LiquidationActive

```solidity
error LiquidationActive();
```

### LiquidationInactive

```solidity
error LiquidationInactive();
```

### DepositsFrozen

```solidity
error DepositsFrozen();
```

### ClaimsFrozen

```solidity
error ClaimsFrozen();
```

### AmountZero

```solidity
error AmountZero();
```

### EligibleSupplyZero

```solidity
error EligibleSupplyZero();
```

### UnsupportedSettlementToken

```solidity
error UnsupportedSettlementToken();
```

### AccountZero

```solidity
error AccountZero();
```

### RevenueOutstanding

```solidity
error RevenueOutstanding();
```

### LiquidationOutstanding

```solidity
error LiquidationOutstanding();
```

### ProtectedToken

```solidity
error ProtectedToken();
```

### TokenOnly

```solidity
error TokenOnly();
```

### NothingClaimable

```solidity
error NothingClaimable();
```

### ClaimsLiquidityInsufficient

```solidity
error ClaimsLiquidityInsufficient();
```

### AmountTooLarge

```solidity
error AmountTooLarge();
```

### MagnifiedOverflow

```solidity
error MagnifiedOverflow();
```

### ReportNotFiled

```solidity
error ReportNotFiled();
```

### ReportUriMismatch

```solidity
error ReportUriMismatch();
```

### ReportHashMismatch

```solidity
error ReportHashMismatch();
```

### HashAlgorithmMismatch

```solidity
error HashAlgorithmMismatch();
```

### PeriodAlreadyProcessed

```solidity
error PeriodAlreadyProcessed();
```

### ReportMissing

```solidity
error ReportMissing();
```

### HashAlgorithmMissing

```solidity
error HashAlgorithmMissing();
```

### PeriodEmpty

```solidity
error PeriodEmpty();
```

### PeriodPadded

```solidity
error PeriodPadded();
```

### PeriodCharInvalid

```solidity
error PeriodCharInvalid();
```

### DistributorPaused

```solidity
error DistributorPaused();
```

### TokenNotBound

```solidity
error TokenNotBound();
```

### HolderShareZero

```solidity
error HolderShareZero();
```

### HolderShareTooSmall

```solidity
error HolderShareTooSmall();
```

## Structs
### DistributionRecord

```solidity
struct DistributionRecord {
    uint256 grossAmount;
    uint256 holderAmount;
    uint256 residualAmount;
    uint256 eligibleSupplyAtDeposit;
    uint256 timestamp;
    string periodLabel;
    string distributionMemo;
    string reportURI;
    bytes32 reportHash;
    ReportHashAlgorithm reportHashAlgorithm;
}
```

### DistributionSnapshot

```solidity
struct DistributionSnapshot {
    uint256 distributionIndex;
    uint256 totalSupplyAtSnapshot;
    uint256 treasuryInventoryAtSnapshot;
    uint256 salePoolInventoryAtSnapshot;
    uint256 eligibleSupplyAtSnapshot;
    uint256 holderRevenueShareBpsAtSnapshot;
    uint256 timestamp;
    string periodLabel;
}
```

### PeriodObligation

```solidity
struct PeriodObligation {
    uint256 dueAt;
    uint256 minimumDepositAmount;
    bool transferComplianceRequired;
    bool venueComplianceRequired;
    bool reportFiled;
    bool depositSatisfied;
    bool transferComplianceAttested;
    bool venueComplianceAttested;
    uint256 reportedAt;
    uint256 depositedAmount;
    string periodLabel;
    string reportURI;
    bytes32 reportHash;
    ReportHashAlgorithm reportHashAlgorithm;
}
```

### GrossRevenueContext

```solidity
struct GrossRevenueContext {
    uint256 holderAmount;
    uint256 residualAmount;
    uint256 eligibleSupply;
}
```

## Enums
### ReportHashAlgorithm

```solidity
enum ReportHashAlgorithm {
    NONE,
    KECCAK256,
    SHA256
}
```
