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

contract SystemEmergencyController is Owned {
    bytes32 public constant POSTURE_DISTRIBUTOR_INCIDENT = keccak256("DISTRIBUTOR_INCIDENT");
    bytes32 public constant POSTURE_BUYBACK_RESERVE_INCIDENT = keccak256("BUYBACK_RESERVE_INCIDENT");
    bytes32 public constant POSTURE_GOVERNANCE_INCIDENT = keccak256("GOVERNANCE_INCIDENT");
    bytes32 public constant POSTURE_SECONDARY_VENUE_INCIDENT = keccak256("SECONDARY_VENUE_INCIDENT");
    bytes32 public constant POSTURE_PRIMARY_AND_SECONDARY_MARKET_FREEZE = keccak256("PRIMARY_AND_SECONDARY_MARKET_FREEZE");
    bytes32 public constant POSTURE_REVENUE_AND_BUYBACK_INCIDENT = keccak256("REVENUE_AND_BUYBACK_INCIDENT");
    bytes32 public constant POSTURE_SETTLEMENT_TOKEN_INCIDENT = keccak256("SETTLEMENT_TOKEN_INCIDENT");
    bytes32 public constant POSTURE_FULL_STOP = keccak256("FULL_STOP");

    SteamRevenueToken private immutable TOKEN;
    PrimaryIssuancePool private immutable PRIMARY_SALE_POOL;
    RevenueDistributor private immutable REVENUE_DISTRIBUTOR;
    BuybackVault private immutable BUYBACK_VAULT;
    SecondaryTradingVenue private immutable SECONDARY_TRADING_VENUE;
    MatchingEngine public matchingEngine;
    MarketRiskControls public marketRiskControls;

    address public emergencyOperator;
    address public roleManager;
    bytes32 public lastActivatedPosture;
    uint256 public lastActivatedAt;
    uint256 public postureActivationCount;

    event EmergencyOperatorUpdated(address indexed previousOperator, address indexed newOperator);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event AdvancedMarketStackUpdated(
        address indexed previousMatchingEngine,
        address indexed newMatchingEngine,
        address indexed previousRiskControls,
        address newRiskControls
    );
    event EmergencyPostureActivated(bytes32 indexed posture, address indexed caller, uint256 activationCount);

    modifier onlyEmergencyAuthority() {
        _onlyEmergencyAuthority();
        _;
    }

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
    }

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

    function activateDistributorIncidentPosture() external onlyEmergencyAuthority {
        _pauseDistributorIfNeeded();
        _recordEmergencyPosture(POSTURE_DISTRIBUTOR_INCIDENT);
    }

    function activateBuybackReserveIncidentPosture() external onlyEmergencyAuthority {
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_BUYBACK_RESERVE_INCIDENT);
    }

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

    function activateGovernanceIncidentPosture() external onlyEmergencyAuthority {
        _pauseTokenIfNeeded();
        _closePrimarySaleIfOpen();
        _freezeSecondaryMarkets();
        _pauseDistributorIfNeeded();
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_GOVERNANCE_INCIDENT);
    }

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

    function _onlyEmergencyAuthority() internal view {
        require(
            msg.sender == owner || msg.sender == emergencyOperator
                || (roleManager != address(0) && IRoleManager(roleManager).hasRole(SystemRoles.EMERGENCY_OPERATOR_ROLE, msg.sender)),
            "owner/emergency operator only"
        );
    }
}
