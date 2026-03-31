// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract SystemEmergencyControllerTest is SystemTestBase {
    function testSettlementTokenIncidentPostureFreezesCashflowAndMarketsButNotTokenTransfers() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateSettlementTokenIncidentPosture();

        assertTrue(pool.saleClosed(), "primary sale should be closed");
        assertTrue(distributor.paused(), "distributor should be paused");
        assertTrue(vault.paused(), "buyback vault should be paused");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should be closed");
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

        VM.startPrank(INVESTOR);
        (bool success,) = address(token).call(abi.encodeWithSelector(token.transfer.selector, INVESTOR_TWO, 1_000 * 1e18));
        VM.stopPrank();
        assertTrue(!success, "token transfer should fail during full stop");
    }

    function testRevenueAndBuybackIncidentPostureLeavesMarketsOpenButFreezesCashflow() public {
        emergencyController.activateRevenueAndBuybackIncidentPosture();

        assertTrue(!token.paused(), "token should remain active");
        assertTrue(!pool.saleClosed(), "primary sale should remain open");
        assertTrue(!secondaryVenue.marketClosed(), "secondary venue should remain open");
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
    }
}
