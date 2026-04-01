// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract SecondaryTradingVenueTest is SystemTestBase {
    function testEscrowListingAndSecondaryPurchaseRouteBalancesCorrectly() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        uint256 listingId = _createSecondaryListing(INVESTOR, 30_000 * 1e18, 1_200_000, 0, INVESTOR);
        uint256 sellerStableBefore = stable.balanceOf(INVESTOR);

        uint256 settlementAmount = _purchaseFromSecondaryVenue(INVESTOR_TWO, listingId, 10_000 * 1e18, INVESTOR_TWO);

        assertEq(settlementAmount, 12_000 * 1e6, "secondary settlement mismatch");
        assertEq(token.balanceOf(INVESTOR), 70_000 * 1e18, "seller token balance mismatch");
        assertEq(token.balanceOf(INVESTOR_TWO), 10_000 * 1e18, "buyer token balance mismatch");
        assertEq(
            stable.balanceOf(INVESTOR) - sellerStableBefore, 12_000 * 1e6, "seller secondary proceeds mismatch"
        );

        (address seller,, uint256 unitPrice, uint256 amountRemaining, uint256 expiry, bool active) =
            secondaryVenue.listingState(listingId);

        assertEq(seller, INVESTOR, "listing seller mismatch");
        assertEq(unitPrice, 1_200_000, "listing price mismatch");
        assertEq(amountRemaining, 20_000 * 1e18, "listing remainder mismatch");
        assertEq(expiry, 0, "listing expiry mismatch");
        assertTrue(active, "listing should stay active");
        assertEq(secondaryVenue.activeListingInventory(), 20_000 * 1e18, "active listing inventory mismatch");
        assertEq(secondaryVenue.totalTokenVolume(), 10_000 * 1e18, "secondary token volume mismatch");
        assertEq(secondaryVenue.totalSettlementVolume(), 12_000 * 1e6, "secondary settlement volume mismatch");
    }

    function testExcludedSecondaryVenueInventoryDoesNotParticipateInClaims() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        uint256 listingId = _createSecondaryListing(INVESTOR, 30_000 * 1e18, 1_100_000, 0, INVESTOR);

        assertEq(distributor.claimableSupply(), 70_000 * 1e18, "listed inventory should be excluded from claims");

        _depositRevenueFromOwner(700 * 1e6, "2027-02", "Secondary listed inventory excluded", keccak256("2027-02-report"));

        assertApproxEq(distributor.withdrawableRevenueOf(INVESTOR), 700 * 1e6, 1, "seller claim should reflect unlisted inventory only");
        assertEq(distributor.withdrawableRevenueOf(address(secondaryVenue)), 0, "venue should not accrue claims");

        _purchaseFromSecondaryVenue(INVESTOR_TWO, listingId, 10_000 * 1e18, INVESTOR_TWO);

        assertEq(distributor.claimableSupply(), 80_000 * 1e18, "purchased inventory should return to circulating supply");
    }

    function testClaimableSupplyRemainsContinuousAcrossListingPurchaseAndCancellation() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        uint256 listingId = _createSecondaryListing(INVESTOR, 30_000 * 1e18, 1_050_000, 0, INVESTOR);
        assertEq(distributor.claimableSupply(), 70_000 * 1e18, "listed inventory should be excluded");
        assertEq(secondaryVenue.activeListingInventory(), 30_000 * 1e18, "active listing inventory mismatch");

        _purchaseFromSecondaryVenue(INVESTOR_TWO, listingId, 10_000 * 1e18, INVESTOR_TWO);
        assertEq(distributor.claimableSupply(), 80_000 * 1e18, "partially sold inventory should return to circulation");
        assertEq(secondaryVenue.activeListingInventory(), 20_000 * 1e18, "active listing inventory after partial fill mismatch");

        VM.prank(INVESTOR);
        secondaryVenue.cancelListing(listingId);

        assertEq(distributor.claimableSupply(), 100_000 * 1e18, "cancelled remainder should fully re-enter circulation");
        assertEq(secondaryVenue.activeListingInventory(), 0, "all listed inventory should clear after cancellation");
    }

    function testMarketCloseBlocksNewListingsAndPurchases() public {
        _purchase(INVESTOR, 50_000 * 1e6);
        uint256 listingId = _createSecondaryListing(INVESTOR, 20_000 * 1e18, 1_050_000, 0, INVESTOR);

        secondaryVenue.setEmergencyGuardian(EXTERNAL_RECIPIENT);
        VM.prank(EXTERNAL_RECIPIENT);
        secondaryVenue.setMarketClosed(true);

        VM.startPrank(INVESTOR);
        token.approve(address(secondaryVenue), 1_000 * 1e18);
        (bool listingSuccess,) = address(secondaryVenue).call(
            abi.encodeWithSelector(secondaryVenue.createListing.selector, 1_000 * 1e18, 1_000_000, 0, INVESTOR)
        );
        VM.stopPrank();
        assertTrue(!listingSuccess, "listing should fail while market is closed");

        VM.startPrank(INVESTOR_TWO);
        stable.approve(address(secondaryVenue), 10_000 * 1e6);
        (bool purchaseSuccess,) = address(secondaryVenue).call(
            abi.encodeWithSelector(secondaryVenue.purchase.selector, listingId, 5_000 * 1e18, INVESTOR_TWO)
        );
        VM.stopPrank();
        assertTrue(!purchaseSuccess, "purchase should fail while market is closed");
    }

    function testCancellingListingReturnsUnsoldInventory() public {
        _purchase(INVESTOR, 40_000 * 1e6);
        uint256 listingId = _createSecondaryListing(INVESTOR, 15_000 * 1e18, 1_100_000, 0, INVESTOR);

        uint256 sellerBalanceBeforeCancel = token.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        secondaryVenue.cancelListing(listingId);

        assertEq(token.balanceOf(INVESTOR), sellerBalanceBeforeCancel + 15_000 * 1e18, "cancel should return unsold tokens");
        assertEq(secondaryVenue.activeListingInventory(), 0, "active listing inventory should clear");
    }

    function testExpiredListingCanBeClosedPermissionlesslyAndReturnsInventoryToSeller() public {
        _purchase(INVESTOR, 40_000 * 1e6);
        uint256 listingId = _createSecondaryListing(INVESTOR, 15_000 * 1e18, 1_100_000, block.timestamp + 1 days, INVESTOR);

        assertEq(distributor.claimableSupply(), 25_000 * 1e18, "listed inventory should be excluded before expiry");
        assertTrue(!secondaryVenue.isListingExpired(listingId), "listing should not start expired");

        VM.warp(block.timestamp + 1 days + 1);
        assertTrue(secondaryVenue.isListingExpired(listingId), "listing should become expired");

        uint256 sellerBalanceBeforeClose = token.balanceOf(INVESTOR);
        VM.prank(INVESTOR_TWO);
        secondaryVenue.closeExpiredListing(listingId);

        (address seller,, uint256 unitPrice, uint256 amountRemaining, uint256 expiry, bool active) =
            secondaryVenue.listingState(listingId);

        assertEq(seller, INVESTOR, "listing seller mismatch after expiry cleanup");
        assertEq(unitPrice, 1_100_000, "listing price mismatch after expiry cleanup");
        assertEq(amountRemaining, 0, "expired listing amount should clear");
        assertEq(expiry, block.timestamp - 1, "listing expiry should stay recorded");
        assertTrue(!active, "expired listing should deactivate");
        assertEq(token.balanceOf(INVESTOR), sellerBalanceBeforeClose + 15_000 * 1e18, "expired inventory should return");
        assertEq(secondaryVenue.activeListingInventory(), 0, "expired cleanup should clear tracked inventory");
        assertEq(distributor.claimableSupply(), 40_000 * 1e18, "expired cleanup should restore claimable supply");
    }

    function testFuzz_VenueExclusionAccountingRemainsConservativeAcrossLifecycle(
        uint96 listedRaw,
        uint96 purchasedRaw,
        uint96 revenueRaw
    ) public {
        _purchase(INVESTOR, 100_000 * 1e6);

        uint256 listedWholeTokens = (uint256(listedRaw) % 99_999) + 1;
        uint256 purchasedWholeTokens = uint256(purchasedRaw) % (listedWholeTokens + 1);
        uint256 listedAmount = listedWholeTokens * 1e18;
        uint256 purchasedAmount = purchasedWholeTokens * 1e18;
        uint256 revenueAmount = ((uint256(revenueRaw) % 1_000_000) + 1) * 1e6;

        uint256 listingId = _createSecondaryListing(INVESTOR, listedAmount, 1_100_000, block.timestamp + 1 days, INVESTOR);
        if (purchasedAmount > 0) {
            _purchaseFromSecondaryVenue(INVESTOR_TWO, listingId, purchasedAmount, INVESTOR_TWO);
        }

        uint256 expectedEligibleSupply = (100_000 * 1e18) - listedAmount + purchasedAmount;
        assertEq(distributor.claimableSupply(), expectedEligibleSupply, "eligible supply mismatch before distribution");

        _depositRevenueFromOwner(revenueAmount, "2027-FZZ", "Fuzzed venue exclusion distribution", keccak256("2027-fzz"));

        uint256 totalWithdrawableBeforeCleanup =
            distributor.withdrawableRevenueOf(INVESTOR) + distributor.withdrawableRevenueOf(INVESTOR_TWO);
        assertApproxEq(totalWithdrawableBeforeCleanup, revenueAmount, 2, "claims should stay within funded revenue");
        assertEq(distributor.withdrawableRevenueOf(address(secondaryVenue)), 0, "venue should not accumulate claims");

        VM.warp(block.timestamp + 1 days + 1);
        if (secondaryVenue.isListingExpired(listingId)) {
            secondaryVenue.closeExpiredListing(listingId);
        }

        uint256 totalWithdrawableAfterCleanup =
            distributor.withdrawableRevenueOf(INVESTOR) + distributor.withdrawableRevenueOf(INVESTOR_TWO);
        assertEq(distributor.claimableSupply(), 100_000 * 1e18, "cleanup should restore full investor claimable supply");
        assertApproxEq(totalWithdrawableAfterCleanup, revenueAmount, 2, "historical claims should survive cleanup");
    }

    function testRecoveryIsTimelockedAndProtectsListedInventory() public {
        _purchase(INVESTOR, 40_000 * 1e6);
        _createSecondaryListing(INVESTOR, 15_000 * 1e18, 1_100_000, 0, INVESTOR);

        auxiliaryToken.mint(address(secondaryVenue), 100 * 1e18);

        (bool protectedRecoverySuccess,) = address(secondaryVenue).call(
            abi.encodeWithSelector(
                secondaryVenue.queueUnsupportedTokenRecovery.selector, address(token), RECOVERY_RECIPIENT, 1
            )
        );
        assertTrue(!protectedRecoverySuccess, "product token recovery should fail");

        secondaryVenue.queueUnsupportedTokenRecovery(address(auxiliaryToken), RECOVERY_RECIPIENT, 100 * 1e18);

        (bool earlyExecuteSuccess,) =
            address(secondaryVenue).call(abi.encodeWithSelector(secondaryVenue.executeUnsupportedTokenRecovery.selector));
        assertTrue(!earlyExecuteSuccess, "secondary venue recovery should be timelocked");

        VM.warp(block.timestamp + secondaryVenue.recoveryDelay());
        secondaryVenue.executeUnsupportedTokenRecovery();

        assertEq(auxiliaryToken.balanceOf(RECOVERY_RECIPIENT), 100 * 1e18, "auxiliary recovery mismatch");
        assertEq(secondaryVenue.activeListingInventory(), 15_000 * 1e18, "listed inventory should stay protected");
    }

    function testUntrackedInventoryRecoveryOnlyReleasesInventoryOutsideActiveListings() public {
        _purchase(INVESTOR, 20_000 * 1e6);
        _createSecondaryListing(INVESTOR, 10_000 * 1e18, 1_000_000, 0, INVESTOR);

        VM.prank(INVESTOR);
        assertTrue(token.transfer(address(secondaryVenue), 3_000 * 1e18), "extra inventory transfer failed");

        secondaryVenue.recoverUntrackedProductInventory(RECOVERY_RECIPIENT, 3_000 * 1e18);

        assertEq(token.balanceOf(RECOVERY_RECIPIENT), 3_000 * 1e18, "recovered untracked inventory mismatch");
        assertEq(secondaryVenue.activeListingInventory(), 10_000 * 1e18, "tracked listing inventory should remain");
    }
}
