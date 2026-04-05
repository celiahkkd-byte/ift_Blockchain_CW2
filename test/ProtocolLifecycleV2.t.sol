// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract ProtocolLifecycleV2Test is SystemTestBase {
    function testScheduledPeriodRequiresReportBeforeDeposit() public {
        uint256 dueAt = block.timestamp + 3 days;
        distributor.schedulePeriodObligation("2026-05", dueAt, 100 * 1e6, true, true);

        stable.approve(address(distributor), 100 * 1e6);
        (bool depositBeforeReportSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector,
                100 * 1e6,
                "2026-05",
                "May net cash flow",
                REPORT_URI,
                REPORT_HASH
            )
        );
        assertTrue(!depositBeforeReportSuccess, "deposit should fail before report filing");

        distributor.filePeriodReport(
            "2026-05",
            REPORT_URI,
            REPORT_HASH,
            RevenueDistributor.ReportHashAlgorithm.KECCAK256,
            true,
            true
        );
        _purchase(INVESTOR, 100_000 * 1e6);
        distributor.depositRevenue(100 * 1e6, "2026-05", "May net cash flow", REPORT_URI, REPORT_HASH);

        (RevenueDistributor.PeriodObligation memory obligation, bool inDefault) =
            distributor.periodObligationState("2026-05");
        assertTrue(obligation.reportFiled, "report should be filed");
        assertTrue(obligation.depositSatisfied, "deposit should satisfy obligation");
        assertTrue(!inDefault, "obligation should not be in default");
    }

    function testRevenueShortfallThresholdCanTriggerDistress() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        emergencyController.setReserveObligations(250 * 1e6, 0);
        emergencyController.setDistressThresholds(10_000, 10_000, 1, 2 days);
        emergencyController.enterDistressFromThresholds();

        assertEq(uint256(emergencyController.protocolState()), 1, "protocol should enter distress");
        assertEq(uint256(emergencyController.lastProtocolTrigger()), 2, "trigger should be revenue shortfall");
        assertTrue(pool.saleClosed(), "sale should close in distress");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should close in distress");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should close in distress");
        assertTrue(marketRiskControls.tradingHalted(), "risk controls should halt trading");
    }

    function testReportingDefaultCanTriggerDistress() public {
        distributor.schedulePeriodObligation("2026-06", block.timestamp + 1 days, 50 * 1e6, false, false);
        emergencyController.setReserveObligations(0, 0);
        emergencyController.setDistressThresholds(10_000, 10_000, 1, 2 days);

        VM.warp(block.timestamp + 2 days);
        emergencyController.enterDistressFromThresholds();

        assertEq(uint256(emergencyController.protocolState()), 1, "protocol should enter distress");
        assertEq(uint256(emergencyController.lastProtocolTrigger()), 3, "trigger should be reporting default");
        assertTrue(pool.saleClosed(), "sale should close in distress");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should close in distress");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should close in distress");
        assertTrue(marketRiskControls.tradingHalted(), "risk controls should halt trading");
        assertTrue(!token.paused(), "token should remain transferable in distress");
        assertTrue(!distributor.paused(), "claims should remain available in distress");
    }

    function testBuybackReserveCoverageThresholdCanTriggerDistress() public {
        emergencyController.setReserveObligations(0, 100 * 1e6);
        emergencyController.setDistressThresholds(10_000, 9_000, 1, 2 days);

        emergencyController.enterDistressFromThresholds();

        assertEq(uint256(emergencyController.protocolState()), 1, "protocol should enter distress");
        assertEq(uint256(emergencyController.lastProtocolTrigger()), 1, "trigger should be reserve coverage");
    }

    function testDistressBlocksBuybackRedemptionButAllowsReserveRestoration() public {
        uint256 purchasedAmount = _purchase(INVESTOR, 100_000 * 1e6);
        _fundBuybackReserve(500 * 1e6);
        vault.setBuybackPricePerToken(5 * 1e6);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackPricePerTokenUpdate();
        vault.setBuybackActive(true);

        emergencyController.setReserveObligations(0, 1_000 * 1e6);
        emergencyController.enterDistressFromThresholds();

        VM.startPrank(INVESTOR);
        token.approve(address(vault), purchasedAmount);
        (bool redeemSuccess,) =
            address(vault).call(abi.encodeWithSelector(vault.redeemToBuyback.selector, 10 * 1e18));
        VM.stopPrank();
        assertTrue(!redeemSuccess, "buyback redemption should be blocked in distress");

        stable.approve(address(vault), 100 * 1e6);
        vault.fundBuybackReserve(100 * 1e6);
        assertEq(vault.buybackReserveBalance(), 600 * 1e6, "reserve restoration should remain available");
    }

    function testCuringDistressReopensDistressManagedSurfaces() public {
        emergencyController.setReserveObligations(0, 1_000 * 1e6);
        emergencyController.enterDistressFromThresholds();

        stable.approve(address(vault), 1_000 * 1e6);
        vault.fundBuybackReserve(1_000 * 1e6);
        emergencyController.cureDistress();

        assertEq(uint256(emergencyController.protocolState()), 0, "protocol should return to normal");
        assertTrue(!pool.saleClosed(), "sale should reopen after cure");
        assertTrue(!secondaryVenue.marketClosed(), "secondary venue should reopen after cure");
        assertTrue(!marketMatchingEngine.marketClosed(), "matching engine should reopen after cure");
        assertTrue(!marketRiskControls.tradingHalted(), "risk controls should resume after cure");
    }

    function testCureFailureTransitionsToLiquidationAndRestrictsTransfersAndIssuance() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        emergencyController.setReserveObligations(250 * 1e6, 0);
        emergencyController.setDistressThresholds(10_000, 10_000, 1, 2 days);
        emergencyController.enterDistressFromThresholds();

        VM.warp(block.timestamp + 2 days + 1);
        emergencyController.enterLiquidationAfterCureFailure();

        assertEq(uint256(emergencyController.protocolState()), 2, "protocol should enter liquidation");
        assertEq(uint256(emergencyController.lastProtocolTrigger()), 4, "trigger should be cure failure");
        assertTrue(token.paused(), "token should be paused in liquidation");
        assertTrue(pool.saleClosed(), "sale should remain closed");

        VM.startPrank(INVESTOR);
        (bool transferSuccess,) =
            address(token).call(abi.encodeWithSelector(token.transfer.selector, INVESTOR_TWO, 1_000 * 1e18));
        VM.stopPrank();
        assertTrue(!transferSuccess, "transfers should be blocked in liquidation");

        VM.startPrank(INVESTOR_TWO);
        stable.approve(address(pool), 10_000 * 1e6);
        (bool purchaseSuccess,) =
            address(pool).call(abi.encodeWithSelector(pool.purchase.selector, 10_000 * 1e6, INVESTOR_TWO));
        VM.stopPrank();
        assertTrue(!purchaseSuccess, "issuance should be blocked in liquidation");
    }

    function testLiquidationProceedsCanBeDepositedAndClaimed() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        emergencyController.setReserveObligations(250 * 1e6, 0);
        emergencyController.enterDistressFromThresholds();
        VM.warp(block.timestamp + emergencyController.distressCurePeriod() + 1);
        emergencyController.enterLiquidationAfterCureFailure();

        uint256 balanceBefore = stable.balanceOf(INVESTOR);
        stable.approve(address(distributor), 200 * 1e6);
        (uint256 holderAmount, uint256 residualAmount) = distributor.depositLiquidationProceeds(
            200 * 1e6,
            "2026-LIQ-1",
            "Liquidation waterfall",
            REPORT_URI,
            keccak256("liquidation-report-1")
        );
        assertEq(holderAmount, 199_999_999, "claimable liquidation allocation should reflect magnified-share rounding");
        assertEq(residualAmount, 1, "rounding dust should be routed to residual value");

        VM.prank(INVESTOR);
        uint256 claimedAmount = distributor.claimLiquidationRevenue();

        assertEq(claimedAmount, holderAmount, "holder should claim the full liquidation allocation");
        assertEq(stable.balanceOf(INVESTOR), balanceBefore + holderAmount, "investor should receive liquidation cashflow");
        assertEq(distributor.totalLiquidationClaimed(), holderAmount, "liquidation claimed mismatch");
        assertEq(distributor.unclaimedLiquidationBalance(), 0, "liquidation claim balance should fully reconcile");
    }

    function testProtocolCanCloseAfterLiquidationClaimsSettle() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        emergencyController.setReserveObligations(250 * 1e6, 0);
        emergencyController.enterDistressFromThresholds();
        VM.warp(block.timestamp + emergencyController.distressCurePeriod() + 1);
        emergencyController.enterLiquidationAfterCureFailure();

        stable.approve(address(distributor), 200 * 1e6);
        distributor.depositLiquidationProceeds(
            200 * 1e6,
            "2026-LIQ-2",
            "Liquidation close-out",
            REPORT_URI,
            keccak256("liquidation-report-2")
        );

        VM.prank(INVESTOR);
        distributor.claimLiquidationRevenue();

        emergencyController.closeLiquidationProtocol();

        assertEq(uint256(emergencyController.protocolState()), 3, "protocol should enter closed state");
        assertTrue(distributor.protocolClosed(), "distributor should record protocol closure");
    }
}
