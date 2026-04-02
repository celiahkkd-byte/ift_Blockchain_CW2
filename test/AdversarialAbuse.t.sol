// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {MarketTypes} from "../contracts/utils/MarketTypes.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

/// @dev Adversarial and abuse-case tests: every test targets a specific bad path that should be
///      blocked. A passing suite means all the named attack surfaces are provably closed.
contract AdversarialAbuseTest is SystemTestBase {
    // ---------------------------------------------------------------
    // Test participants
    // ---------------------------------------------------------------
    uint256 private constant SELLER_PK = 0xABBEA111;
    uint256 private constant WRONG_SIGNER_PK = 0xABBEA222;

    address internal constant PROPOSER = address(0xF011);
    address internal constant EXECUTOR = address(0xF012);
    address internal constant CANCELLER = address(0xF013);

    bytes32 private constant STANDARD_ORDER_CLASS = keccak256("STANDARD_ORDER");

    address internal seller;

    CoreTimelock internal timelock;

    function setUp() public override {
        super.setUp();

        seller = VM.addr(SELLER_PK);
        VM.label(seller, "adversarial-seller");
        VM.label(VM.addr(WRONG_SIGNER_PK), "wrong-signer");

        // Fund seller with tokens via primary sale
        stable.mint(seller, 100_000 * 1e6);
        _purchase(seller, 50_000 * 1e6);

        // Approvals for the shared market settlement router
        VM.prank(seller);
        token.approve(address(marketSettlementRouter), type(uint256).max);

        VM.prank(INVESTOR_TWO);
        stable.approve(address(marketSettlementRouter), type(uint256).max);

        // Standalone governance timelock for abuse tests
        timelock = new CoreTimelock(address(this), 1 hours, PROPOSER, EXECUTOR, CANCELLER);
    }

    // ================================================================
    // A. Order abuse: malformed, expired, and policy-invalid orders
    // ================================================================

    /// Attempting to execute an order past its expiry must be rejected by the order book.
    function testExpiredOrderIsRejectedAtExecution() public {
        uint256 expiry = block.timestamp + 1 hours;
        MarketTypes.MakerOrder memory order = _sellOrder(1_000 * 1e18, address(0), expiry, 100);
        bytes memory sig = _sign(order, SELLER_PK);

        VM.warp(expiry + 1);

        VM.prank(INVESTOR_TWO);
        (bool success,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!success, "expired order should be rejected");
    }

    /// An order whose signature was produced by a key that does not match the `maker` field
    /// must be rejected even if every other field is valid.
    function testWrongSignerOrderIsRejected() public {
        MarketTypes.MakerOrder memory order = _sellOrder(1_000 * 1e18, address(0), block.timestamp + 1 days, 101);
        bytes memory wrongSig = _sign(order, WRONG_SIGNER_PK);

        VM.prank(INVESTOR_TWO);
        (bool success,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector,
                order,
                wrongSig,
                500 * 1e18,
                2_000_000,
                INVESTOR_TWO,
                address(0)
            )
        );
        assertTrue(!success, "order signed by wrong key should be rejected");
    }

    /// When `authorizedTaker` is set, only that address may fill the order.
    /// Any other caller must be blocked regardless of having valid settlement capacity.
    function testAuthorizedTakerBlocksUnauthorizedFillerAndAllowsDesignatedTaker() public {
        MarketTypes.MakerOrder memory order = _sellOrder(1_000 * 1e18, INVESTOR, block.timestamp + 1 days, 102);
        bytes memory sig = _sign(order, SELLER_PK);

        // INVESTOR_TWO is not the authorized taker
        VM.prank(INVESTOR_TWO);
        (bool wrongTakerSuccess,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!wrongTakerSuccess, "unauthorized taker should be blocked");
        assertEq(marketOrderBook.filledTokenAmount(marketOrderBook.hashOrder(order)), 0, "blocked fill should not consume order state");

        // INVESTOR is the authorized taker - must succeed
        stable.mint(INVESTOR, 2_000 * 1e6);
        VM.prank(INVESTOR);
        stable.approve(address(marketSettlementRouter), type(uint256).max);

        VM.prank(INVESTOR);
        (bool authorizedSuccess,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR, address(0)
            )
        );
        assertTrue(authorizedSuccess, "authorized taker should be allowed to fill");
    }

    /// A fill request with `tokenAmount = 0` must be rejected before any state is mutated.
    function testZeroFillAmountIsRejected() public {
        MarketTypes.MakerOrder memory order = _sellOrder(1_000 * 1e18, address(0), block.timestamp + 1 days, 103);
        bytes memory sig = _sign(order, SELLER_PK);

        VM.prank(INVESTOR_TWO);
        (bool success,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 0, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!success, "zero fill amount should be rejected");
    }

    /// A single call attempting to fill more than `totalTokenAmount` must fail.
    /// The order-book checks `fillAmount <= remainingTokenAmount`.
    function testSingleCallOverfillExceedingTotalIsRejected() public {
        uint256 total = 1_000 * 1e18;
        MarketTypes.MakerOrder memory order = _sellOrder(total, address(0), block.timestamp + 1 days, 104);
        bytes memory sig = _sign(order, SELLER_PK);

        VM.prank(INVESTOR_TWO);
        (bool success,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, total + 1, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!success, "fill exceeding totalTokenAmount in a single call should be rejected");
    }

    // ================================================================
    // B. Market state abuse: halts, expiry, and stale-order interaction
    // ================================================================

    /// Halting, resuming, then halting again: order must be blocked during each halt period
    /// and executable only while the market is actively running.
    function testHaltResumeHaltOrderObeysBothHaltWindows() public {
        MarketTypes.MakerOrder memory order = _sellOrder(2_000 * 1e18, address(0), block.timestamp + 1 days, 200);
        bytes memory sig = _sign(order, SELLER_PK);
        bytes32 orderHash = marketOrderBook.hashOrder(order);

        // First halt - execution blocked
        marketRiskControls.setTradingHalted(true);
        VM.prank(INVESTOR_TWO);
        (bool haltBlocked1,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!haltBlocked1, "execution should be blocked during first halt");
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 0, "fill state must not advance during halt");

        // Resume - partial fill succeeds
        marketRiskControls.setTradingHalted(false);
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0));
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 500 * 1e18, "partial fill during open window mismatch");

        // Second halt - remaining quantity blocked
        marketRiskControls.setTradingHalted(true);
        VM.prank(INVESTOR_TWO);
        (bool haltBlocked2,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!haltBlocked2, "execution should be blocked during second halt");
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 500 * 1e18, "fill state must not advance during second halt");

        // Resume again - remaining fill succeeds
        marketRiskControls.setTradingHalted(false);
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig, 1_500 * 1e18, 2_000_000, INVESTOR_TWO, address(0));
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 2_000 * 1e18, "full fill after second resume mismatch");
    }

    /// An order whose expiry passes during a halt must be rejected after the market resumes.
    /// Halt should not toll (pause) expiry clocks.
    function testOrderThatExpiresWhileMarketIsHaltedRemainsExpiredAfterResume() public {
        uint256 expiry = block.timestamp + 1 hours;
        MarketTypes.MakerOrder memory order = _sellOrder(1_000 * 1e18, address(0), expiry, 201);
        bytes memory sig = _sign(order, SELLER_PK);

        marketRiskControls.setTradingHalted(true);
        VM.warp(expiry + 1);
        marketRiskControls.setTradingHalted(false);

        // Market is now open but order is past expiry
        VM.prank(INVESTOR_TWO);
        (bool success,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!success, "order that expired during halt must remain expired after resume");
    }

    // ================================================================
    // C. Governance timelock: replay, expiry, and cancel interaction
    // ================================================================

    /// Once an operation is scheduled and allowed to expire, the same (target, data, salt)
    /// triple cannot be re-scheduled because the storage slot is still occupied.
    /// A different salt creates a fresh slot and succeeds.
    /// Cancelling the expired operation clears the slot, after which the same salt CAN be reused.
    function testExpiredGovernanceOperationBlocksRescheduleWithSameSaltUntilCancelled() public {
        bytes memory data = abi.encodeWithSelector(bytes4(keccak256("ping()")));
        bytes32 salt = keccak256("adversarial-op-salt");
        address target = address(this);

        VM.prank(PROPOSER);
        bytes32 opId = timelock.schedule(target, 0, data, salt);
        assertTrue(timelock.isOperationPending(opId), "operation should be pending after scheduling");

        // Expire the operation
        VM.warp(block.timestamp + timelock.minDelay() + timelock.OPERATION_GRACE_PERIOD() + 1);
        assertTrue(timelock.isOperationExpired(opId), "operation should be expired after grace period");

        // Re-schedule with same salt must fail - slot not empty
        VM.prank(PROPOSER);
        (bool sameSaltSuccess,) = address(timelock).call(
            abi.encodeWithSelector(timelock.schedule.selector, target, uint256(0), data, salt)
        );
        assertTrue(!sameSaltSuccess, "expired operation must block re-schedule with same salt");

        // Fresh salt always succeeds
        bytes32 freshSalt = keccak256("adversarial-op-salt-fresh");
        VM.prank(PROPOSER);
        bytes32 freshOpId = timelock.schedule(target, 0, data, freshSalt);
        assertTrue(timelock.isOperationPending(freshOpId), "different salt should create independent schedule entry");

        // Cancel the expired operation - this is allowed (still counts as pending in storage)
        VM.prank(CANCELLER);
        timelock.cancel(target, 0, data, salt);
        assertEq(timelock.operationTimestamps(opId), 0, "cancel should clear the storage slot");

        // Now the original salt can be reused
        VM.prank(PROPOSER);
        bytes32 reusedOpId = timelock.schedule(target, 0, data, salt);
        assertTrue(timelock.isOperationPending(reusedOpId), "slot cleared by cancel should allow re-scheduling with same salt");
    }

    // ================================================================
    // D. Control plane overlap: migration freeze survives emergency
    // ================================================================

    /// A migration-plane deposit freeze and an emergency-plane pause are independent flags.
    /// Lifting the emergency pause must not silently clear the migration freeze.
    function testMigrationFreezeAndEmergencyPauseAreIndependent() public {
        _purchase(INVESTOR, 10_000 * 1e6);

        // Set migration freeze (deposit control plane)
        distributor.setMigrationFreeze(true, false);
        assertTrue(distributor.depositsFrozenForMigration(), "deposits should be migration-frozen");
        assertTrue(!distributor.paused(), "distributor should not be paused yet");

        // Emergency activates and pauses the distributor (emergency control plane)
        emergencyController.activateDistributorIncidentPosture();
        assertTrue(distributor.paused(), "distributor should be paused by emergency posture");
        assertTrue(distributor.depositsFrozenForMigration(), "migration freeze must survive emergency activation");

        // Owner lifts the emergency pause
        distributor.unpause();
        assertTrue(!distributor.paused(), "distributor should be unpaused after owner clears emergency");

        // Migration freeze must still be in force - deposit attempt must fail
        stable.approve(address(distributor), 200 * 1e6);
        (bool frozenAfterEmergency,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                200 * 1e6,
                "2026-ADV-A",
                "Post-emergency frozen deposit",
                REPORT_URI,
                keccak256("adv-frozen-a")
            )
        );
        assertTrue(!frozenAfterEmergency, "migration freeze should remain active after emergency lift - deposit must fail");

        // Clearing the migration freeze restores normal operation
        distributor.setMigrationFreeze(false, false);
        stable.approve(address(distributor), 200 * 1e6);
        distributor.depositRevenue(200 * 1e6, "2026-ADV-B", "Post-freeze deposit", REPORT_URI, keccak256("adv-unfrozen-b"));
    }

    /// Full-system emergency posture activates several control flags simultaneously.
    /// After the emergency is resolved, any migration freezes that were already set must persist -
    /// the emergency resolution path must not silently undo migration discipline.
    function testEmergencyResolutionDoesNotUnwindMigrationFreeze() public {
        _purchase(INVESTOR, 5_000 * 1e6);

        // Pre-condition: both distributor and vault are migration-frozen
        distributor.setMigrationFreeze(true, true);
        vault.setMigrationFreeze(true, true);

        // Activate full stop - overlays emergency freezes on top of migration freezes
        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateFullStop();

        assertTrue(distributor.paused(), "distributor paused by full stop");
        assertTrue(vault.paused(), "vault paused by full stop");
        assertTrue(distributor.depositsFrozenForMigration(), "distributor migration freeze survives full stop");
        assertTrue(vault.fundingFrozenForMigration(), "vault migration freeze survives full stop");

        // Resolve emergency: unpause both modules
        distributor.unpause();
        vault.unpause();

        // Verify migration freeze flags are untouched by emergency resolution
        assertTrue(distributor.depositsFrozenForMigration(), "distributor deposit freeze must persist after emergency resolution");
        assertTrue(distributor.claimsFrozenForMigration(), "distributor claims freeze must persist after emergency resolution");
        assertTrue(vault.fundingFrozenForMigration(), "vault funding freeze must persist after emergency resolution");
        assertTrue(vault.redemptionFrozenForMigration(), "vault redemption freeze must persist after emergency resolution");
    }

    // ================================================================
    // E. Migration replay prevention
    // ================================================================

    /// Calling finalizeMigration on an already-finalized legacy module must revert.
    /// This prevents any replay of the finalization state transition.
    function testFinalizeMigrationReplayIsRejected() public {
        MigrationCoordinator coordinator = new MigrationCoordinator(address(this));

        // Register the real distributor and a successor stub
        DistributorSuccessorStub successor = new DistributorSuccessorStub();
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributor), true);
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(successor), false);

        // Wire migration coordinator so the distributor accepts freeze calls from the coordinator
        distributor.setMigrationCoordinator(address(coordinator));

        // Deprecate and set cutoff
        uint256 cutoff = block.timestamp + 2 days;
        coordinator.deprecateModule(address(distributor), address(successor), cutoff, "ipfs://steam/migration/dist-v2.json");

        // Transition: switch active, freeze deposits, warp past cutoff
        coordinator.setActiveModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(successor));
        coordinator.setRevenueDistributorMigrationFreeze(address(distributor), true, false);
        VM.warp(cutoff);

        // First finalization: must succeed
        coordinator.finalizeMigration(address(distributor), "ipfs://steam/migration/dist-v2-finalized.json");
        assertTrue(coordinator.migrationFinalized(address(distributor)), "first finalization should succeed");

        // Replay: must fail
        (bool replaySuccess,) = address(coordinator).call(
            abi.encodeWithSelector(
                coordinator.finalizeMigration.selector,
                address(distributor),
                "ipfs://steam/migration/dist-v2-replay.json"
            )
        );
        assertTrue(!replaySuccess, "finalizeMigration replay should be rejected");
    }

    // ================================================================
    // F. Settlement asset policy mid-change
    // ================================================================

    /// An order signed while a settlement asset is allowed must become unexecutable
    /// the instant that asset is removed from the allowlist - even if the order is
    /// otherwise valid and the maker has sufficient balance.
    function testSettlementAssetRemovalBlocksPreSignedOrder() public {
        MarketTypes.MakerOrder memory order = _sellOrder(1_000 * 1e18, address(0), block.timestamp + 1 days, 300);
        bytes memory sig = _sign(order, SELLER_PK);
        bytes32 orderHash = marketOrderBook.hashOrder(order);

        // Partially fill to prove the order was once valid
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig, 200 * 1e18, 2_000_000, INVESTOR_TWO, address(0));
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 200 * 1e18, "initial partial fill failed");

        // Remove settlement asset from allowlist
        marketRiskControls.setSettlementAssetAllowed(address(stable), false);

        // Remaining fill must now fail
        VM.prank(INVESTOR_TWO);
        (bool blockedSuccess,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 300 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!blockedSuccess, "order with removed settlement asset should be blocked");
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 200 * 1e18, "blocked fill should not advance fill state");

        // Re-allow: remaining fill resumes normally
        marketRiskControls.setSettlementAssetAllowed(address(stable), true);
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig, 300 * 1e18, 2_000_000, INVESTOR_TWO, address(0));
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 500 * 1e18, "fill should resume after re-allow");
    }

    // ================================================================
    // G. Migration freeze + venue execution cross
    // ================================================================

    /// When the secondary trading venue is migration-frozen (market closed via coordinator),
    /// new listings must fail, but existing listings should still allow seller cancellation
    /// (unwind path remains open).
    function testMigrationFrozenVenueBlocksNewListingsButAllowsCancellation() public {
        // Create a listing before freeze
        _purchase(INVESTOR, 10_000 * 1e6);
        VM.startPrank(INVESTOR);
        token.approve(address(secondaryVenue), 1_000 * 1e18);
        uint256 listingId = secondaryVenue.createListing(
            1_000 * 1e18, 2_000_000, block.timestamp + 7 days, INVESTOR
        );
        VM.stopPrank();

        // Freeze venue via migration coordinator
        MigrationCoordinator coordinator = new MigrationCoordinator(address(this));
        secondaryVenue.setMigrationCoordinator(address(coordinator));
        coordinator.registerModule(coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenue), true);
        coordinator.setSecondaryVenueMigrationStatus(address(secondaryVenue), true);

        assertTrue(secondaryVenue.marketClosed(), "venue should be closed after migration freeze");

        // New listing must fail
        VM.startPrank(INVESTOR);
        token.approve(address(secondaryVenue), 500 * 1e18);
        (bool newListingSuccess,) = address(secondaryVenue).call(
            abi.encodeWithSelector(
                secondaryVenue.createListing.selector, 500 * 1e18, 2_000_000, block.timestamp + 7 days, INVESTOR
            )
        );
        VM.stopPrank();
        assertTrue(!newListingSuccess, "new listing should fail on migration-frozen venue");

        // New purchase must fail
        VM.startPrank(INVESTOR_TWO);
        stable.approve(address(secondaryVenue), 100_000 * 1e6);
        (bool purchaseSuccess,) = address(secondaryVenue).call(
            abi.encodeWithSelector(secondaryVenue.purchase.selector, listingId, 100 * 1e18, INVESTOR_TWO)
        );
        VM.stopPrank();
        assertTrue(!purchaseSuccess, "purchase should fail on migration-frozen venue");

        // Seller can still cancel their existing listing (unwind path)
        VM.prank(INVESTOR);
        secondaryVenue.cancelListing(listingId);

        (,,,,, bool active) = secondaryVenue.listingState(listingId);
        assertTrue(!active, "cancelled listing should be inactive");
    }

    // ================================================================
    // H. Role misconfiguration / revocation
    // ================================================================

    /// Revoking the revenue operator role immediately blocks deposits from that address.
    /// The owner can still deposit, proving role separation.
    function testRevokedRevenueOperatorCannotDeposit() public {
        _purchase(INVESTOR, 10_000 * 1e6);

        // Operator can deposit before revocation
        stable.mint(OPERATOR, 500 * 1e6);
        VM.startPrank(OPERATOR);
        stable.approve(address(distributor), 500 * 1e6);
        distributor.depositRevenue(500 * 1e6, "2026-ROLE-A", "Pre-revoke deposit", REPORT_URI, keccak256("role-a"));
        VM.stopPrank();

        // Revoke operator
        distributor.setRevenueOperator(address(0));

        // Same operator now fails
        stable.mint(OPERATOR, 500 * 1e6);
        VM.startPrank(OPERATOR);
        stable.approve(address(distributor), 500 * 1e6);
        (bool revokedDepositSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                500 * 1e6, "2026-ROLE-B", "Post-revoke deposit", REPORT_URI, keccak256("role-b")
            )
        );
        VM.stopPrank();
        assertTrue(!revokedDepositSuccess, "revoked operator deposit should fail immediately");

        // Owner can still deposit (proves role separation, not total lockout)
        stable.approve(address(distributor), 200 * 1e6);
        distributor.depositRevenue(200 * 1e6, "2026-ROLE-C", "Owner deposit after revoke", REPORT_URI, keccak256("role-c"));
    }

    /// Revoking the market admin role from matching engine immediately blocks
    /// market close/open toggling, while the owner retains full control.
    function testRevokedMarketAdminCannotToggleMarketState() public {
        address marketAdmin = address(0xF100);
        marketMatchingEngine.setMarketAdmin(marketAdmin);

        // Market admin can close
        VM.prank(marketAdmin);
        marketMatchingEngine.setMarketClosed(true);
        assertTrue(marketMatchingEngine.marketClosed(), "admin should close market");

        // Revoke market admin
        marketMatchingEngine.setMarketAdmin(address(0));

        // Former admin cannot reopen
        VM.prank(marketAdmin);
        (bool reopenSuccess,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(marketMatchingEngine.setMarketClosed.selector, false)
        );
        assertTrue(!reopenSuccess, "revoked market admin should not reopen market");

        // Owner can still reopen
        marketMatchingEngine.setMarketClosed(false);
        assertTrue(!marketMatchingEngine.marketClosed(), "owner should be able to reopen market");
    }

    /// Revoking the emergency operator blocks further emergency posture activations.
    function testRevokedEmergencyOperatorCannotActivatePosture() public {
        // Emergency operator can activate posture
        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateDistributorIncidentPosture();
        assertTrue(distributor.paused(), "emergency operator should pause distributor");
        distributor.unpause();

        // Revoke emergency operator
        emergencyController.setEmergencyOperator(address(0));

        // Former operator cannot activate
        VM.prank(EMERGENCY_OPERATOR);
        (bool postureSuccess,) = address(emergencyController).call(
            abi.encodeWithSelector(emergencyController.activateFullStop.selector)
        );
        assertTrue(!postureSuccess, "revoked emergency operator should not activate postures");
    }

    // ================================================================
    // I. Governance queue / cancel / expire race conditions
    // ================================================================

    /// A proposer schedules, then canceller cancels, then proposer re-schedules with same salt:
    /// execution must only succeed after the second schedule's delay, not based on the first.
    function testGovernanceCancelAndRescheduleRaceRespectsNewDelay() public {
        bytes32 salt = keccak256("race-salt");
        bytes memory payload = abi.encodeWithSignature("nonExistent()");
        bytes32 opId = timelock.hashOperation(address(this), 0, payload, salt);

        // Schedule
        VM.prank(PROPOSER);
        timelock.schedule(address(this), 0, payload, salt);
        assertTrue(timelock.operationTimestamps(opId) > 0, "should be scheduled");

        // Advance partway (not yet ready)
        VM.warp(block.timestamp + 30 minutes);

        // Cancel
        VM.prank(CANCELLER);
        timelock.cancel(address(this), 0, payload, salt);
        assertEq(timelock.operationTimestamps(opId), 0, "should be cleared after cancel");

        // Re-schedule with same salt
        VM.prank(PROPOSER);
        timelock.schedule(address(this), 0, payload, salt);
        uint256 newTimestamp = timelock.operationTimestamps(opId);

        // Attempt execute immediately (should fail -- new delay not met)
        VM.prank(EXECUTOR);
        (bool earlyExecOk,) = address(timelock).call(
            abi.encodeWithSelector(timelock.execute.selector, address(this), 0, payload, salt)
        );
        assertTrue(!earlyExecOk, "execution before new delay should fail");

        // Advance past new delay
        VM.warp(newTimestamp);
        VM.prank(EXECUTOR);
        timelock.execute(address(this), 0, payload, salt);
        assertEq(timelock.operationTimestamps(opId), 1, "should be marked executed");
    }

    /// Two operations with the same target but different salts must be independent.
    function testGovernanceConcurrentOperationsAreIndependent() public {
        bytes memory payload = abi.encodeWithSignature("nonExistent()");
        bytes32 saltA = keccak256("concurrent-A");
        bytes32 saltB = keccak256("concurrent-B");

        VM.prank(PROPOSER);
        timelock.schedule(address(this), 0, payload, saltA);
        VM.prank(PROPOSER);
        timelock.schedule(address(this), 0, payload, saltB);

        // Cancel A
        VM.prank(CANCELLER);
        timelock.cancel(address(this), 0, payload, saltA);

        // B should still be pending
        bytes32 opIdB = timelock.hashOperation(address(this), 0, payload, saltB);
        assertTrue(timelock.operationTimestamps(opIdB) > 1, "operation B should still be pending");

        // Advance and execute B
        VM.warp(block.timestamp + 1 hours);
        VM.prank(EXECUTOR);
        timelock.execute(address(this), 0, payload, saltB);
        assertEq(timelock.operationTimestamps(opIdB), 1, "B should be executed");

        // A cannot be executed (was cancelled)
        VM.prank(EXECUTOR);
        (bool aExecOk,) = address(timelock).call(
            abi.encodeWithSelector(timelock.execute.selector, address(this), 0, payload, saltA)
        );
        assertTrue(!aExecOk, "cancelled operation A should not be executable");
    }

    // ================================================================
    // J. Market halt + stale order boundary
    // ================================================================

    /// An order created before a halt, partially filled before the halt, must not fill during halt,
    /// but resumes filling after the halt is lifted.
    function testPartialFillAcrossHaltBoundary() public {
        uint256 totalAmount = 2_000 * 1e18;
        MarketTypes.MakerOrder memory order = _sellOrder(totalAmount, address(0), block.timestamp + 1 days, 700);
        bytes memory sig = _sign(order, SELLER_PK);

        // Partial fill before halt
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0));

        bytes32 orderHash = marketOrderBook.hashOrder(order);
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 500 * 1e18, "should have partial fill");

        // Halt trading
        marketRiskControls.setTradingHalted(true);

        // Attempt fill during halt
        sig = _sign(order, SELLER_PK);
        VM.prank(INVESTOR_TWO);
        (bool haltedFillOk,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!haltedFillOk, "fill during halt should fail");

        // Resume trading and fill
        marketRiskControls.setTradingHalted(false);
        sig = _sign(order, SELLER_PK);
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0));
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 1_000 * 1e18, "should have 1000 filled after resume");
    }

    // ================================================================
    // K. Migration freeze + matching execution cross
    // ================================================================

    /// Migration-closing the matching engine must block new order execution, even for pre-signed orders.
    function testMigrationFreezeOnMatchingEngineBlocksPreSignedOrderExecution() public {
        MarketTypes.MakerOrder memory order = _sellOrder(1_000 * 1e18, address(0), block.timestamp + 1 days, 800);
        bytes memory sig = _sign(order, SELLER_PK);

        // Migration-close the matching engine
        MigrationCoordinator coord = new MigrationCoordinator(address(this));
        marketMatchingEngine.setMigrationCoordinator(address(coord));
        coord.registerModule(coord.MODULE_MATCHING_ENGINE(), address(marketMatchingEngine), true);
        coord.setMatchingEngineMigrationStatus(address(marketMatchingEngine), true);

        // Attempt execution with pre-signed order
        VM.prank(INVESTOR_TWO);
        (bool execOk,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!execOk, "migration-frozen matching engine should reject execution");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should be closed");
    }

    // ================================================================
    // L. Settlement asset policy change + pre-signed stale order
    // ================================================================

    /// Removing and re-adding a settlement asset clears any cached allowance assumptions.
    /// A pre-signed order with the removed asset must fail, then succeed after re-adding.
    function testSettlementAssetRemovalAndReadditionAffectsOrderExecution() public {
        MarketTypes.MakerOrder memory order = _sellOrder(500 * 1e18, address(0), block.timestamp + 1 days, 900);
        bytes memory sig = _sign(order, SELLER_PK);

        // Remove stable from allowed settlement assets
        marketRiskControls.setSettlementAssetAllowed(address(stable), false);

        // Attempt -- should fail
        VM.prank(INVESTOR_TWO);
        (bool removedOk,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!removedOk, "removed settlement asset should block execution");

        // Re-add
        marketRiskControls.setSettlementAssetAllowed(address(stable), true);

        // Same pre-signed order should now work
        sig = _sign(order, SELLER_PK);
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig, 500 * 1e18, 2_000_000, INVESTOR_TWO, address(0));

        bytes32 orderHash = marketOrderBook.hashOrder(order);
        assertEq(marketOrderBook.filledTokenAmount(orderHash), 500 * 1e18, "should fill after re-add");
    }

    // ================================================================
    // M. Partial fill overshoot across multiple calls
    // ================================================================

    /// Two near-simultaneous fills that together exceed the order total: one must succeed, the second must fail.
    function testMultiCallOverfillIsRejected() public {
        uint256 totalAmount = 1_000 * 1e18;
        MarketTypes.MakerOrder memory order = _sellOrder(totalAmount, address(0), block.timestamp + 1 days, 950);
        bytes memory sig1 = _sign(order, SELLER_PK);

        // First fill: 600
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig1, 600 * 1e18, 2_000_000, INVESTOR_TWO, address(0));

        // Second fill: 600 (should fail, only 400 remaining)
        bytes memory sig2 = _sign(order, SELLER_PK);
        VM.prank(INVESTOR_TWO);
        (bool overfillOk,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(
                marketMatchingEngine.executeOrder.selector, order, sig2, 600 * 1e18, 2_000_000, INVESTOR_TWO, address(0)
            )
        );
        assertTrue(!overfillOk, "overfill across two calls should be rejected");

        // Exact remaining should succeed
        bytes memory sig3 = _sign(order, SELLER_PK);
        VM.prank(INVESTOR_TWO);
        marketMatchingEngine.executeOrder(order, sig3, 400 * 1e18, 2_000_000, INVESTOR_TWO, address(0));

        bytes32 orderHash = marketOrderBook.hashOrder(order);
        assertEq(marketOrderBook.filledTokenAmount(orderHash), totalAmount, "should be exactly filled");
    }

    // ================================================================
    // Helpers
    // ================================================================

    function _sellOrder(uint256 total, address authorizedTaker, uint256 expiry, uint256 nonce)
        internal
        view
        returns (MarketTypes.MakerOrder memory)
    {
        return MarketTypes.MakerOrder({
            maker: seller,
            authorizedTaker: authorizedTaker,
            productToken: address(token),
            settlementToken: address(stable),
            totalTokenAmount: total,
            limitPrice: 2_000_000,
            minFillAmount: 1,
            expiry: expiry,
            nonce: nonce,
            maxFeeBps: 200,
            side: MarketTypes.Side.SELL,
            orderClass: STANDARD_ORDER_CLASS
        });
    }

    function _sign(MarketTypes.MakerOrder memory order, uint256 privateKey) internal returns (bytes memory) {
        bytes32 digest = marketOrderBook.hashOrder(order);
        (uint8 v, bytes32 r, bytes32 s) = VM.sign(privateKey, digest);
        return abi.encodePacked(r, s, v);
    }

    // Fallback so the timelock test can use address(this) as a governance target
    fallback(bytes calldata) external returns (bytes memory) {
        return "";
    }
}

/// @dev Minimal revenue distributor successor stub for the finalization replay test.
contract DistributorSuccessorStub {
    bool public depositsFrozenForMigration;
    bool public claimsFrozenForMigration;

    function setMigrationFreeze(bool freezeDeposits, bool freezeClaims) external {
        depositsFrozenForMigration = freezeDeposits;
        claimsFrozenForMigration = freezeClaims;
    }
}
