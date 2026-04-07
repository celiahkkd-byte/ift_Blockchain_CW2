// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {Owned} from "./utils/Owned.sol";
import {SteamRevenueToken} from "./SteamRevenueToken.sol";
import {PrimaryIssuancePool} from "./PrimaryIssuancePool.sol";
import {RevenueDistributor} from "./RevenueDistributor.sol";
import {BuybackVault} from "./BuybackVault.sol";
import {MatchingEngine} from "./MatchingEngine.sol";
import {MarketRiskControls} from "./MarketRiskControls.sol";
import {SecondaryTradingVenue} from "./SecondaryTradingVenue.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";

/// @title System Emergency Controller
/// @notice Cross-module incident and lifecycle controller for the SVT protocol.
/// @dev The controller can activate named emergency postures and drive `Normal -> Distress -> Liquidation -> Closed`.
contract SystemEmergencyController is Owned {
    bytes32 public constant POSTURE_DISTRIBUTOR_INCIDENT = keccak256("DISTRIBUTOR_INCIDENT");
    bytes32 public constant POSTURE_BUYBACK_RESERVE_INCIDENT = keccak256("BUYBACK_RESERVE_INCIDENT");
    bytes32 public constant POSTURE_GOVERNANCE_INCIDENT = keccak256("GOVERNANCE_INCIDENT");
    bytes32 public constant POSTURE_SECONDARY_VENUE_INCIDENT = keccak256("SECONDARY_VENUE_INCIDENT");
    bytes32 public constant POSTURE_PRIMARY_AND_SECONDARY_MARKET_FREEZE = keccak256("PRIMARY_AND_SECONDARY_MARKET_FREEZE");
    bytes32 public constant POSTURE_REVENUE_AND_BUYBACK_INCIDENT = keccak256("REVENUE_AND_BUYBACK_INCIDENT");
    bytes32 public constant POSTURE_SETTLEMENT_TOKEN_INCIDENT = keccak256("SETTLEMENT_TOKEN_INCIDENT");
    bytes32 public constant POSTURE_FULL_STOP = keccak256("FULL_STOP");
    bytes32 public constant POSTURE_PROTOCOL_DISTRESS = keccak256("PROTOCOL_DISTRESS");
    bytes32 public constant POSTURE_PROTOCOL_LIQUIDATION = keccak256("PROTOCOL_LIQUIDATION");
    bytes32 public constant POSTURE_PROTOCOL_CLOSED = keccak256("PROTOCOL_CLOSED");

    enum ProtocolState {
        Normal,
        Distress,
        Liquidation,
        Closed
    }

    enum DistressTrigger {
        None,
        ReserveCoverage,
        RevenueShortfall,
        ReportingDefault,
        CureFailure
    }

    SteamRevenueToken private immutable TOKEN;
    PrimaryIssuancePool private immutable PRIMARY_SALE_POOL;
    RevenueDistributor private immutable REVENUE_DISTRIBUTOR;
    BuybackVault private immutable BUYBACK_VAULT;
    SecondaryTradingVenue private immutable SECONDARY_TRADING_VENUE;
    MatchingEngine public matchingEngine;
    MarketRiskControls public marketRiskControls;

    address public emergencyOperator;
    address public roleManager;
    ProtocolState public protocolState;
    DistressTrigger public lastProtocolTrigger;
    bytes32 public lastActivatedPosture;
    uint256 public lastActivatedAt;
    uint256 public postureActivationCount;
    uint256 public requiredClaimReserveFloor;
    uint256 public requiredBuybackReserveFloor;
    uint256 public minimumClaimReserveCoverageBps;
    uint256 public minimumBuybackReserveCoverageBps;
    uint256 public maxReportingDefaults;
    uint256 public distressCurePeriod;
    uint256 public distressEnteredAt;
    uint256 public liquidationEnteredAt;
    uint256 public closedAt;
    bool private distressClosedPrimarySale;
    bool private distressClosedSecondaryVenue;
    bool private distressClosedMatchingEngine;
    bool private distressHaltedSignedOrderTrading;

    event EmergencyOperatorUpdated(address indexed previousOperator, address indexed newOperator);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event ReserveObligationsUpdated(uint256 previousClaimReserveFloor, uint256 newClaimReserveFloor, uint256 previousBuybackReserveFloor, uint256 newBuybackReserveFloor);
    event DistressThresholdsUpdated(
        uint256 previousClaimCoverageBps,
        uint256 newClaimCoverageBps,
        uint256 previousBuybackCoverageBps,
        uint256 newBuybackCoverageBps,
        uint256 previousMaxReportingDefaults,
        uint256 newMaxReportingDefaults,
        uint256 previousCurePeriod,
        uint256 newCurePeriod
    );
    event AdvancedMarketStackUpdated(
        address indexed previousMatchingEngine,
        address indexed newMatchingEngine,
        address indexed previousRiskControls,
        address newRiskControls
    );
    event EmergencyPostureActivated(bytes32 indexed posture, address indexed caller, uint256 activationCount);
    event ProtocolStateTransition(
        ProtocolState indexed previousState,
        ProtocolState indexed newState,
        DistressTrigger indexed trigger,
        address caller,
        uint256 timestamp
    );

    modifier onlyEmergencyAuthority() {
        _onlyEmergencyAuthority();
        _;
    }

    /// @notice Deploys the emergency controller for the core SVT product stack.
    /// @param initialOwner Owner with authority over thresholds and emergency delegation.
    /// @param tokenAddress Product token address.
    /// @param primarySalePoolAddress Primary issuance pool address.
    /// @param revenueDistributorAddress Revenue distributor address.
    /// @param buybackVaultAddress Buyback vault address.
    /// @param secondaryTradingVenueAddress Secondary trading venue address.
    constructor(
        address initialOwner,
        address tokenAddress,
        address primarySalePoolAddress,
        address revenueDistributorAddress,
        address buybackVaultAddress,
        address secondaryTradingVenueAddress
    ) Owned(initialOwner) {
        require(tokenAddress != address(0), "token=0");
        require(primarySalePoolAddress != address(0), "sale pool=0");
        require(revenueDistributorAddress != address(0), "distributor=0");
        require(buybackVaultAddress != address(0), "buyback vault=0");
        require(secondaryTradingVenueAddress != address(0), "secondary venue=0");

        TOKEN = SteamRevenueToken(tokenAddress);
        PRIMARY_SALE_POOL = PrimaryIssuancePool(primarySalePoolAddress);
        REVENUE_DISTRIBUTOR = RevenueDistributor(revenueDistributorAddress);
        BUYBACK_VAULT = BuybackVault(buybackVaultAddress);
        SECONDARY_TRADING_VENUE = SecondaryTradingVenue(secondaryTradingVenueAddress);
        minimumClaimReserveCoverageBps = 10_000;
        minimumBuybackReserveCoverageBps = 10_000;
        maxReportingDefaults = 1;
        distressCurePeriod = 7 days;
    }

    /// @notice Returns the product token controlled by this emergency layer.
    /// @return The product token instance.
    function productToken() external view returns (SteamRevenueToken) {
        return TOKEN;
    }

    function primarySalePool() external view returns (PrimaryIssuancePool) {
        return PRIMARY_SALE_POOL;
    }

    function revenueDistributor() external view returns (RevenueDistributor) {
        return REVENUE_DISTRIBUTOR;
    }

    function buybackVault() external view returns (BuybackVault) {
        return BUYBACK_VAULT;
    }

    function secondaryTradingVenue() external view returns (SecondaryTradingVenue) {
        return SECONDARY_TRADING_VENUE;
    }

    function setEmergencyOperator(address newOperator) external onlyOwner {
        emit EmergencyOperatorUpdated(emergencyOperator, newOperator);
        emergencyOperator = newOperator;
    }

    function setRoleManager(address newRoleManager) external onlyOwner {
        require(newRoleManager == address(0) || newRoleManager.code.length > 0, "role manager not contract");
        emit RoleManagerUpdated(roleManager, newRoleManager);
        roleManager = newRoleManager;
    }

    /// @notice Updates the absolute reserve-floor obligations used by threshold evaluation.
    /// @param newClaimReserveFloor Minimum claim-liquidity floor.
    /// @param newBuybackReserveFloor Minimum buyback-liquidity floor.
    function setReserveObligations(uint256 newClaimReserveFloor, uint256 newBuybackReserveFloor) external onlyOwner {
        emit ReserveObligationsUpdated(
            requiredClaimReserveFloor,
            newClaimReserveFloor,
            requiredBuybackReserveFloor,
            newBuybackReserveFloor
        );
        requiredClaimReserveFloor = newClaimReserveFloor;
        requiredBuybackReserveFloor = newBuybackReserveFloor;
    }

    /// @notice Updates coverage thresholds, reporting-default tolerance, and cure-period length.
    /// @param newMinimumClaimReserveCoverageBps Minimum claim-reserve coverage in basis points.
    /// @param newMinimumBuybackReserveCoverageBps Minimum buyback-reserve coverage in basis points.
    /// @param newMaxReportingDefaults Maximum allowed reporting defaults before distress.
    /// @param newDistressCurePeriod Seconds allowed to cure distress before liquidation becomes available.
    function setDistressThresholds(
        uint256 newMinimumClaimReserveCoverageBps,
        uint256 newMinimumBuybackReserveCoverageBps,
        uint256 newMaxReportingDefaults,
        uint256 newDistressCurePeriod
    ) external onlyOwner {
        require(newMinimumClaimReserveCoverageBps <= 10_000, "claim coverage too high");
        require(newMinimumBuybackReserveCoverageBps <= 10_000, "buyback coverage too high");
        require(newDistressCurePeriod > 0, "cure period=0");
        emit DistressThresholdsUpdated(
            minimumClaimReserveCoverageBps,
            newMinimumClaimReserveCoverageBps,
            minimumBuybackReserveCoverageBps,
            newMinimumBuybackReserveCoverageBps,
            maxReportingDefaults,
            newMaxReportingDefaults,
            distressCurePeriod,
            newDistressCurePeriod
        );
        minimumClaimReserveCoverageBps = newMinimumClaimReserveCoverageBps;
        minimumBuybackReserveCoverageBps = newMinimumBuybackReserveCoverageBps;
        maxReportingDefaults = newMaxReportingDefaults;
        distressCurePeriod = newDistressCurePeriod;
    }

    /// @notice Wires the optional signed-order market stack into emergency control.
    /// @param newMatchingEngine Matching engine address, or zero when not used.
    /// @param newMarketRiskControls Market-risk controls address, or zero when not used.
    function setAdvancedMarketStack(address newMatchingEngine, address newMarketRiskControls) external onlyOwner {
        require(newMatchingEngine == address(0) || newMatchingEngine.code.length > 0, "matching engine not contract");
        require(
            newMarketRiskControls == address(0) || newMarketRiskControls.code.length > 0, "risk controls not contract"
        );

        emit AdvancedMarketStackUpdated(
            address(matchingEngine), newMatchingEngine, address(marketRiskControls), newMarketRiskControls
        );

        matchingEngine = MatchingEngine(newMatchingEngine);
        marketRiskControls = MarketRiskControls(newMarketRiskControls);
    }

    function moduleState()
        external
        view
        returns (
            bool tokenPaused,
            bool primarySaleClosed,
            bool distributorPaused,
            bool buybackPaused,
            bool secondaryVenueClosed
        )
    {
        tokenPaused = TOKEN.paused();
        primarySaleClosed = PRIMARY_SALE_POOL.saleClosed();
        distributorPaused = REVENUE_DISTRIBUTOR.paused();
        buybackPaused = BUYBACK_VAULT.paused();
        secondaryVenueClosed = SECONDARY_TRADING_VENUE.marketClosed();
    }

    function advancedMarketState()
        external
        view
        returns (
            bool matchingEngineConfigured,
            bool matchingEngineClosed,
            bool riskControlsConfigured,
            bool signedOrderTradingHalted
        )
    {
        matchingEngineConfigured = address(matchingEngine) != address(0);
        matchingEngineClosed = matchingEngineConfigured && matchingEngine.marketClosed();
        riskControlsConfigured = address(marketRiskControls) != address(0);
        signedOrderTradingHalted = riskControlsConfigured && marketRiskControls.tradingHalted();
    }

    /// @notice Returns the current reserve and reporting thresholds used for distress evaluation.
    function thresholdState()
        public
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
        )
    {
        claimLiquidityAvailable = REVENUE_DISTRIBUTOR.payoutTokenAvailableForClaims();
        uint256 claimOutstanding = REVENUE_DISTRIBUTOR.unclaimedRevenueBalance();
        claimReserveTarget = claimOutstanding > requiredClaimReserveFloor ? claimOutstanding : requiredClaimReserveFloor;
        claimReserveCoverageBps = _coverageBps(claimLiquidityAvailable, claimReserveTarget);

        buybackLiquidityAvailable = BUYBACK_VAULT.settlementTokenBalance();
        buybackReserveTarget = requiredBuybackReserveFloor;
        buybackReserveCoverageBps = _coverageBps(buybackLiquidityAvailable, buybackReserveTarget);

        reportingDefaults = REVENUE_DISTRIBUTOR.reportingDefaultCount();
        reserveCoverageBreached =
            buybackReserveTarget > 0 && buybackReserveCoverageBps < minimumBuybackReserveCoverageBps;
        revenueShortfallBreached =
            claimReserveTarget > 0 && claimReserveCoverageBps < minimumClaimReserveCoverageBps;
        reportingDefaultBreached = maxReportingDefaults > 0 && reportingDefaults >= maxReportingDefaults;
        curePeriodExpired =
            protocolState == ProtocolState.Distress && block.timestamp >= distressEnteredAt + distressCurePeriod;
    }

    /// @notice Enters `Distress` when the current thresholds indicate a live breach.
    function enterDistressFromThresholds() external {
        require(protocolState == ProtocolState.Normal, "protocol not normal");
        DistressTrigger trigger = _currentThresholdTrigger();
        require(trigger != DistressTrigger.None, "no threshold breach");
        _applyDistressRestrictions();
        distressEnteredAt = block.timestamp;
        _transitionProtocolState(ProtocolState.Distress, trigger);
        _recordEmergencyPosture(POSTURE_PROTOCOL_DISTRESS);
    }

    /// @notice Restores the protocol to `Normal` once the active distress trigger has been cured.
    function cureDistress() external {
        require(protocolState == ProtocolState.Distress, "protocol not distress");
        require(_currentThresholdTrigger() == DistressTrigger.None, "threshold still breached");
        _restoreDistressRestrictions();
        distressEnteredAt = 0;
        _transitionProtocolState(ProtocolState.Normal, DistressTrigger.None);
    }

    /// @notice Escalates from `Distress` to `Liquidation` after an uncured breach.
    function enterLiquidationAfterCureFailure() external {
        require(protocolState == ProtocolState.Distress, "protocol not distress");
        require(block.timestamp >= distressEnteredAt + distressCurePeriod, "cure period active");
        require(_currentThresholdTrigger() != DistressTrigger.None, "distress cured");

        _applyLiquidationRestrictions();
        liquidationEnteredAt = block.timestamp;
        REVENUE_DISTRIBUTOR.activateLiquidation();
        _transitionProtocolState(ProtocolState.Liquidation, DistressTrigger.CureFailure);
        _recordEmergencyPosture(POSTURE_PROTOCOL_LIQUIDATION);
    }

    /// @notice Closes the liquidation protocol once the distributor confirms reconciliation.
    function closeLiquidationProtocol() external {
        require(protocolState == ProtocolState.Liquidation, "protocol not liquidation");
        REVENUE_DISTRIBUTOR.closeProtocol();
        closedAt = block.timestamp;
        _transitionProtocolState(ProtocolState.Closed, DistressTrigger.None);
        _recordEmergencyPosture(POSTURE_PROTOCOL_CLOSED);
    }

    /// @notice Activates the distributor-only incident posture.
    function activateDistributorIncidentPosture() external onlyEmergencyAuthority {
        _pauseDistributorIfNeeded();
        _recordEmergencyPosture(POSTURE_DISTRIBUTOR_INCIDENT);
    }

    /// @notice Activates the buyback-reserve incident posture.
    function activateBuybackReserveIncidentPosture() external onlyEmergencyAuthority {
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_BUYBACK_RESERVE_INCIDENT);
    }

    /// @notice Activates the secondary-market incident posture across venue and signed-order paths.
    function activateSecondaryVenueIncidentPosture() external onlyEmergencyAuthority {
        _freezeSecondaryMarkets();
        _recordEmergencyPosture(POSTURE_SECONDARY_VENUE_INCIDENT);
    }

    function activatePrimaryAndSecondaryMarketFreeze() external onlyEmergencyAuthority {
        _closePrimarySaleIfOpen();
        _freezeSecondaryMarkets();
        _recordEmergencyPosture(POSTURE_PRIMARY_AND_SECONDARY_MARKET_FREEZE);
    }

    function activateRevenueAndBuybackIncidentPosture() external onlyEmergencyAuthority {
        _pauseDistributorIfNeeded();
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_REVENUE_AND_BUYBACK_INCIDENT);
    }

    function activateSettlementTokenIncidentPosture() external onlyEmergencyAuthority {
        _closePrimarySaleIfOpen();
        _freezeSecondaryMarkets();
        _pauseDistributorIfNeeded();
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_SETTLEMENT_TOKEN_INCIDENT);
    }

    /// @notice Activates the governance-compromise incident posture.
    function activateGovernanceIncidentPosture() external onlyEmergencyAuthority {
        _pauseTokenIfNeeded();
        _closePrimarySaleIfOpen();
        _freezeSecondaryMarkets();
        _pauseDistributorIfNeeded();
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_GOVERNANCE_INCIDENT);
    }

    /// @notice Activates the most restrictive emergency posture across the core product stack.
    function activateFullStop() external onlyEmergencyAuthority {
        _pauseTokenIfNeeded();
        _closePrimarySaleIfOpen();
        _freezeSecondaryMarkets();
        _pauseDistributorIfNeeded();
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_FULL_STOP);
    }

    function _pauseTokenIfNeeded() internal {
        if (!TOKEN.paused()) {
            TOKEN.pause();
        }
    }

    function _closePrimarySaleIfOpen() internal {
        if (!PRIMARY_SALE_POOL.saleClosed()) {
            PRIMARY_SALE_POOL.setSaleClosed(true);
        }
    }

    function _closeSecondaryVenueIfOpen() internal {
        if (!SECONDARY_TRADING_VENUE.marketClosed()) {
            SECONDARY_TRADING_VENUE.setMarketClosed(true);
        }
    }

    function _freezeSecondaryMarkets() internal {
        _closeSecondaryVenueIfOpen();
        _closeMatchingEngineIfOpen();
        _haltSignedOrderTradingIfNeeded();
    }

    function _applyDistressRestrictions() internal {
        distressClosedPrimarySale = !PRIMARY_SALE_POOL.saleClosed();
        distressClosedSecondaryVenue = address(SECONDARY_TRADING_VENUE) != address(0) && !SECONDARY_TRADING_VENUE.marketClosed();
        distressClosedMatchingEngine = address(matchingEngine) != address(0) && !matchingEngine.marketClosed();
        distressHaltedSignedOrderTrading =
            address(marketRiskControls) != address(0) && !marketRiskControls.tradingHalted();

        _closePrimarySaleIfOpen();
        _freezeSecondaryMarkets();
    }

    function _applyLiquidationRestrictions() internal {
        _pauseTokenIfNeeded();
        _closePrimarySaleIfOpen();
        _freezeSecondaryMarkets();
    }

    function _restoreDistressRestrictions() internal {
        if (distressClosedPrimarySale && PRIMARY_SALE_POOL.saleClosed()) {
            PRIMARY_SALE_POOL.setSaleClosed(false);
        }

        if (distressClosedSecondaryVenue && SECONDARY_TRADING_VENUE.marketClosed()) {
            SECONDARY_TRADING_VENUE.setMarketClosed(false);
        }

        if (distressClosedMatchingEngine && address(matchingEngine) != address(0) && matchingEngine.marketClosed()) {
            matchingEngine.setMarketClosed(false);
        }

        if (
            distressHaltedSignedOrderTrading && address(marketRiskControls) != address(0)
                && marketRiskControls.tradingHalted()
        ) {
            marketRiskControls.setTradingHalted(false);
        }

        distressClosedPrimarySale = false;
        distressClosedSecondaryVenue = false;
        distressClosedMatchingEngine = false;
        distressHaltedSignedOrderTrading = false;
    }

    function _closeMatchingEngineIfOpen() internal {
        if (address(matchingEngine) != address(0) && !matchingEngine.marketClosed()) {
            matchingEngine.setMarketClosed(true);
        }
    }

    function _haltSignedOrderTradingIfNeeded() internal {
        if (address(marketRiskControls) != address(0) && !marketRiskControls.tradingHalted()) {
            marketRiskControls.setTradingHalted(true);
        }
    }

    function _pauseDistributorIfNeeded() internal {
        if (!REVENUE_DISTRIBUTOR.paused()) {
            REVENUE_DISTRIBUTOR.pause();
        }
    }

    function _pauseBuybackVaultIfNeeded() internal {
        if (!BUYBACK_VAULT.paused()) {
            BUYBACK_VAULT.pause();
        }
    }

    function _recordEmergencyPosture(bytes32 posture) internal {
        lastActivatedPosture = posture;
        lastActivatedAt = block.timestamp;
        postureActivationCount += 1;
        emit EmergencyPostureActivated(posture, msg.sender, postureActivationCount);
    }

    function _transitionProtocolState(ProtocolState newState, DistressTrigger trigger) internal {
        ProtocolState previousState = protocolState;
        protocolState = newState;
        lastProtocolTrigger = trigger;
        emit ProtocolStateTransition(previousState, newState, trigger, msg.sender, block.timestamp);
    }

    function _currentThresholdTrigger() internal view returns (DistressTrigger trigger) {
        (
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
        ) = thresholdState();

        claimLiquidityAvailable;
        claimReserveTarget;
        claimReserveCoverageBps;
        buybackLiquidityAvailable;
        buybackReserveTarget;
        buybackReserveCoverageBps;
        reportingDefaults;
        curePeriodExpired;

        if (reserveCoverageBreached) {
            return DistressTrigger.ReserveCoverage;
        }

        if (revenueShortfallBreached) {
            return DistressTrigger.RevenueShortfall;
        }

        if (reportingDefaultBreached) {
            return DistressTrigger.ReportingDefault;
        }

        return DistressTrigger.None;
    }

    function _coverageBps(uint256 availableAmount, uint256 targetAmount) internal pure returns (uint256) {
        if (targetAmount == 0) {
            return 10_000;
        }

        if (availableAmount >= targetAmount) {
            return 10_000;
        }

        return (availableAmount * 10_000) / targetAmount;
    }

    function _onlyEmergencyAuthority() internal view {
        require(
            msg.sender == owner || msg.sender == emergencyOperator
                || (roleManager != address(0) && IRoleManager(roleManager).hasRole(SystemRoles.EMERGENCY_OPERATOR_ROLE, msg.sender)),
            "owner/emergency operator only"
        );
    }
}
