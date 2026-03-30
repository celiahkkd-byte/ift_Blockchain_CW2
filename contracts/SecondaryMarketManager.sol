// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {BuybackVault} from "./BuybackVault.sol";
import {RevenueDistributor} from "./RevenueDistributor.sol";
import {SteamRevenueToken} from "./SteamRevenueToken.sol";
import {Owned} from "./utils/Owned.sol";

contract SecondaryMarketManager is Owned {
    enum VenueKind {
        AMM,
        ORDERBOOK,
        OTHER
    }

    uint256 public constant BPS_SCALE = 10_000;
    uint24 public constant DEFAULT_AMM_FEE_TIER = 3_000;
    uint256 public constant DEFAULT_LOWER_BOUND_BPS = 9_500;
    uint256 public constant DEFAULT_UPPER_BOUND_BPS = 30_000;

    struct VenueConfig {
        bool registered;
        bool active;
        bool claimExcluded;
        VenueKind kind;
        address pairedAsset;
        uint24 feeTier;
        uint256 lowerPriceBound;
        uint256 upperPriceBound;
    }

    SteamRevenueToken private immutable TOKEN;
    RevenueDistributor private immutable REVENUE_DISTRIBUTOR;
    BuybackVault private immutable BUYBACK_VAULT;
    IERC20 private immutable SETTLEMENT_TOKEN;

    address public marketAdmin;
    string public marketAccessURI;

    mapping(address => VenueConfig) private _venueConfigs;

    event MarketAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event MarketAccessURIUpdated(string previousURI, string newURI);
    event VenueConfigured(
        address indexed venue,
        VenueKind kind,
        bool active,
        bool claimExcluded,
        address indexed pairedAsset,
        uint24 feeTier,
        uint256 lowerPriceBound,
        uint256 upperPriceBound
    );
    event VenueStatusUpdated(address indexed venue, bool active);
    event VenueClaimExclusionUpdated(address indexed venue, bool excluded);

    constructor(
        address initialOwner,
        address tokenAddress,
        address revenueDistributorAddress,
        address buybackVaultAddress,
        address settlementTokenAddress,
        string memory marketAccessUri_
    ) Owned(initialOwner) {
        require(tokenAddress != address(0), "token=0");
        require(revenueDistributorAddress != address(0), "distributor=0");
        require(buybackVaultAddress != address(0), "buyback=0");
        require(settlementTokenAddress != address(0), "settlement=0");

        TOKEN = SteamRevenueToken(tokenAddress);
        REVENUE_DISTRIBUTOR = RevenueDistributor(revenueDistributorAddress);
        BUYBACK_VAULT = BuybackVault(buybackVaultAddress);
        SETTLEMENT_TOKEN = IERC20(settlementTokenAddress);
        marketAccessURI = marketAccessUri_;
    }

    function productToken() public view returns (SteamRevenueToken) {
        return TOKEN;
    }

    function revenueDistributor() public view returns (RevenueDistributor) {
        return REVENUE_DISTRIBUTOR;
    }

    function buybackVault() public view returns (BuybackVault) {
        return BUYBACK_VAULT;
    }

    function settlementToken() public view returns (IERC20) {
        return SETTLEMENT_TOKEN;
    }

    function setMarketAdmin(address newAdmin) external onlyOwner {
        emit MarketAdminUpdated(marketAdmin, newAdmin);
        marketAdmin = newAdmin;
    }

    function setMarketAccessURI(string calldata newMarketAccessURI) external {
        require(msg.sender == owner || msg.sender == marketAdmin, "owner/market admin only");
        emit MarketAccessURIUpdated(marketAccessURI, newMarketAccessURI);
        marketAccessURI = newMarketAccessURI;
    }

    function configureVenue(
        address venue,
        VenueKind kind,
        bool active,
        bool claimExcluded,
        address pairedAsset,
        uint24 feeTier,
        uint256 lowerPriceBound,
        uint256 upperPriceBound
    ) external {
        require(msg.sender == owner || msg.sender == marketAdmin, "owner/market admin only");
        require(venue != address(0), "venue=0");
        require(venue.code.length > 0, "venue not contract");
        require(kind != VenueKind.AMM || pairedAsset != address(0), "paired asset=0");
        require(kind != VenueKind.AMM || feeTier > 0, "feeTier=0");
        require(lowerPriceBound <= upperPriceBound, "invalid price band");

        VenueConfig storage venueConfig = _venueConfigs[venue];
        bool currentExclusion = venueConfig.claimExcluded;

        venueConfig.registered = true;
        venueConfig.active = active;
        venueConfig.claimExcluded = claimExcluded;
        venueConfig.kind = kind;
        venueConfig.pairedAsset = pairedAsset;
        venueConfig.feeTier = feeTier;
        venueConfig.lowerPriceBound = lowerPriceBound;
        venueConfig.upperPriceBound = upperPriceBound;

        if (currentExclusion != claimExcluded) {
            REVENUE_DISTRIBUTOR.setSecondaryMarketVenueExcluded(venue, claimExcluded);
            emit VenueClaimExclusionUpdated(venue, claimExcluded);
        }

        emit VenueConfigured(venue, kind, active, claimExcluded, pairedAsset, feeTier, lowerPriceBound, upperPriceBound);
    }

    function setVenueActive(address venue, bool active) external {
        require(msg.sender == owner || msg.sender == marketAdmin, "owner/market admin only");
        require(_venueConfigs[venue].registered, "venue not registered");
        _venueConfigs[venue].active = active;
        emit VenueStatusUpdated(venue, active);
    }

    function setVenueClaimExclusion(address venue, bool excluded) external {
        require(msg.sender == owner || msg.sender == marketAdmin, "owner/market admin only");
        require(_venueConfigs[venue].registered, "venue not registered");

        bool currentExcluded = _venueConfigs[venue].claimExcluded;
        require(currentExcluded != excluded, "venue exclusion unchanged");

        _venueConfigs[venue].claimExcluded = excluded;
        REVENUE_DISTRIBUTOR.setSecondaryMarketVenueExcluded(venue, excluded);

        emit VenueClaimExclusionUpdated(venue, excluded);
    }

    function venueState(address venue)
        external
        view
        returns (
            bool registered,
            bool active,
            bool claimExcluded,
            VenueKind kind,
            address pairedAsset,
            uint24 feeTier,
            uint256 lowerPriceBound,
            uint256 upperPriceBound
        )
    {
        VenueConfig storage venueConfig = _venueConfigs[venue];
        return (
            venueConfig.registered,
            venueConfig.active,
            venueConfig.claimExcluded,
            venueConfig.kind,
            venueConfig.pairedAsset,
            venueConfig.feeTier,
            venueConfig.lowerPriceBound,
            venueConfig.upperPriceBound
        );
    }

    function recommendedAmmConfiguration()
        external
        view
        returns (
            address pairedAsset,
            uint24 feeTier,
            uint256 referenceBuybackPrice,
            uint256 lowerPriceBound,
            uint256 upperPriceBound
        )
    {
        uint256 buybackPrice = BUYBACK_VAULT.buybackPricePerToken();
        pairedAsset = address(SETTLEMENT_TOKEN);
        feeTier = DEFAULT_AMM_FEE_TIER;
        referenceBuybackPrice = buybackPrice;

        if (buybackPrice == 0) {
            return (pairedAsset, feeTier, 0, 0, 0);
        }

        lowerPriceBound = (buybackPrice * DEFAULT_LOWER_BOUND_BPS) / BPS_SCALE;
        upperPriceBound = (buybackPrice * DEFAULT_UPPER_BOUND_BPS) / BPS_SCALE;
    }
}
