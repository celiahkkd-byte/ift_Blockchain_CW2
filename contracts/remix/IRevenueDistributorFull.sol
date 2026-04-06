// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned, IRemixTimelockedGovernance, IRemixTimelockedRecovery} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface IRevenueDistributorFull is IRemixOwned, IRemixTimelockedGovernance, IRemixTimelockedRecovery {
    function MAGNITUDE() external view returns (uint256);
    function BPS_SCALE() external view returns (uint256);
    function DEFAULT_GOVERNANCE_DELAY() external view returns (uint256);
    function paused() external view returns (bool);
    function revenueOperator() external view returns (address);
    function distributionAdmin() external view returns (address);
    function venueRegistryAdmin() external view returns (address);
    function emergencyGuardian() external view returns (address);
    function roleManager() external view returns (address);
    function lifecycleController() external view returns (address);
    function migrationCoordinator() external view returns (address);
    function holderRevenueShareBps() external view returns (uint256);
    function residualRevenueRecipient() external view returns (address);
    function excludedVenueInventory() external view returns (uint256);
    function depositsFrozenForMigration() external view returns (bool);
    function claimsFrozenForMigration() external view returns (bool);
    function pendingHolderRevenueShareUpdate()
        external
        view
        returns (uint256 value, uint256 executeAfter, bool pending);
    function pendingResidualRevenueRecipientUpdate()
        external
        view
        returns (address value, uint256 executeAfter, bool pending);
    function totalGrossRevenueReported() external view returns (uint256);
    function totalRevenueDeposited() external view returns (uint256);
    function totalRevenueClaimed() external view returns (uint256);
    function totalResidualRevenueAllocated() external view returns (uint256);
    function magnifiedRevenuePerShare() external view returns (uint256);
    function liquidationActive() external view returns (bool);
    function protocolClosed() external view returns (bool);
    function liquidationActivatedAt() external view returns (uint256);
    function protocolClosedAt() external view returns (uint256);
    function totalLiquidationGrossReported() external view returns (uint256);
    function totalLiquidationDeposited() external view returns (uint256);
    function totalLiquidationClaimed() external view returns (uint256);
    function totalLiquidationResidualAllocated() external view returns (uint256);
    function magnifiedLiquidationPerShare() external view returns (uint256);
    function magnifiedRevenueCorrections(address account) external view returns (int256);
    function magnifiedLiquidationCorrections(address account) external view returns (int256);
    function withdrawnRevenue(address account) external view returns (uint256);
    function withdrawnLiquidationRevenue(address account) external view returns (uint256);
    function secondaryMarketVenueExcluded(address venue) external view returns (bool);

    function productToken() external view returns (address);
    function primarySalePool() external view returns (address);
    function settlementToken() external view returns (address);
    function pause() external;
    function unpause() external;
    function acceptTokenBinding() external;
    function isLiveOperationStarted() external view returns (bool);
    function setDistributionAdmin(address newAdmin) external;
    function setRoleManager(address newRoleManager) external;
    function setLifecycleController(address newController) external;
    function setMigrationCoordinator(address newCoordinator) external;
    function setGovernanceDelay(uint256 newDelay) external;
    function setVenueRegistryAdmin(address newAdmin) external;
    function setEmergencyGuardian(address newGuardian) external;
    function schedulePeriodObligation(
        string calldata periodLabel,
        uint256 dueAt,
        uint256 minimumDepositAmount,
        bool transferComplianceRequired,
        bool venueComplianceRequired
    ) external;
    function filePeriodReport(
        string calldata periodLabel,
        string calldata reportUri_,
        bytes32 reportHash,
        IRemixSharedTypes.ReportHashAlgorithm reportHashAlgorithm,
        bool transferComplianceAttested,
        bool venueComplianceAttested
    ) external;
    function setRevenueOperator(address newOperator) external;
    function setSecondaryMarketVenueExcluded(address venue, bool excluded) external;
    function setHolderRevenueShareBps(uint256 newShareBps) external;
    function cancelHolderRevenueShareBpsUpdate() external;
    function executeHolderRevenueShareBpsUpdate() external;
    function setResidualRevenueRecipient(address newRecipient) external;
    function cancelResidualRevenueRecipientUpdate() external;
    function executeResidualRevenueRecipientUpdate() external;
    function setMigrationFreeze(bool freezeDeposits, bool freezeClaims) external;
    function claimableSupply() external view returns (uint256);
    function withdrawableRevenueOf(address account) external view returns (uint256);
    function accumulativeRevenueOf(address account) external view returns (uint256);
    function unclaimedRevenueBalance() external view returns (uint256);
    function accumulativeLiquidationRevenueOf(address account) external view returns (uint256);
    function withdrawableLiquidationRevenueOf(address account) external view returns (uint256);
    function unclaimedLiquidationBalance() external view returns (uint256);
    function periodObligationCount() external view returns (uint256);
    function reportingDefaultCount() external view returns (uint256);
    function periodObligationState(string calldata periodLabel)
        external
        view
        returns (IRemixSharedTypes.PeriodObligation memory obligation, bool inDefault);
    function settlementTokenBalance() external view returns (uint256);
    function payoutTokenAvailableForClaims() external view returns (uint256);
    function depositRevenue(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external;
    function depositRevenueWithHashAlgorithm(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        IRemixSharedTypes.ReportHashAlgorithm reportHashAlgorithm
    ) external;
    function depositGrossRevenue(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external returns (uint256 holderAmount, uint256 residualAmount);
    function depositGrossRevenueWithHashAlgorithm(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        IRemixSharedTypes.ReportHashAlgorithm reportHashAlgorithm
    ) external returns (uint256 holderAmount, uint256 residualAmount);
    function claimRevenue() external returns (uint256 claimedAmount);
    function claimRevenueFor(address account) external returns (uint256 claimedAmount);
    function activateLiquidation() external;
    function depositLiquidationProceeds(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external returns (uint256 holderAmount, uint256 residualAmount);
    function claimLiquidationRevenue() external returns (uint256 claimedAmount);
    function claimLiquidationRevenueFor(address account) external returns (uint256 claimedAmount);
    function closeProtocol() external;
    function distributionCount() external view returns (uint256);
    function snapshotCount() external view returns (uint256);
    function isDistributionPeriodProcessed(string calldata periodLabel) external view returns (bool);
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
    function distributionHashAlgorithmAt(uint256 index)
        external
        view
        returns (IRemixSharedTypes.ReportHashAlgorithm reportHashAlgorithm);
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
    function setRecoveryDelay(uint256 newDelay) external;
    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external;
    function cancelUnsupportedTokenRecovery() external;
    function executeUnsupportedTokenRecovery() external;
    function handleTokenTransfer(address from, address to, uint256 amount) external;
}
