// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract SystemEmergencyControllerTest is SystemTestBase {
    function testDistributorIncidentPosturePausesOnlyDistributorAndUpdatesMatrixState() public {
        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateDistributorIncidentPosture();

        (
            bool tokenPaused,
            bool primarySaleClosed,
            bool distributorPaused,
            bool buybackPaused,
            bool secondaryVenueClosed
        ) = emergencyController.moduleState();

        assertTrue(!tokenPaused, "token should remain active");
        assertTrue(!primarySaleClosed, "sale should remain open");
        assertTrue(distributorPaused, "distributor should be paused");
        assertTrue(!buybackPaused, "buyback should remain active");
        assertTrue(!secondaryVenueClosed, "secondary venue should remain open");
        assertTrue(!marketMatchingEngine.marketClosed(), "matching engine should remain open");
        assertTrue(!marketRiskControls.tradingHalted(), "risk controls should remain active");
        assertEq(
            emergencyController.lastActivatedPosture(),
            emergencyController.POSTURE_DISTRIBUTOR_INCIDENT(),
            "distributor posture mismatch"
        );
    }

    function testBuybackReserveIncidentPosturePausesOnlyVaultAndUpdatesMatrixState() public {
        emergencyController.activateBuybackReserveIncidentPosture();

        (
            bool tokenPaused,
            bool primarySaleClosed,
            bool distributorPaused,
            bool buybackPaused,
            bool secondaryVenueClosed
        ) = emergencyController.moduleState();

        assertTrue(!tokenPaused, "token should remain active");
        assertTrue(!primarySaleClosed, "sale should remain open");
        assertTrue(!distributorPaused, "distributor should remain active");
        assertTrue(buybackPaused, "buyback vault should be paused");
        assertTrue(!secondaryVenueClosed, "secondary venue should remain open");
        assertTrue(!marketMatchingEngine.marketClosed(), "matching engine should remain open");
        assertTrue(!marketRiskControls.tradingHalted(), "risk controls should remain active");
        assertEq(
            emergencyController.lastActivatedPosture(),
            emergencyController.POSTURE_BUYBACK_RESERVE_INCIDENT(),
            "buyback posture mismatch"
        );
    }

    function testSettlementTokenIncidentPostureFreezesCashflowAndMarketsButNotTokenTransfers() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateSettlementTokenIncidentPosture();

        assertTrue(pool.saleClosed(), "primary sale should be closed");
        assertTrue(distributor.paused(), "distributor should be paused");
        assertTrue(vault.paused(), "buyback vault should be paused");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should be closed");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should be closed");
        assertTrue(marketRiskControls.tradingHalted(), "signed-order trading should be halted");
        assertTrue(!token.paused(), "token transfers should remain available");

        VM.prank(INVESTOR);
        assertTrue(token.transfer(INVESTOR_TWO, 5_000 * 1e18), "token transfer should remain available");
    }

    function testFullStopPausesEntireSystemIncludingTokenTransfers() public {
        _purchase(INVESTOR, 50_000 * 1e6);

        emergencyController.activateFullStop();

        assertTrue(token.paused(), "token should be paused");
        assertTrue(pool.saleClosed(), "sale should be closed");
        assertTrue(distributor.paused(), "distributor should be paused");
        assertTrue(vault.paused(), "buyback vault should be paused");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should be closed");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should be closed");
        assertTrue(marketRiskControls.tradingHalted(), "signed-order trading should be halted");

        VM.startPrank(INVESTOR);
        (bool success,) = address(token).call(abi.encodeWithSelector(token.transfer.selector, INVESTOR_TWO, 1_000 * 1e18));
        VM.stopPrank();
        assertTrue(!success, "token transfer should fail during full stop");
    }

    function testGovernanceIncidentPostureAppliesFullFreezeButRecordsSpecificCause() public {
        _purchase(INVESTOR, 50_000 * 1e6);

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateGovernanceIncidentPosture();

        (
            bool tokenPaused,
            bool primarySaleClosed,
            bool distributorPaused,
            bool buybackPaused,
            bool secondaryVenueClosed
        ) = emergencyController.moduleState();

        assertTrue(tokenPaused, "token should be paused");
        assertTrue(primarySaleClosed, "sale should be closed");
        assertTrue(distributorPaused, "distributor should be paused");
        assertTrue(buybackPaused, "buyback vault should be paused");
        assertTrue(secondaryVenueClosed, "secondary venue should be closed");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should be closed");
        assertTrue(marketRiskControls.tradingHalted(), "signed-order trading should be halted");
        assertEq(
            emergencyController.lastActivatedPosture(),
            emergencyController.POSTURE_GOVERNANCE_INCIDENT(),
            "governance posture mismatch"
        );
    }

    function testRevenueAndBuybackIncidentPostureLeavesMarketsOpenButFreezesCashflow() public {
        emergencyController.activateRevenueAndBuybackIncidentPosture();

        assertTrue(!token.paused(), "token should remain active");
        assertTrue(!pool.saleClosed(), "primary sale should remain open");
        assertTrue(!secondaryVenue.marketClosed(), "secondary venue should remain open");
        assertTrue(!marketMatchingEngine.marketClosed(), "matching engine should remain open");
        assertTrue(!marketRiskControls.tradingHalted(), "signed-order trading should remain active");
        assertTrue(distributor.paused(), "distributor should be paused");
        assertTrue(vault.paused(), "buyback vault should be paused");
    }

    function testOnlyEmergencyAuthorityCanActivatePostures() public {
        VM.prank(INVESTOR);
        (bool unauthorizedSuccess,) =
            address(emergencyController).call(abi.encodeWithSelector(emergencyController.activateFullStop.selector));
        assertTrue(!unauthorizedSuccess, "unauthorized caller should fail");

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateSecondaryVenueIncidentPosture();

        assertTrue(secondaryVenue.marketClosed(), "secondary venue should close under emergency operator");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should close under emergency operator");
        assertTrue(marketRiskControls.tradingHalted(), "signed-order trading should halt under emergency operator");
    }

    function testSequentialEmergencyPosturesPreserveConsistentTerminalState() public {
        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateDistributorIncidentPosture();
        assertEq(emergencyController.postureActivationCount(), 1, "first posture count mismatch");

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateSettlementTokenIncidentPosture();
        assertEq(emergencyController.postureActivationCount(), 2, "second posture count mismatch");

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateFullStop();
        assertEq(emergencyController.postureActivationCount(), 3, "third posture count mismatch");

        assertTrue(token.paused(), "token should remain paused");
        assertTrue(pool.saleClosed(), "sale should remain closed");
        assertTrue(distributor.paused(), "distributor should remain paused");
        assertTrue(vault.paused(), "vault should remain paused");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should remain closed");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should remain closed");
        assertTrue(marketRiskControls.tradingHalted(), "risk controls should remain halted");
        assertEq(
            emergencyController.lastActivatedPosture(),
            emergencyController.POSTURE_FULL_STOP(),
            "terminal posture mismatch"
        );
    }
}
