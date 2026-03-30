// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract SystemLifecycleTest is SystemTestBase {
    function testFullLifecycleAcrossSaleDistributionAndBuybackModules() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        _queueAndExecuteHolderRevenueShareUpdate(8_000);
        _queueAndExecuteResidualRevenueRecipientUpdate(RESIDUAL_RECIPIENT);
        (uint256 holderAmount, uint256 residualAmount) =
            _depositGrossRevenue(1_000 * 1e6, "2026-12", "December gross cash flow", keccak256("2026-12-report"));

        assertEq(holderAmount, 800 * 1e6, "holder split mismatch");
        assertEq(residualAmount, 200 * 1e6, "residual split mismatch");
        assertApproxEq(distributor.withdrawableRevenueOf(INVESTOR), 800 * 1e6, 1, "investor claimable mismatch");

        uint256 stableBeforeClaim = stable.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        distributor.claimRevenue();
        uint256 stableAfterClaim = stable.balanceOf(INVESTOR);

        assertApproxEq(stableAfterClaim - stableBeforeClaim, 800 * 1e6, 1, "claim transfer mismatch");

        _queueAndExecuteBuybackPriceUpdate(1_500_000);
        _queueAndExecuteMinimumBuybackNoticePeriodUpdate(1 days);
        _queueAndExecuteBuybackWindowUpdate(block.timestamp + 1 days, block.timestamp + 2 days);
        vault.setBuybackActive(true);
        _fundBuybackReserve(300 * 1e6);

        VM.warp(block.timestamp + 1 days + 1);

        uint256 investorTokenBalanceBefore = token.balanceOf(INVESTOR);
        uint256 stableBeforeRedeem = stable.balanceOf(INVESTOR);
        VM.startPrank(INVESTOR);
        token.approve(address(vault), 20 * 1e18);
        uint256 payoutAmount = vault.redeemToBuyback(20 * 1e18);
        VM.stopPrank();
        uint256 stableAfterRedeem = stable.balanceOf(INVESTOR);

        assertEq(payoutAmount, 30 * 1e6, "buyback payout mismatch");
        assertEq(stableAfterRedeem - stableBeforeRedeem, 30 * 1e6, "redemption transfer mismatch");
        assertEq(token.balanceOf(INVESTOR), investorTokenBalanceBefore - 20 * 1e18, "investor token balance mismatch");
        assertEq(token.totalSupply(), INITIAL_SUPPLY - 20 * 1e18, "burned supply mismatch");

        (
            uint256 totalSupply_,
            uint256 maxSupply_,
            uint256 burnedSupply_,
            uint256 treasuryInventory_,
            uint256 salePoolInventory_,
            uint256 circulatingSupply_
        ) = analytics.inventoryState();

        assertEq(totalSupply_, INITIAL_SUPPLY - 20 * 1e18, "analytics total supply mismatch");
        assertEq(maxSupply_, INITIAL_SUPPLY, "analytics max supply mismatch");
        assertEq(burnedSupply_, 20 * 1e18, "analytics burned supply mismatch");
        assertEq(treasuryInventory_, INITIAL_SUPPLY - SALE_INVENTORY, "analytics treasury inventory mismatch");
        assertEq(salePoolInventory_, 300_000 * 1e18, "analytics pool inventory mismatch");
        assertEq(circulatingSupply_, 99_980 * 1e18, "analytics circulating supply mismatch");
    }

    function testTreasuryInventorySaleAndClaimsRemainCoherentAcrossModules() public {
        uint256 treasuryBefore = token.balanceOf(TREASURY);

        VM.prank(TREASURY);
        token.releaseTreasuryInventory(address(pool), 20_000 * 1e18, "Follow-on treasury tranche");

        _purchase(INVESTOR, 50_000 * 1e6);
        _depositRevenueFromOwner(500 * 1e6, "2027-01", "January net cash flow", keccak256("2027-01-report"));

        assertEq(token.balanceOf(TREASURY), treasuryBefore - 20_000 * 1e18, "treasury inventory mismatch");
        assertEq(pool.remainingInventory(), 370_000 * 1e18, "sale inventory mismatch");
        assertEq(distributor.claimableSupply(), 50_000 * 1e18, "eligible supply mismatch");
        assertApproxEq(distributor.withdrawableRevenueOf(INVESTOR), 500 * 1e6, 1, "claimable mismatch");
    }
}
