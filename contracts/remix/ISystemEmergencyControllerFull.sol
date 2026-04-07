// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface ISystemEmergencyControllerFull is IRemixOwned {
    function POSTURE_DISTRIBUTOR_INCIDENT() external view returns (bytes32);
    function POSTURE_BUYBACK_RESERVE_INCIDENT() external view returns (bytes32);
    function POSTURE_GOVERNANCE_INCIDENT() external view returns (bytes32);
    function POSTURE_SECONDARY_VENUE_INCIDENT() external view returns (bytes32);
    function POSTURE_PRIMARY_AND_SECONDARY_MARKET_FREEZE() external view returns (bytes32);
    function POSTURE_REVENUE_AND_BUYBACK_INCIDENT() external view returns (bytes32);
    function POSTURE_SETTLEMENT_TOKEN_INCIDENT() external view returns (bytes32);
    function POSTURE_FULL_STOP() external view returns (bytes32);
    function POSTURE_PROTOCOL_DISTRESS() external view returns (bytes32);
    function POSTURE_PROTOCOL_LIQUIDATION() external view returns (bytes32);
    function POSTURE_PROTOCOL_CLOSED() external view returns (bytes32);
    function matchingEngine() external view returns (address);
    function marketRiskControls() external view returns (address);
    function emergencyOperator() external view returns (address);
    function roleManager() external view returns (address);
    function protocolState() external view returns (IRemixSharedTypes.ProtocolState);
    function lastProtocolTrigger() external view returns (IRemixSharedTypes.DistressTrigger);
    function lastActivatedPosture() external view returns (bytes32);
    function lastActivatedAt() external view returns (uint256);
    function postureActivationCount() external view returns (uint256);
    function requiredClaimReserveFloor() external view returns (uint256);
    function requiredBuybackReserveFloor() external view returns (uint256);
    function minimumClaimReserveCoverageBps() external view returns (uint256);
    function minimumBuybackReserveCoverageBps() external view returns (uint256);
    function maxReportingDefaults() external view returns (uint256);
    function distressCurePeriod() external view returns (uint256);
    function distressEnteredAt() external view returns (uint256);
    function liquidationEnteredAt() external view returns (uint256);
    function closedAt() external view returns (uint256);

    function productToken() external view returns (address);
    function primarySalePool() external view returns (address);
    function revenueDistributor() external view returns (address);
    function buybackVault() external view returns (address);
    function secondaryTradingVenue() external view returns (address);
    function setEmergencyOperator(address newOperator) external;
    function setRoleManager(address newRoleManager) external;
    function setReserveObligations(uint256 newClaimReserveFloor, uint256 newBuybackReserveFloor) external;
    function setDistressThresholds(
        uint256 newMinimumClaimReserveCoverageBps,
        uint256 newMinimumBuybackReserveCoverageBps,
        uint256 newMaxReportingDefaults,
        uint256 newDistressCurePeriod
    ) external;
    function setAdvancedMarketStack(address newMatchingEngine, address newMarketRiskControls) external;
    function moduleState()
        external
        view
        returns (
            bool tokenPaused,
            bool primarySaleClosed,
            bool distributorPaused,
            bool buybackPaused,
            bool secondaryVenueClosed
        );
    function advancedMarketState()
        external
        view
        returns (
            bool matchingEngineConfigured,
            bool matchingEngineClosed,
            bool riskControlsConfigured,
            bool signedOrderTradingHalted
        );
    function thresholdState()
        external
        view
        returns (
            uint256 claimLiquidityAvailable,
            uint256 claimReserveTarget,
            uint256 claimReserveCoverageBps,
            uint256 buybackLiquidityAvailable,
            uint256 buybackReserveTarget,
            uint256 buybackReserveCoverageBps,
            uint256 reportingDefaults,
            bool reserveCoverageBreached,
            bool revenueShortfallBreached,
            bool reportingDefaultBreached,
            bool curePeriodExpired
        );
    function enterDistressFromThresholds() external;
    function cureDistress() external;
    function enterLiquidationAfterCureFailure() external;
    function closeLiquidationProtocol() external;
    function activateDistributorIncidentPosture() external;
    function activateBuybackReserveIncidentPosture() external;
    function activateSecondaryVenueIncidentPosture() external;
    function activatePrimaryAndSecondaryMarketFreeze() external;
    function activateRevenueAndBuybackIncidentPosture() external;
    function activateSettlementTokenIncidentPosture() external;
    function activateGovernanceIncidentPosture() external;
    function activateFullStop() external;
}
