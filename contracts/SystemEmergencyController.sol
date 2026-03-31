// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Owned} from "./utils/Owned.sol";
import {SteamRevenueToken} from "./SteamRevenueToken.sol";
import {PrimaryIssuancePool} from "./PrimaryIssuancePool.sol";
import {RevenueDistributor} from "./RevenueDistributor.sol";
import {BuybackVault} from "./BuybackVault.sol";
import {SecondaryTradingVenue} from "./SecondaryTradingVenue.sol";

contract SystemEmergencyController is Owned {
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

    address public emergencyOperator;
    bytes32 public lastActivatedPosture;
    uint256 public lastActivatedAt;
    uint256 public postureActivationCount;

    event EmergencyOperatorUpdated(address indexed previousOperator, address indexed newOperator);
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

    function activateSecondaryVenueIncidentPosture() external onlyEmergencyAuthority {
        _closeSecondaryVenueIfOpen();
        _recordEmergencyPosture(POSTURE_SECONDARY_VENUE_INCIDENT);
    }

    function activatePrimaryAndSecondaryMarketFreeze() external onlyEmergencyAuthority {
        _closePrimarySaleIfOpen();
        _closeSecondaryVenueIfOpen();
        _recordEmergencyPosture(POSTURE_PRIMARY_AND_SECONDARY_MARKET_FREEZE);
    }

    function activateRevenueAndBuybackIncidentPosture() external onlyEmergencyAuthority {
        _pauseDistributorIfNeeded();
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_REVENUE_AND_BUYBACK_INCIDENT);
    }

    function activateSettlementTokenIncidentPosture() external onlyEmergencyAuthority {
        _closePrimarySaleIfOpen();
        _closeSecondaryVenueIfOpen();
        _pauseDistributorIfNeeded();
        _pauseBuybackVaultIfNeeded();
        _recordEmergencyPosture(POSTURE_SETTLEMENT_TOKEN_INCIDENT);
    }

    function activateFullStop() external onlyEmergencyAuthority {
        _pauseTokenIfNeeded();
        _closePrimarySaleIfOpen();
        _closeSecondaryVenueIfOpen();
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
        require(msg.sender == owner || msg.sender == emergencyOperator, "owner/emergency operator only");
    }
}
