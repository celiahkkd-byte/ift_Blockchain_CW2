// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../BuybackVault.sol";
import {PrimaryIssuancePool} from "../PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../RevenueDistributor.sol";
import {SteamRevenueToken} from "../SteamRevenueToken.sol";

/// @title Steam Revenue Analytics
/// @notice Read-only inspection helper for inventory, reserves, policy, and lifecycle-adjacent state.
contract SteamRevenueAnalytics {
    uint256 public constant BPS_SCALE = 10_000;

    SteamRevenueToken private immutable TOKEN;
    PrimaryIssuancePool private immutable PRIMARY_SALE_POOL;
    RevenueDistributor private immutable REVENUE_DISTRIBUTOR;
    BuybackVault private immutable BUYBACK_VAULT;

    /// @notice Deploys the analytics helper against an existing product stack.
    /// @param tokenAddress Product token address.
    /// @param primarySalePoolAddress Primary issuance pool address.
    /// @param revenueDistributorAddress Revenue distributor address.
    /// @param buybackVaultAddress Buyback vault address.
    constructor(
        address tokenAddress,
        address primarySalePoolAddress,
        address revenueDistributorAddress,
        address buybackVaultAddress
    ) {
        require(tokenAddress != address(0), "token=0");
        require(primarySalePoolAddress != address(0), "pool=0");
        require(revenueDistributorAddress != address(0), "distributor=0");
        require(buybackVaultAddress != address(0), "vault=0");

        TOKEN = SteamRevenueToken(tokenAddress);
        PRIMARY_SALE_POOL = PrimaryIssuancePool(primarySalePoolAddress);
        REVENUE_DISTRIBUTOR = RevenueDistributor(revenueDistributorAddress);
        BUYBACK_VAULT = BuybackVault(buybackVaultAddress);

        require(address(PRIMARY_SALE_POOL.saleToken()) == tokenAddress, "pool/token mismatch");
        require(address(REVENUE_DISTRIBUTOR.productToken()) == tokenAddress, "distributor/token mismatch");
        require(address(REVENUE_DISTRIBUTOR.primarySalePool()) == primarySalePoolAddress, "distributor/pool mismatch");
        require(address(BUYBACK_VAULT.productToken()) == tokenAddress, "vault/token mismatch");
    }

    function token() external view returns (SteamRevenueToken) {
        return TOKEN;
    }

    function primarySalePool() external view returns (PrimaryIssuancePool) {
        return PRIMARY_SALE_POOL;
    }

    function revenueDistributor() external view returns (RevenueDistributor) {
        return REVENUE_DISTRIBUTOR;
    }

    function buybackVault() external view returns (BuybackVault) {
        return BUYBACK_VAULT;
    }

    function treasuryInventory() public view returns (uint256) {
        return TOKEN.balanceOf(TOKEN.treasury());
    }

    function salePoolInventory() public view returns (uint256) {
        return TOKEN.balanceOf(address(PRIMARY_SALE_POOL));
    }

    function circulatingSupply() public view returns (uint256) {
        uint256 totalSupply_ = TOKEN.totalSupply();
        uint256 inventorySupply = treasuryInventory() + salePoolInventory();

        if (inventorySupply >= totalSupply_) {
            return 0;
        }

        return totalSupply_ - inventorySupply;
    }

    function burnedSupply() public view returns (uint256) {
        return TOKEN.maxSupply() - TOKEN.totalSupply();
    }

    function claimLiquidityShortfall() public view returns (uint256) {
        uint256 claimableRevenue = REVENUE_DISTRIBUTOR.unclaimedRevenueBalance();
        uint256 availableClaimsLiquidity = REVENUE_DISTRIBUTOR.payoutTokenAvailableForClaims();

        if (availableClaimsLiquidity >= claimableRevenue) {
            return 0;
        }

        return claimableRevenue - availableClaimsLiquidity;
    }

    function claimLiquidityCoverageBps() public view returns (uint256) {
        return _coverageBps(
            REVENUE_DISTRIBUTOR.payoutTokenAvailableForClaims(), REVENUE_DISTRIBUTOR.unclaimedRevenueBalance()
        );
    }

    function buybackReserveShortfall() public view returns (uint256) {
        uint256 reserveBalance = BUYBACK_VAULT.buybackReserveBalance();
        uint256 actualSettlementBalance = BUYBACK_VAULT.settlementTokenBalance();

        if (actualSettlementBalance >= reserveBalance) {
            return 0;
        }

        return reserveBalance - actualSettlementBalance;
    }

    function buybackLiquidityCoverageBps() public view returns (uint256) {
        return _coverageBps(BUYBACK_VAULT.settlementTokenBalance(), BUYBACK_VAULT.buybackReserveBalance());
    }

    /// @notice Returns the current token inventory breakdown.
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
        )
    {
        totalSupply_ = TOKEN.totalSupply();
        maxSupply_ = TOKEN.maxSupply();
        burnedSupply_ = burnedSupply();
        treasuryInventory_ = treasuryInventory();
        salePoolInventory_ = salePoolInventory();
        circulatingSupply_ = circulatingSupply();
    }

    /// @notice Returns the current ordinary revenue accounting state.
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
        )
    {
        totalRevenueDeposited_ = REVENUE_DISTRIBUTOR.totalRevenueDeposited();
        totalRevenueClaimed_ = REVENUE_DISTRIBUTOR.totalRevenueClaimed();
        totalClaimableRevenue_ = REVENUE_DISTRIBUTOR.unclaimedRevenueBalance();
        payoutTokenAvailableForClaims_ = REVENUE_DISTRIBUTOR.payoutTokenAvailableForClaims();
        eligibleSupply_ = REVENUE_DISTRIBUTOR.claimableSupply();
        excludedVenueInventory_ = REVENUE_DISTRIBUTOR.excludedVenueInventory();
        claimLiquidityCoverageBps_ = claimLiquidityCoverageBps();
        claimLiquidityShortfall_ = claimLiquidityShortfall();
    }

    /// @notice Returns the current buyback reserve and window state.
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
        )
    {
        buybackActive_ = BUYBACK_VAULT.buybackActive();
        buybackWindowOpen_ = BUYBACK_VAULT.isBuybackWindowOpen();
        buybackPricePerToken_ = BUYBACK_VAULT.buybackPricePerToken();
        buybackReserveBalance_ = BUYBACK_VAULT.buybackReserveBalance();
        actualSettlementTokenBalance_ = BUYBACK_VAULT.settlementTokenBalance();
        minimumBuybackNoticePeriod_ = BUYBACK_VAULT.minimumBuybackNoticePeriod();
        buybackLiquidityCoverageBps_ = buybackLiquidityCoverageBps();
        buybackReserveShortfall_ = buybackReserveShortfall();
    }

    /// @notice Returns the currently published disclosure URIs and revenue-policy state.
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
        )
    {
        contractUri_ = TOKEN.contractURI();
        assetDocumentUri_ = TOKEN.assetDocumentURI();
        policyUri_ = TOKEN.policyURI();
        holderRevenueShareBps_ = REVENUE_DISTRIBUTOR.holderRevenueShareBps();
        residualRevenueRecipient_ = REVENUE_DISTRIBUTOR.residualRevenueRecipient();
        revenueOperator_ = REVENUE_DISTRIBUTOR.revenueOperator();
    }

    /// @notice Returns primary-sale configuration and throughput state.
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
        )
    {
        proceedsRecipient_ = PRIMARY_SALE_POOL.proceedsRecipient();
        pricePerToken_ = PRIMARY_SALE_POOL.pricePerToken();
        saleClosed_ = PRIMARY_SALE_POOL.saleClosed();
        totalPaymentsCollected_ = PRIMARY_SALE_POOL.totalPaymentsCollected();
        totalTokensSold_ = PRIMARY_SALE_POOL.totalTokensSold();
        remainingInventory_ = PRIMARY_SALE_POOL.remainingInventory();
    }

    /// @notice Returns pause flags, distribution counters, treasury pointers, and settlement-token addresses.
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
        )
    {
        tokenPaused_ = TOKEN.paused();
        distributorPaused_ = REVENUE_DISTRIBUTOR.paused();
        buybackPaused_ = BUYBACK_VAULT.paused();
        distributionCount_ = REVENUE_DISTRIBUTOR.distributionCount();
        snapshotCount_ = REVENUE_DISTRIBUTOR.snapshotCount();
        treasury_ = TOKEN.treasury();
        distributor_ = TOKEN.revenueDistributor();
        settlementTokenForClaims_ = address(REVENUE_DISTRIBUTOR.settlementToken());
        settlementTokenForBuyback_ = address(BUYBACK_VAULT.settlementToken());
    }

    /// @notice Returns the currently assigned operational and guardian roles across the core modules.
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
        )
    {
        metadataAdmin_ = TOKEN.metadataAdmin();
        treasuryAdmin_ = TOKEN.treasuryAdmin();
        tokenPauseGuardian_ = TOKEN.pauseGuardian();
        saleAdmin_ = PRIMARY_SALE_POOL.saleAdmin();
        saleGuardian_ = PRIMARY_SALE_POOL.emergencyGuardian();
        distributionAdmin_ = REVENUE_DISTRIBUTOR.distributionAdmin();
        venueRegistryAdmin_ = REVENUE_DISTRIBUTOR.venueRegistryAdmin();
        revenueOperator_ = REVENUE_DISTRIBUTOR.revenueOperator();
        distributorGuardian_ = REVENUE_DISTRIBUTOR.emergencyGuardian();
        buybackAdmin_ = BUYBACK_VAULT.buybackAdmin();
        reserveManager_ = BUYBACK_VAULT.reserveManager();
        buybackGuardian_ = BUYBACK_VAULT.emergencyGuardian();
    }

    /// @notice Returns the configured unsupported-token recovery delays across the core modules.
    function recoveryPolicyState()
        external
        view
        returns (
            uint256 tokenRecoveryDelay_,
            uint256 saleRecoveryDelay_,
            uint256 distributorRecoveryDelay_,
            uint256 buybackRecoveryDelay_
        )
    {
        tokenRecoveryDelay_ = TOKEN.recoveryDelay();
        saleRecoveryDelay_ = PRIMARY_SALE_POOL.recoveryDelay();
        distributorRecoveryDelay_ = REVENUE_DISTRIBUTOR.recoveryDelay();
        buybackRecoveryDelay_ = BUYBACK_VAULT.recoveryDelay();
    }

    /// @notice Returns the active governance-delay values across the core governed modules.
    function governanceDelayState()
        external
        view
        returns (uint256 tokenGovernanceDelay_, uint256 distributorGovernanceDelay_, uint256 buybackGovernanceDelay_)
    {
        tokenGovernanceDelay_ = TOKEN.governanceDelay();
        distributorGovernanceDelay_ = REVENUE_DISTRIBUTOR.governanceDelay();
        buybackGovernanceDelay_ = BUYBACK_VAULT.governanceDelay();
    }

    function _coverageBps(uint256 availableAmount, uint256 targetAmount) internal pure returns (uint256) {
        if (targetAmount == 0) {
            return BPS_SCALE;
        }

        if (availableAmount >= targetAmount) {
            return BPS_SCALE;
        }

        return (availableAmount * BPS_SCALE) / targetAmount;
    }
}
