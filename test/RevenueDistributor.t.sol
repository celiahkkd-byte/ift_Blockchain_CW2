// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract RevenueDistributorTest is SystemTestBase {
    function testRevenueDepositAndClaimUseCirculatingSupplyOnly() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        _depositRevenueFromOwner(1_000 * 1e6, "2026-04", "April net cash flow", REPORT_HASH);

        assertEq(distributor.claimableSupply(), 100_000 * 1e18, "eligible supply mismatch");
        assertApproxEq(distributor.withdrawableRevenueOf(INVESTOR), 1_000 * 1e6, 1, "investor claim mismatch");
        assertEq(distributor.withdrawableRevenueOf(TREASURY), 0, "treasury should not accrue claims");
        assertEq(distributor.withdrawableRevenueOf(address(pool)), 0, "sale pool should not accrue claims");

        uint256 stableBefore = stable.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        distributor.claimRevenue();
        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertApproxEq(stableAfter - stableBefore, 1_000 * 1e6, 1, "claim transfer mismatch");
        assertApproxEq(distributor.totalRevenueClaimed(), 1_000 * 1e6, 1, "claimed tracker mismatch");
    }

    function testRevenueOperatorCanDepositWithDisclosureMetadata() public {
        _purchase(INVESTOR, 50_000 * 1e6);
        _depositRevenueFromOperator(500 * 1e6, "2026-05", "May net cash flow", keccak256("2026-05-report"));

        (
            uint256 amount,
            uint256 timestamp,
            string memory periodLabel,
            string memory distributionMemo,
            string memory reportURI,
            bytes32 reportHash
        ) = distributor.distributionAt(0);

        assertEq(amount, 500 * 1e6, "distribution amount mismatch");
        assertTrue(timestamp > 0, "timestamp missing");
        assertEq(periodLabel, "2026-05", "period mismatch");
        assertEq(distributionMemo, "May net cash flow", "memo mismatch");
        assertEq(reportURI, REPORT_URI, "report uri mismatch");
        assertEq(reportHash, keccak256("2026-05-report"), "report hash mismatch");
    }

    function testDistributionFailsWhenNoCirculatingSupplyExists() public {
        stable.approve(address(distributor), 100 * 1e6);
        (bool success,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                100 * 1e6,
                "2026-04",
                "No circulating holders",
                REPORT_URI,
                REPORT_HASH
            )
        );

        assertTrue(!success, "deposit should fail when eligible supply is zero");
    }

    function testCanonicalPeriodLabelRejectsPaddedWhitespace() public {
        _purchase(INVESTOR, 10_000 * 1e6);
        stable.approve(address(distributor), 100 * 1e6);

        (bool success,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                100 * 1e6,
                "2026-Q1 ",
                "Whitespace padded period",
                REPORT_URI,
                REPORT_HASH
            )
        );

        assertTrue(!success, "padded period label should fail");
    }

    function testExplicitReportHashAlgorithmCanBeRecorded() public {
        _purchase(INVESTOR, 10_000 * 1e6);
        stable.approve(address(distributor), 100 * 1e6);
        distributor.depositRevenueWithHashAlgorithm(
            100 * 1e6,
            "2026-Q2",
            "SHA256 tagged report",
            REPORT_URI,
            bytes32(uint256(123)),
            RevenueDistributor.ReportHashAlgorithm.SHA256
        );

        assertEq(
            uint256(distributor.distributionHashAlgorithmAt(0)),
            uint256(RevenueDistributor.ReportHashAlgorithm.SHA256),
            "report hash algorithm mismatch"
        );
    }

    function testRevenueOperatorUpdateRevokesOldOperatorAndEnablesNewOperator() public {
        _purchase(INVESTOR, 50_000 * 1e6);
        distributor.setRevenueOperator(EXTERNAL_RECIPIENT);
        stable.mint(EXTERNAL_RECIPIENT, 500 * 1e6);

        VM.startPrank(OPERATOR);
        stable.approve(address(distributor), 100 * 1e6);
        (bool oldOperatorSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                100 * 1e6,
                "2026-05A",
                "Old operator attempt",
                REPORT_URI,
                keccak256("2026-05A-report")
            )
        );
        VM.stopPrank();

        assertTrue(!oldOperatorSuccess, "old operator should lose deposit authority");

        VM.startPrank(EXTERNAL_RECIPIENT);
        stable.approve(address(distributor), 100 * 1e6);
        distributor.depositRevenue(
            100 * 1e6, "2026-05B", "Updated operator deposit", REPORT_URI, keccak256("2026-05B-report")
        );
        VM.stopPrank();

        (uint256 amount,,,,,) = distributor.distributionAt(0);
        assertEq(amount, 100 * 1e6, "new operator deposit mismatch");
    }

    function testDistributionAdminCanUpdateRevenuePolicy() public {
        distributor.setDistributionAdmin(DISTRIBUTION_ADMIN);

        VM.prank(DISTRIBUTION_ADMIN);
        distributor.setRevenueOperator(EXTERNAL_RECIPIENT);
        VM.prank(DISTRIBUTION_ADMIN);
        distributor.setHolderRevenueShareBps(8_000);
        VM.warp(block.timestamp + distributor.governanceDelay());
        distributor.executeHolderRevenueShareBpsUpdate();
        VM.prank(DISTRIBUTION_ADMIN);
        distributor.setResidualRevenueRecipient(RESIDUAL_RECIPIENT);
        VM.warp(block.timestamp + distributor.governanceDelay());
        distributor.executeResidualRevenueRecipientUpdate();

        assertEq(distributor.revenueOperator(), EXTERNAL_RECIPIENT, "distribution admin operator mismatch");
        assertEq(distributor.holderRevenueShareBps(), 8_000, "distribution admin share mismatch");
        assertEq(distributor.residualRevenueRecipient(), RESIDUAL_RECIPIENT, "distribution admin recipient mismatch");
    }

    function testGrossRevenueSplitRoutesResidualOutsideClaimPool() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        _queueAndExecuteHolderRevenueShareUpdate(7_000);
        _queueAndExecuteResidualRevenueRecipientUpdate(RESIDUAL_RECIPIENT);

        uint256 residualRecipientBefore = stable.balanceOf(RESIDUAL_RECIPIENT);
        (uint256 holderAmount, uint256 residualAmount) =
            _depositGrossRevenue(1_000 * 1e6, "2026-06", "June gross cash flow", keccak256("2026-06-report"));

        assertEq(holderAmount, 700 * 1e6, "holder amount mismatch");
        assertEq(residualAmount, 300 * 1e6, "residual amount mismatch");
        assertEq(distributor.totalGrossRevenueReported(), 1_000 * 1e6, "gross tracker mismatch");
        assertEq(distributor.totalRevenueDeposited(), 700 * 1e6, "holder revenue tracker mismatch");
        assertEq(distributor.totalResidualRevenueAllocated(), 300 * 1e6, "residual tracker mismatch");
        assertEq(
            stable.balanceOf(RESIDUAL_RECIPIENT) - residualRecipientBefore,
            300 * 1e6,
            "residual transfer mismatch"
        );
        assertApproxEq(distributor.withdrawableRevenueOf(INVESTOR), 700 * 1e6, 1, "holder claim mismatch");
        assertEq(distributor.payoutTokenAvailableForClaims(), 700 * 1e6, "claims liquidity mismatch");
    }

    function testResidualRevenueRecipientUpdateChangesResidualRouting() public {
        address newResidualRecipient = address(0xA551);

        _purchase(INVESTOR, 100_000 * 1e6);
        _queueAndExecuteHolderRevenueShareUpdate(7_000);
        _queueAndExecuteResidualRevenueRecipientUpdate(newResidualRecipient);

        uint256 oldRecipientBefore = stable.balanceOf(RESIDUAL_RECIPIENT);
        uint256 newRecipientBefore = stable.balanceOf(newResidualRecipient);

        (uint256 holderAmount, uint256 residualAmount) =
            _depositGrossRevenue(1_000 * 1e6, "2026-06B", "Recipient update test", keccak256("2026-06B-report"));

        assertEq(holderAmount, 700 * 1e6, "holder amount mismatch");
        assertEq(residualAmount, 300 * 1e6, "residual amount mismatch");
        assertEq(stable.balanceOf(RESIDUAL_RECIPIENT), oldRecipientBefore, "old recipient should not receive residual");
        assertEq(
            stable.balanceOf(newResidualRecipient) - newRecipientBefore,
            300 * 1e6,
            "new residual recipient mismatch"
        );
    }

    function testHolderRevenueShareUpdateIsTimelocked() public {
        _configureTimedDistributorGovernance(1 days);

        distributor.setHolderRevenueShareBps(8_000);
        assertEq(distributor.holderRevenueShareBps(), 10_000, "share should not update immediately");

        (bool earlySuccess,) =
            address(distributor).call(abi.encodeWithSelector(distributor.executeHolderRevenueShareBpsUpdate.selector));
        assertTrue(!earlySuccess, "share update should not execute before delay");

        VM.warp(block.timestamp + 1 days);
        distributor.executeHolderRevenueShareBpsUpdate();
        assertEq(distributor.holderRevenueShareBps(), 8_000, "share should update after delay");
    }

    function testResidualRevenueRecipientUpdateIsTimelocked() public {
        _configureTimedDistributorGovernance(1 days);

        distributor.setResidualRevenueRecipient(EXTERNAL_RECIPIENT);
        assertEq(distributor.residualRevenueRecipient(), TREASURY, "recipient should not update immediately");

        (bool earlySuccess,) = address(distributor).call(
            abi.encodeWithSelector(distributor.executeResidualRevenueRecipientUpdate.selector)
        );
        assertTrue(!earlySuccess, "recipient update should not execute before delay");

        VM.warp(block.timestamp + 1 days);
        distributor.executeResidualRevenueRecipientUpdate();
        assertEq(distributor.residualRevenueRecipient(), EXTERNAL_RECIPIENT, "recipient should update after delay");
    }

    function testDistributorGovernanceDelayCannotBeReducedBelowMinimum() public {
        (bool success,) = address(distributor).call(abi.encodeWithSelector(distributor.setGovernanceDelay.selector, 3599));
        assertTrue(!success, "distributor governance delay below minimum should fail");
        assertEq(
            distributor.governanceDelay(), MIN_TEST_GOVERNANCE_DELAY, "distributor governance delay should remain unchanged"
        );
    }

    function testDistributorRecoveryDelayCannotBeReducedBelowMinimum() public {
        (bool success,) = address(distributor).call(abi.encodeWithSelector(distributor.setRecoveryDelay.selector, 12 hours));
        assertTrue(!success, "distributor recovery delay below minimum should fail");
        assertEq(distributor.recoveryDelay(), 3 days, "default recovery delay should remain unchanged");
    }

    function testDuplicateDistributionPeriodIsRejected() public {
        _purchase(INVESTOR, 10_000 * 1e6);
        _depositRevenueFromOwner(100 * 1e6, "2026-07", "July net cash flow", keccak256("2026-07-report"));

        stable.approve(address(distributor), 100 * 1e6);
        (bool success,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                100 * 1e6,
                "2026-07",
                "Duplicate July cash flow",
                REPORT_URI,
                keccak256("2026-07b-report")
            )
        );

        assertTrue(!success, "duplicate period should fail");
    }

    function testHashOnlyRevenueProofIsAccepted() public {
        _purchase(INVESTOR, 10_000 * 1e6);
        bytes32 hashOnlyProof = keccak256("2026-08-report");

        stable.approve(address(distributor), 250 * 1e6);
        distributor.depositRevenue(250 * 1e6, "2026-08", "August net cash flow", "", hashOnlyProof);

        (
            uint256 amount,
            uint256 timestamp,
            string memory periodLabel,
            string memory distributionMemo,
            string memory reportURI,
            bytes32 reportHash
        ) = distributor.distributionAt(0);

        assertEq(amount, 250 * 1e6, "distribution amount mismatch");
        assertTrue(timestamp > 0, "timestamp missing");
        assertEq(periodLabel, "2026-08", "period mismatch");
        assertEq(distributionMemo, "August net cash flow", "memo mismatch");
        assertEq(reportURI, "", "report uri should be empty");
        assertEq(reportHash, hashOnlyProof, "hash-only proof mismatch");
    }

    function testTransferAfterDistributionDoesNotGrantPastClaimsToNewHolder() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        _depositRevenueFromOwner(1_000 * 1e6, "2026-09", "September net cash flow", keccak256("2026-09-report"));

        VM.prank(INVESTOR);
        assertTrue(token.transfer(INVESTOR_TWO, 40_000 * 1e18), "post-distribution transfer failed");

        assertApproxEq(distributor.withdrawableRevenueOf(INVESTOR), 1_000 * 1e6, 1, "original holder should retain prior claim");
        assertEq(distributor.withdrawableRevenueOf(INVESTOR_TWO), 0, "new holder should not receive past-period claim");
    }

    function testExcludedSecondaryMarketVenueDoesNotAccrueClaims() public {
        address ammPool = address(0xA550);

        _purchase(INVESTOR, 100_000 * 1e6);
        distributor.setSecondaryMarketVenueExcluded(ammPool, true);

        VM.prank(INVESTOR);
        assertTrue(token.transfer(ammPool, 40_000 * 1e18), "transfer to amm pool failed");

        assertEq(distributor.claimableSupply(), 60_000 * 1e18, "excluded venue should reduce claimable supply");
        assertEq(distributor.withdrawableRevenueOf(ammPool), 0, "excluded venue should not accrue claims");

        _depositRevenueFromOwner(600 * 1e6, "2026-09B", "AMM excluded venue distribution", keccak256("2026-09B-report"));

        assertApproxEq(distributor.withdrawableRevenueOf(INVESTOR), 600 * 1e6, 1, "remaining investor inventory should accrue");
        assertEq(distributor.withdrawableRevenueOf(ammPool), 0, "excluded venue should still have no claim");
    }

    function testClaimsCannotExceedFundedDistributionLiquidity() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        _depositRevenueFromOwner(1_000 * 1e6, "2026-10", "October net cash flow", keccak256("2026-10-report"));

        _simulateDistributorOutflow(950 * 1e6);

        assertEq(distributor.payoutTokenAvailableForClaims(), 50 * 1e6, "claims liquidity mismatch");

        VM.prank(INVESTOR);
        (bool success,) = address(distributor).call(abi.encodeWithSelector(distributor.claimRevenue.selector));
        assertTrue(!success, "claim should fail when distributor liquidity is insufficient");
    }

    function testEmergencyGuardianCanPauseDistributor() public {
        _purchase(INVESTOR, 10_000 * 1e6);
        distributor.setEmergencyGuardian(DISTRIBUTOR_GUARDIAN);

        VM.prank(DISTRIBUTOR_GUARDIAN);
        distributor.pause();
        assertTrue(distributor.paused(), "guardian pause failed");

        stable.approve(address(distributor), 100 * 1e6);
        (bool depositSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                100 * 1e6,
                "2026-11A",
                "Paused deposit",
                REPORT_URI,
                keccak256("2026-11A-report")
            )
        );
        assertTrue(!depositSuccess, "deposit should fail while paused");

        VM.prank(DISTRIBUTOR_GUARDIAN);
        (bool unpauseSuccess,) = address(distributor).call(abi.encodeWithSelector(distributor.unpause.selector));
        assertTrue(!unpauseSuccess, "guardian should not unpause");

        distributor.unpause();
        assertTrue(!distributor.paused(), "owner unpause failed");
    }

    function testGrossRevenueDepositEnforcesAccessControlPauseAndMigrationFreeze() public {
        _purchase(INVESTOR, 50_000 * 1e6);

        // unauthorized caller cannot deposit gross revenue
        assertTrue(stable.transfer(INVESTOR, 100 * 1e6), "stable transfer to investor failed");
        VM.startPrank(INVESTOR);
        stable.approve(address(distributor), 100 * 1e6);
        (bool unauthorizedSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositGrossRevenue.selector,
                100 * 1e6, "2026-11G-unauth", "Unauthorized gross deposit", REPORT_URI, keccak256("2026-11G-unauth")
            )
        );
        VM.stopPrank();
        assertTrue(!unauthorizedSuccess, "unauthorized caller should not deposit gross revenue");

        // revenue operator can deposit gross revenue
        stable.mint(OPERATOR, 500 * 1e6);
        VM.startPrank(OPERATOR);
        stable.approve(address(distributor), 500 * 1e6);
        (bool operatorSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositGrossRevenue.selector,
                500 * 1e6, "2026-11G-op", "Operator gross deposit", REPORT_URI, keccak256("2026-11G-op")
            )
        );
        VM.stopPrank();
        assertTrue(operatorSuccess, "revenue operator should be allowed to deposit gross revenue");

        // paused distributor blocks depositGrossRevenue
        distributor.setEmergencyGuardian(DISTRIBUTOR_GUARDIAN);
        VM.prank(DISTRIBUTOR_GUARDIAN);
        distributor.pause();
        stable.approve(address(distributor), 200 * 1e6);
        (bool pausedSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositGrossRevenue.selector,
                200 * 1e6, "2026-11G-paused", "Paused gross deposit", REPORT_URI, keccak256("2026-11G-paused")
            )
        );
        assertTrue(!pausedSuccess, "paused distributor should block depositGrossRevenue");
        distributor.unpause();

        // migration freeze blocks depositGrossRevenue
        distributor.setMigrationFreeze(true, false);
        stable.approve(address(distributor), 200 * 1e6);
        (bool frozenSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositGrossRevenue.selector,
                200 * 1e6, "2026-11G-frozen", "Frozen gross deposit", REPORT_URI, keccak256("2026-11G-frozen")
            )
        );
        assertTrue(!frozenSuccess, "migration-frozen distributor should block depositGrossRevenue");
        distributor.setMigrationFreeze(false, false);

        // owner can deposit gross revenue after freeze is lifted
        stable.approve(address(distributor), 300 * 1e6);
        (uint256 holderAmount, uint256 residualAmount) = distributor.depositGrossRevenue(
            300 * 1e6, "2026-11G-ok", "Post-freeze gross deposit", REPORT_URI, keccak256("2026-11G-ok")
        );
        assertTrue(holderAmount + residualAmount == 300 * 1e6, "gross revenue split should sum to deposited amount");
    }

    function testDistributorRecoveryIsTimelockedAndCancelable() public {
        (bool settlementRecoverySucceeded,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.queueUnsupportedTokenRecovery.selector, address(stable), RECOVERY_RECIPIENT, 1
            )
        );
        assertTrue(!settlementRecoverySucceeded, "settlement token recovery should fail");

        distributor.queueUnsupportedTokenRecovery(address(auxiliaryToken), RECOVERY_RECIPIENT, 60 * 1e18);
        distributor.cancelUnsupportedTokenRecovery();

        (,,,, bool pendingAfterCancel) = distributor.recoveryRequest();
        assertTrue(!pendingAfterCancel, "cancel should clear recovery queue");

        distributor.queueUnsupportedTokenRecovery(address(auxiliaryToken), RECOVERY_RECIPIENT, 60 * 1e18);
        VM.warp(block.timestamp + distributor.recoveryDelay());
        distributor.executeUnsupportedTokenRecovery();

        assertEq(auxiliaryToken.balanceOf(RECOVERY_RECIPIENT), 60 * 1e18, "distributor recovery mismatch");
    }
}
