// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface ISteamRevenueAnalyticsFull {
    function BPS_SCALE() external view returns (uint256);
    function token() external view returns (address);
    function primarySalePool() external view returns (address);
    function revenueDistributor() external view returns (address);
    function buybackVault() external view returns (address);
    function treasuryInventory() external view returns (uint256);
    function salePoolInventory() external view returns (uint256);
    function circulatingSupply() external view returns (uint256);
    function burnedSupply() external view returns (uint256);
    function claimLiquidityShortfall() external view returns (uint256);
    function claimLiquidityCoverageBps() external view returns (uint256);
    function buybackReserveShortfall() external view returns (uint256);
    function buybackLiquidityCoverageBps() external view returns (uint256);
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
    function recoveryPolicyState()
        external
        view
        returns (
            uint256 tokenRecoveryDelay_,
            uint256 saleRecoveryDelay_,
            uint256 distributorRecoveryDelay_,
            uint256 buybackRecoveryDelay_
        );
    function governanceDelayState()
        external
        view
        returns (uint256 tokenGovernanceDelay_, uint256 distributorGovernanceDelay_, uint256 buybackGovernanceDelay_);
}
