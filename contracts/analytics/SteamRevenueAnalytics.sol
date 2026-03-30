// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {PrimaryIssuancePool} from "../PrimaryIssuancePool.sol";
import {SteamRevenueToken} from "../SteamRevenueToken.sol";

contract SteamRevenueAnalytics {
    uint256 public constant BPS_SCALE = 10_000;

    SteamRevenueToken private immutable TOKEN;
    PrimaryIssuancePool private immutable PRIMARY_SALE_POOL;

    constructor(address tokenAddress, address primarySalePoolAddress) {
        require(tokenAddress != address(0), "token=0");
        require(primarySalePoolAddress != address(0), "pool=0");

        TOKEN = SteamRevenueToken(tokenAddress);
        PRIMARY_SALE_POOL = PrimaryIssuancePool(primarySalePoolAddress);

        require(address(PRIMARY_SALE_POOL.saleToken()) == tokenAddress, "pool/token mismatch");
    }

    function token() external view returns (SteamRevenueToken) {
        return TOKEN;
    }

    function primarySalePool() external view returns (PrimaryIssuancePool) {
        return PRIMARY_SALE_POOL;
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

    function totalClaimableRevenue() public view returns (uint256) {
        return TOKEN.unclaimedRevenueBalance();
    }

    function claimLiquidityShortfall() public view returns (uint256) {
        uint256 claimableRevenue = totalClaimableRevenue();
        uint256 availableClaimsLiquidity = TOKEN.payoutTokenAvailableForClaims();

        if (availableClaimsLiquidity >= claimableRevenue) {
            return 0;
        }

        return claimableRevenue - availableClaimsLiquidity;
    }

    function claimLiquidityCoverageBps() public view returns (uint256) {
        return _coverageBps(TOKEN.payoutTokenAvailableForClaims(), totalClaimableRevenue());
    }

    function buybackReserveShortfall() public view returns (uint256) {
        uint256 reserveBalance = TOKEN.buybackReserveBalance();
        uint256 actualPayoutBalance = TOKEN.payoutTokenBalance();

        if (actualPayoutBalance >= reserveBalance) {
            return 0;
        }

        return reserveBalance - actualPayoutBalance;
    }

    function buybackLiquidityCoverageBps() public view returns (uint256) {
        return _coverageBps(TOKEN.payoutTokenBalance(), TOKEN.buybackReserveBalance());
    }

    function inventoryState()
        external
        view
        returns (
            uint256 totalSupply_,
            uint256 treasuryInventory_,
            uint256 salePoolInventory_,
            uint256 circulatingSupply_
        )
    {
        totalSupply_ = TOKEN.totalSupply();
        treasuryInventory_ = treasuryInventory();
        salePoolInventory_ = salePoolInventory();
        circulatingSupply_ = circulatingSupply();
    }

    function revenueState()
        external
        view
        returns (
            uint256 totalRevenueDeposited_,
            uint256 totalRevenueClaimed_,
            uint256 totalClaimableRevenue_,
            uint256 payoutTokenAvailableForClaims_,
            uint256 claimLiquidityCoverageBps_,
            uint256 claimLiquidityShortfall_
        )
    {
        totalRevenueDeposited_ = TOKEN.totalRevenueDeposited();
        totalRevenueClaimed_ = TOKEN.totalRevenueClaimed();
        totalClaimableRevenue_ = totalClaimableRevenue();
        payoutTokenAvailableForClaims_ = TOKEN.payoutTokenAvailableForClaims();
        claimLiquidityCoverageBps_ = claimLiquidityCoverageBps();
        claimLiquidityShortfall_ = claimLiquidityShortfall();
    }

    function buybackState()
        external
        view
        returns (
            bool buybackActive_,
            bool buybackWindowOpen_,
            uint256 buybackPricePerToken_,
            uint256 buybackReserveBalance_,
            uint256 actualPayoutTokenBalance_,
            uint256 buybackLiquidityCoverageBps_,
            uint256 buybackReserveShortfall_
        )
    {
        buybackActive_ = TOKEN.buybackActive();
        buybackWindowOpen_ = TOKEN.isBuybackWindowOpen();
        buybackPricePerToken_ = TOKEN.buybackPricePerToken();
        buybackReserveBalance_ = TOKEN.buybackReserveBalance();
        actualPayoutTokenBalance_ = TOKEN.payoutTokenBalance();
        buybackLiquidityCoverageBps_ = buybackLiquidityCoverageBps();
        buybackReserveShortfall_ = buybackReserveShortfall();
    }

    function policyState()
        external
        view
        returns (
            uint256 holderRevenueShareBps_,
            address residualRevenueRecipient_,
            string memory policyUri_,
            address referenceOracle_
        )
    {
        holderRevenueShareBps_ = TOKEN.holderRevenueShareBps();
        residualRevenueRecipient_ = TOKEN.residualRevenueRecipient();
        policyUri_ = TOKEN.policyURI();
        referenceOracle_ = TOKEN.referenceOracle();
    }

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

    function operationalState()
        external
        view
        returns (
            bool paused_,
            uint256 distributionCount_,
            uint256 snapshotCount_,
            uint256 minimumBuybackNoticePeriod_
        )
    {
        paused_ = TOKEN.paused();
        distributionCount_ = TOKEN.distributionCount();
        snapshotCount_ = TOKEN.snapshotCount();
        minimumBuybackNoticePeriod_ = TOKEN.minimumBuybackNoticePeriod();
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
