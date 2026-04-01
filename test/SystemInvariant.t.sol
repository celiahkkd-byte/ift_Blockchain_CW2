// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {SecondaryTradingVenue} from "../contracts/SecondaryTradingVenue.sol";
import {MarketTypes} from "../contracts/utils/MarketTypes.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract SystemInvariantTest is SystemTestBase {
    uint256 private constant SELL_ORDER_SELLER_PK = 0xA11CE33;
    uint256 private constant SELL_ORDER_TAKER_PK = 0xB0B22;
    bytes32 private constant STANDARD_ORDER_CLASS = keccak256("STANDARD_ORDER");

    function testFuzzInventoryStatesRemainConserved(uint96 paymentRaw, uint96 listingRaw, uint96 venuePurchaseRaw) public {
        uint256 paymentAmount = (uint256(paymentRaw) % (150_000 * 1e6)) + 1e6;
        uint256 purchasedAmount = _purchase(INVESTOR, paymentAmount);

        uint256 listingAmount = purchasedAmount == 0 ? 0 : uint256(listingRaw) % (purchasedAmount + 1);
        if (listingAmount > 0) {
            uint256 listingId = _createSecondaryListing(INVESTOR, listingAmount, 2_000_000, block.timestamp + 2 days, INVESTOR);
            uint256 venuePurchaseAmount = uint256(venuePurchaseRaw) % (listingAmount + 1);
            if (venuePurchaseAmount > 0) {
                _purchaseFromSecondaryVenue(INVESTOR_TWO, listingId, venuePurchaseAmount, INVESTOR_TWO);
            }
        }

        (
            uint256 totalSupply_,
            uint256 maxSupply_,
            uint256 burnedSupply_,
            uint256 treasuryInventory_,
            uint256 salePoolInventory_,
            uint256 circulatingSupply_
        ) = analytics.inventoryState();

        assertEq(totalSupply_ + burnedSupply_, maxSupply_, "supply plus burned should equal max supply");
        assertEq(
            treasuryInventory_ + salePoolInventory_ + circulatingSupply_ + burnedSupply_,
            maxSupply_,
            "inventory states should conserve max supply"
        );
        assertEq(
            token.balanceOf(address(secondaryVenue)),
            secondaryVenue.activeListingInventory(),
            "venue custody should equal active listing inventory"
        );
    }

    function testFuzzDistributionAccountingRemainsConserved(
        uint96 paymentOneRaw,
        uint96 paymentTwoRaw,
        uint96 grossRevenueRaw,
        uint16 holderShareRaw,
        uint8 claimMask
    ) public {
        uint256 firstPayment = (uint256(paymentOneRaw) % (80_000 * 1e6)) + 1e6;
        uint256 secondPayment = (uint256(paymentTwoRaw) % (80_000 * 1e6)) + 1e6;
        _purchase(INVESTOR, firstPayment);
        _purchase(INVESTOR_TWO, secondPayment);

        uint256 newHolderShareBps = (uint256(holderShareRaw) % distributor.BPS_SCALE()) + 1;
        if (newHolderShareBps != distributor.holderRevenueShareBps()) {
            _queueAndExecuteHolderRevenueShareUpdate(newHolderShareBps);
        }

        uint256 grossRevenueAmount = (uint256(grossRevenueRaw) % (8_000 * 1e6)) + 1e6;
        (uint256 holderAmount, uint256 residualAmount) = _depositGrossRevenue(
            grossRevenueAmount,
            "2027-GROSS-INVARIANT",
            "Gross revenue conservation invariant deposit",
            keccak256("2027-gross-invariant")
        );

        if ((claimMask & 0x01) != 0 && distributor.withdrawableRevenueOf(INVESTOR) > 0) {
            VM.prank(INVESTOR);
            distributor.claimRevenue();
        }
        if ((claimMask & 0x02) != 0 && distributor.withdrawableRevenueOf(INVESTOR_TWO) > 0) {
            VM.prank(INVESTOR_TWO);
            distributor.claimRevenue();
        }

        uint256 historyGrossTotal;
        uint256 historyHolderTotal;
        uint256 historyResidualTotal;
        uint256 distributionCount = distributor.distributionCount();
        for (uint256 i = 0; i < distributionCount; ++i) {
            (uint256 grossAmount, uint256 holderPortion, uint256 residualPortion,,,,,,) =
                distributor.distributionBreakdownAt(i);
            historyGrossTotal += grossAmount;
            historyHolderTotal += holderPortion;
            historyResidualTotal += residualPortion;
        }

        uint256 trackedWithdrawable = _trackedWithdrawableTotal();

        assertEq(holderAmount + residualAmount, grossRevenueAmount, "gross revenue split should reconcile");
        assertEq(historyGrossTotal, distributor.totalGrossRevenueReported(), "distribution history gross mismatch");
        assertEq(historyHolderTotal, distributor.totalRevenueDeposited(), "holder revenue history mismatch");
        assertEq(historyResidualTotal, distributor.totalResidualRevenueAllocated(), "residual history mismatch");
        assertEq(
            distributor.totalRevenueDeposited() + distributor.totalResidualRevenueAllocated(),
            distributor.totalGrossRevenueReported(),
            "holder plus residual revenue should equal gross reported revenue"
        );
        assertTrue(
            trackedWithdrawable + distributor.totalRevenueClaimed() <= distributor.totalRevenueDeposited(),
            "claimable plus claimed holder revenue should stay within deposited holder revenue"
        );
        assertEq(
            distributor.settlementTokenBalance(),
            distributor.unclaimedRevenueBalance(),
            "distributor liquidity should match unclaimed holder revenue"
        );
    }

    function testFuzzExcludedVenueInventoryNeverAccruesClaims(uint96 paymentRaw, uint96 listingRaw, uint96 revenueRaw) public {
        uint256 paymentAmount = (uint256(paymentRaw) % (100_000 * 1e6)) + 1e6;
        uint256 purchasedAmount = _purchase(INVESTOR, paymentAmount);
        uint256 listingAmount = purchasedAmount == 0 ? 0 : uint256(listingRaw) % (purchasedAmount + 1);

        if (listingAmount > 0) {
            _createSecondaryListing(INVESTOR, listingAmount, 2_000_000, block.timestamp + 2 days, INVESTOR);
        }

        uint256 revenueAmount = (uint256(revenueRaw) % (5_000 * 1e6)) + 1e6;
        _depositRevenueFromOwner(revenueAmount, "2027-FUZZ", "Fuzzed venue exclusion revenue deposit", keccak256("2027-fuzz"));

        assertEq(distributor.withdrawableRevenueOf(address(secondaryVenue)), 0, "excluded venue should not accrue claims");
        assertEq(
            distributor.claimableSupply() + secondaryVenue.activeListingInventory(),
            token.balanceOf(INVESTOR) + token.balanceOf(INVESTOR_TWO) + token.balanceOf(address(secondaryVenue)),
            "claimable plus excluded venue inventory should reconcile"
        );
    }

    function testFuzzVenueExclusionAccountingRemainsConservedAcrossListingLifecycle(
        uint96 paymentRaw,
        uint96 listingRaw,
        uint96 venuePurchaseRaw,
        uint96 firstRevenueRaw,
        uint96 secondRevenueRaw,
        uint8 closeModeRaw
    ) public {
        uint256 paymentAmount = (uint256(paymentRaw) % (120_000 * 1e6)) + 1e6;
        uint256 purchasedAmount = _purchase(INVESTOR, paymentAmount);
        uint256 listingAmount = purchasedAmount == 0 ? 0 : (uint256(listingRaw) % purchasedAmount) + 1;
        uint256 listingId;

        if (listingAmount > 0) {
            listingId = _createSecondaryListing(INVESTOR, listingAmount, 2_000_000, block.timestamp + 2 days, INVESTOR);
        }

        uint256 firstRevenueAmount = (uint256(firstRevenueRaw) % (4_000 * 1e6)) + 1e6;
        _depositRevenueFromOwner(
            firstRevenueAmount,
            "2027-VENUE-EXCLUSION-A",
            "Venue exclusion invariant deposit A",
            keccak256("2027-venue-exclusion-a")
        );

        if (listingAmount > 1) {
            uint256 venuePurchaseAmount = uint256(venuePurchaseRaw) % listingAmount;
            if (venuePurchaseAmount > 0) {
                _purchaseFromSecondaryVenue(INVESTOR_TWO, listingId, venuePurchaseAmount, INVESTOR_TWO);
            }
        }

        uint256 activeInventoryBeforeClose = secondaryVenue.activeListingInventory();
        if (activeInventoryBeforeClose > 0) {
            if ((closeModeRaw % 2) == 0) {
                VM.prank(INVESTOR);
                secondaryVenue.cancelListing(listingId);
            } else {
                VM.warp(block.timestamp + 2 days + 1);
                secondaryVenue.closeExpiredListing(listingId);
            }
        }

        uint256 secondRevenueAmount = (uint256(secondRevenueRaw) % (4_000 * 1e6)) + 1e6;
        _depositRevenueFromOwner(
            secondRevenueAmount,
            "2027-VENUE-EXCLUSION-B",
            "Venue exclusion invariant deposit B",
            keccak256("2027-venue-exclusion-b")
        );

        uint256 excludedInventory = distributor.excludedVenueInventory();
        uint256 treasuryInventory = token.balanceOf(TREASURY);
        uint256 salePoolInventory = token.balanceOf(address(pool));

        assertEq(distributor.withdrawableRevenueOf(address(secondaryVenue)), 0, "excluded venue should never accrue claims");
        assertEq(excludedInventory, secondaryVenue.activeListingInventory(), "excluded inventory should track live venue inventory");
        assertEq(
            token.balanceOf(address(secondaryVenue)),
            secondaryVenue.activeListingInventory(),
            "venue custody should stay aligned with excluded inventory"
        );
        assertEq(
            distributor.claimableSupply() + excludedInventory + treasuryInventory + salePoolInventory,
            token.totalSupply(),
            "claimable, excluded, treasury, and sale inventories should reconcile total supply"
        );
    }

    function testFuzzRevenueAndVaultAccountingRemainConservative(
        uint96 paymentRaw,
        uint96 revenueRaw,
        uint96 reserveRaw,
        uint96 redeemRaw
    ) public {
        uint256 paymentAmount = (uint256(paymentRaw) % (120_000 * 1e6)) + 1e6;
        uint256 purchasedAmount = _purchase(INVESTOR, paymentAmount);

        uint256 revenueAmount = (uint256(revenueRaw) % (6_000 * 1e6)) + 1e6;
        _depositRevenueFromOwner(revenueAmount, "2027-ACCOUNTING", "Accounting invariant deposit", keccak256("2027-accounting"));

        uint256 claimableBefore = distributor.withdrawableRevenueOf(INVESTOR);
        if (claimableBefore > 0 && (redeemRaw % 2 == 0)) {
            VM.prank(INVESTOR);
            distributor.claimRevenue();
        }

        assertTrue(distributor.totalRevenueClaimed() <= distributor.totalRevenueDeposited(), "claimed should not exceed deposited");
        assertEq(
            distributor.unclaimedRevenueBalance(),
            distributor.totalRevenueDeposited() - distributor.totalRevenueClaimed(),
            "unclaimed balance mismatch"
        );
        assertEq(
            distributor.settlementTokenBalance(),
            distributor.unclaimedRevenueBalance(),
            "distributor settlement balance should match unclaimed revenue"
        );

        uint256 reserveFunding = (uint256(reserveRaw) % (4_000 * 1e6)) + 1e6;
        _queueAndExecuteBuybackPriceUpdate(1_500_000);
        _queueAndExecuteMinimumBuybackNoticePeriodUpdate(1 days);
        _queueAndExecuteBuybackWindowUpdate(block.timestamp + 1 days, block.timestamp + 2 days);
        vault.setBuybackActive(true);
        _fundBuybackReserve(reserveFunding);

        VM.warp(block.timestamp + 1 days + 1);

        uint256 redeemAmount = purchasedAmount == 0 ? 0 : uint256(redeemRaw) % (purchasedAmount + 1);
        if (redeemAmount > 0) {
            uint256 quotedPayout = vault.quoteBuyback(redeemAmount);
            if (quotedPayout > 0 && quotedPayout <= vault.buybackReserveBalance()) {
                VM.startPrank(INVESTOR);
                token.approve(address(vault), redeemAmount);
                vault.redeemToBuyback(redeemAmount);
                VM.stopPrank();
            }
        }

        assertTrue(
            vault.buybackReserveBalance() <= vault.settlementTokenBalance(),
            "buyback reserve ledger should not exceed settlement balance"
        );
    }

    function testFuzzBuybackReserveAccountingRemainsConservedWithQueuedWithdrawal(
        uint96 paymentRaw,
        uint96 reserveRaw,
        uint96 withdrawalRaw,
        uint96 redeemRaw,
        bool executeWithdrawal
    ) public {
        uint256 paymentAmount = (uint256(paymentRaw) % (150_000 * 1e6)) + 1e6;
        uint256 purchasedAmount = _purchase(INVESTOR, paymentAmount);

        _queueAndExecuteBuybackPriceUpdate(1_500_000);
        _queueAndExecuteMinimumBuybackNoticePeriodUpdate(1 days);
        _queueAndExecuteBuybackWindowUpdate(block.timestamp + 1 days, block.timestamp + 2 days);
        vault.setBuybackActive(true);

        uint256 reserveFunding = (uint256(reserveRaw) % (6_000 * 1e6)) + 2e6;
        _fundBuybackReserve(reserveFunding);

        uint256 withdrawalAmount = uint256(withdrawalRaw) % (reserveFunding + 1);
        if (withdrawalAmount > 0) {
            vault.withdrawBuybackReserve(RECOVERY_RECIPIENT, withdrawalAmount);
            if (executeWithdrawal) {
                VM.warp(block.timestamp + vault.governanceDelay());
                vault.executeBuybackReserveWithdrawal();
            }
        }

        VM.warp(block.timestamp + 1 days + 1);

        uint256 redeemAmount = purchasedAmount == 0 ? 0 : uint256(redeemRaw) % (purchasedAmount + 1);
        if (redeemAmount > 0) {
            uint256 quotedPayout = vault.quoteBuyback(redeemAmount);
            if (quotedPayout > 0 && quotedPayout <= vault.buybackReserveBalance()) {
                VM.startPrank(INVESTOR);
                token.approve(address(vault), redeemAmount);
                vault.redeemToBuyback(redeemAmount);
                VM.stopPrank();
            }
        }

        assertTrue(
            vault.buybackReserveBalance() <= vault.settlementTokenBalance(),
            "buyback reserve accounting should remain below physical settlement liquidity"
        );
        if (vault.reserveWithdrawalPending()) {
            assertTrue(vault.pendingReserveWithdrawalAmount() > 0, "pending withdrawal amount should stay populated");
            assertTrue(
                vault.pendingReserveWithdrawalRecipient() != address(0),
                "pending withdrawal recipient should stay populated"
            );
            assertTrue(
                vault.pendingReserveWithdrawalExecuteAfter() > 0,
                "pending withdrawal execution time should stay populated"
            );
        }
    }

    function testFuzzOrderFillAndPostCancellationRemainConserved(
        uint96 paymentRaw,
        uint96 firstFillRaw,
        uint96 secondFillRaw,
        uint8 cancellationModeRaw
    ) public {
        address seller = VM.addr(SELL_ORDER_SELLER_PK);
        address taker = VM.addr(SELL_ORDER_TAKER_PK);

        stable.mint(seller, 250_000 * 1e6);
        stable.mint(taker, 500_000 * 1e6);

        uint256 paymentAmount = (uint256(paymentRaw) % (40_000 * 1e6)) + 10_000 * 1e6;
        uint256 totalOrderAmount = _purchase(seller, paymentAmount);
        assertTrue(totalOrderAmount > 1, "seller order inventory too small");

        _approveSignedOrderParticipants(seller, taker);

        MarketTypes.MakerOrder memory order = _buildStandardSellOrder(seller, totalOrderAmount);
        bytes memory signature = _signOrder(order, SELL_ORDER_SELLER_PK);
        bytes32 orderHash = marketOrderBook.hashOrder(order);

        uint256 firstFillAmount = (uint256(firstFillRaw) % (totalOrderAmount - 1)) + 1;
        _executeSignedSellOrder(taker, order, signature, firstFillAmount);

        uint256 expectedFilledAmount = firstFillAmount;
        uint256 remainingAfterFirstFill = totalOrderAmount - firstFillAmount;
        if (remainingAfterFirstFill > 1) {
            uint256 secondFillAmount = uint256(secondFillRaw) % remainingAfterFirstFill;
            if (secondFillAmount > 0) {
                _executeSignedSellOrder(taker, order, signature, secondFillAmount);
                expectedFilledAmount += secondFillAmount;
            }
        }

        assertTrue(
            marketOrderBook.filledTokenAmount(orderHash) <= order.totalTokenAmount,
            "filled order amount should never exceed order total"
        );
        assertEq(marketOrderBook.filledTokenAmount(orderHash), expectedFilledAmount, "filled order amount mismatch");

        uint256 matchedVolumeBeforeFailedAttempt = marketMatchingEngine.totalMatchedTokenVolume();
        _cancelOrInvalidateOrder(seller, order, cancellationModeRaw);

        bool success = _attemptSignedSellOrder(taker, order, signature, 1);

        assertTrue(!success, "cancelled or invalidated order should reject further fills");
        assertEq(
            marketOrderBook.filledTokenAmount(orderHash),
            expectedFilledAmount,
            "failed post-cancellation fill should not mutate fill state"
        );
        assertEq(
            marketMatchingEngine.totalMatchedTokenVolume(),
            matchedVolumeBeforeFailedAttempt,
            "failed post-cancellation fill should not change matched volume"
        );
    }

    function testFuzzMigrationCoordinatorStateTransitionsRemainConsistent(
        uint40 cutOffOffsetRaw,
        bool switchToSuccessor,
        bool finalizeLegacy
    ) public {
        MigrationCoordinator coordinator = new MigrationCoordinator(address(this));
        SecondaryTradingVenue successorVenue = new SecondaryTradingVenue(address(this), address(token), address(stable));
        uint256 cutOffTime = block.timestamp + (uint256(cutOffOffsetRaw) % 14 days) + 1 hours;

        secondaryVenue.setMigrationCoordinator(address(coordinator));

        coordinator.registerModule(coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenue), true);
        coordinator.registerModule(coordinator.MODULE_SECONDARY_VENUE(), address(successorVenue), false);
        coordinator.deprecateModule(
            address(secondaryVenue),
            address(successorVenue),
            cutOffTime,
            "ipfs://steam/migration/secondary-venue-v2.json"
        );
        coordinator.setSecondaryVenueMigrationStatus(address(secondaryVenue), true);

        if (switchToSuccessor) {
            coordinator.setActiveModule(coordinator.MODULE_SECONDARY_VENUE(), address(successorVenue));
        }

        if (finalizeLegacy) {
            if (switchToSuccessor) {
                VM.warp(cutOffTime);
                coordinator.finalizeMigration(address(secondaryVenue), "ipfs://steam/migration/complete.json");
            } else {
                (bool success,) = address(coordinator).call(
                    abi.encodeWithSelector(
                        coordinator.finalizeMigration.selector,
                        address(secondaryVenue),
                        "ipfs://steam/migration/complete.json"
                    )
                );
                assertTrue(!success, "legacy migration should not finalize before successor becomes active");
            }
        }

        (bytes32 legacyType, bool legacyRegistered, bool legacyDeprecated, address legacySuccessor, uint256 legacyCutOff,) =
            coordinator.moduleState(address(secondaryVenue));
        (address activeModule, bool activeRegistered, bool activeDeprecated, address activeSuccessor, uint256 activeCutOff,) =
            coordinator.activeModuleState(coordinator.MODULE_SECONDARY_VENUE());

        assertTrue(secondaryVenue.marketClosed(), "legacy venue should close once migration status is set");
        assertEq(legacyType, coordinator.MODULE_SECONDARY_VENUE(), "legacy venue module type mismatch");
        assertTrue(legacyRegistered, "legacy venue should stay registered");
        assertTrue(legacyDeprecated, "legacy venue should stay marked deprecated");
        assertEq(legacySuccessor, address(successorVenue), "legacy successor mismatch");
        assertEq(legacyCutOff, cutOffTime, "legacy cut-off mismatch");
        assertTrue(activeRegistered, "active module should always be registered");

        if (coordinator.migrationFinalized(address(secondaryVenue))) {
            assertEq(activeModule, address(successorVenue), "finalized migration should activate successor");
            assertTrue(activeModule != address(secondaryVenue), "finalized legacy module should not remain active");
            assertTrue(!activeDeprecated, "active successor should not be deprecated");
        } else if (activeModule == address(secondaryVenue)) {
            assertTrue(activeDeprecated, "active legacy module should reflect deprecated cut-over state");
            assertEq(activeSuccessor, address(successorVenue), "active legacy module should point to successor");
            assertEq(activeCutOff, cutOffTime, "active legacy cut-off mismatch");
        } else {
            assertEq(activeModule, address(successorVenue), "unexpected active successor module");
            assertTrue(!activeDeprecated, "active successor should not inherit deprecated flag");
        }
    }

    function _trackedWithdrawableTotal() internal view returns (uint256 totalWithdrawable) {
        totalWithdrawable += distributor.withdrawableRevenueOf(INVESTOR);
        totalWithdrawable += distributor.withdrawableRevenueOf(INVESTOR_TWO);
        totalWithdrawable += distributor.withdrawableRevenueOf(TREASURY);
        totalWithdrawable += distributor.withdrawableRevenueOf(address(pool));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(secondaryVenue));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(vault));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(distributor));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(marketMatchingEngine));
    }

    function _approveSignedOrderParticipants(address seller, address taker) internal {
        VM.prank(seller);
        token.approve(address(marketSettlementRouter), type(uint256).max);
        VM.prank(taker);
        stable.approve(address(marketSettlementRouter), type(uint256).max);
    }

    function _buildStandardSellOrder(address seller, uint256 totalOrderAmount)
        internal
        view
        returns (MarketTypes.MakerOrder memory order)
    {
        order = MarketTypes.MakerOrder({
            maker: seller,
            authorizedTaker: address(0),
            productToken: address(token),
            settlementToken: address(stable),
            totalTokenAmount: totalOrderAmount,
            limitPrice: 2_000_000,
            minFillAmount: 1,
            expiry: block.timestamp + 1 days,
            nonce: 77,
            maxFeeBps: 500,
            side: MarketTypes.Side.SELL,
            orderClass: STANDARD_ORDER_CLASS
        });
    }

    function _executeSignedSellOrder(
        address taker,
        MarketTypes.MakerOrder memory order,
        bytes memory signature,
        uint256 fillAmount
    ) internal {
        VM.prank(taker);
        marketMatchingEngine.executeOrder(order, signature, fillAmount, 2_000_000, taker, address(0));
    }

    function _attemptSignedSellOrder(
        address taker,
        MarketTypes.MakerOrder memory order,
        bytes memory signature,
        uint256 fillAmount
    ) internal returns (bool success) {
        (success,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector,
                order,
                signature,
                fillAmount,
                2_000_000,
                taker,
                address(0)
            )
        );
    }

    function _cancelOrInvalidateOrder(address seller, MarketTypes.MakerOrder memory order, uint8 cancellationModeRaw) internal {
        if ((cancellationModeRaw % 3) == 0) {
            VM.prank(seller);
            marketOrderBook.cancelOrder(order);
        } else if ((cancellationModeRaw % 3) == 1) {
            VM.prank(seller);
            marketOrderBook.cancelNonce(order.nonce);
        } else {
            VM.prank(seller);
            marketOrderBook.invalidateUpTo(order.nonce + 1);
        }
    }

    function _signOrder(MarketTypes.MakerOrder memory order, uint256 privateKey) internal returns (bytes memory signature) {
        bytes32 digest = marketOrderBook.hashOrder(order);
        (uint8 v, bytes32 r, bytes32 s) = VM.sign(privateKey, digest);
        signature = abi.encodePacked(r, s, v);
    }
}
