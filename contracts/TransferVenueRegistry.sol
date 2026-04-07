// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {BuybackVault} from "./BuybackVault.sol";
import {RevenueDistributor} from "./RevenueDistributor.sol";
import {SteamRevenueToken} from "./SteamRevenueToken.sol";
import {Owned} from "./utils/Owned.sol";

/// @title Transfer Venue Registry
/// @notice Registry and policy layer for supported SVT transfer venues and market-access metadata.
/// @dev The registry can coordinate claim exclusion for venue-held inventory through `RevenueDistributor`.
contract TransferVenueRegistry is Owned {
    enum VenueKind {
        ORDERBOOK,
        AMM,
        OTHER
    }

    uint256 public constant BPS_SCALE = 10_000;
    uint24 public constant DEFAULT_AMM_FEE_TIER = 3_000;
    uint256 public constant DEFAULT_LOWER_BOUND_BPS = 9_500;
    uint256 public constant DEFAULT_UPPER_BOUND_BPS = 30_000;

    struct VenuePolicy {
        bool registered;
        bool active;
        bool deprecated;
        bool claimExcluded;
        VenueKind kind;
        address settlementAsset;
        uint24 feeTier;
        uint256 lowerPriceBound;
        uint256 upperPriceBound;
        string venuePolicyURI;
    }

    SteamRevenueToken private immutable TOKEN;
    RevenueDistributor private immutable REVENUE_DISTRIBUTOR;
    BuybackVault private immutable BUYBACK_VAULT;
    IERC20 private immutable DEFAULT_SETTLEMENT_TOKEN;

    address public registryAdmin;
    string public transferVenuePolicyURI;

    mapping(address => VenuePolicy) private _venuePolicies;
    mapping(address => bool) public settlementAssetAllowed;

    event RegistryAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event TransferVenuePolicyURIUpdated(string previousURI, string newURI);
    event SettlementAssetPolicyUpdated(address indexed settlementAsset, bool allowed);
    event VenueRegistered(
        address indexed venue,
        VenueKind kind,
        bool active,
        bool claimExcluded,
        address indexed settlementAsset,
        uint24 feeTier,
        uint256 lowerPriceBound,
        uint256 upperPriceBound,
        string venuePolicyURI
    );
    event VenueStatusUpdated(address indexed venue, bool active);
    event VenueDeprecationUpdated(address indexed venue, bool deprecated, string venuePolicyURI);
    event VenueClaimExclusionUpdated(address indexed venue, bool excluded);
    event VenuePolicyURIUpdated(address indexed venue, string previousURI, string newURI);

    /// @notice Deploys the transfer-venue registry for an existing product stack.
    /// @param initialOwner Owner with authority over venue policy.
    /// @param tokenAddress Product token whose venues are being governed.
    /// @param revenueDistributorAddress Distributor used for claim-exclusion updates.
    /// @param buybackVaultAddress Buyback vault used for reference AMM configuration.
    /// @param settlementTokenAddress Default settlement asset for registered venues.
    /// @param transferVenuePolicyUri_ URI to the published transfer-venue policy.
    constructor(
        address initialOwner,
        address tokenAddress,
        address revenueDistributorAddress,
        address buybackVaultAddress,
        address settlementTokenAddress,
        string memory transferVenuePolicyUri_
    ) Owned(initialOwner) {
        require(tokenAddress != address(0), "token=0");
        require(revenueDistributorAddress != address(0), "distributor=0");
        require(buybackVaultAddress != address(0), "buyback=0");
        require(settlementTokenAddress != address(0), "settlement=0");

        TOKEN = SteamRevenueToken(tokenAddress);
        REVENUE_DISTRIBUTOR = RevenueDistributor(revenueDistributorAddress);
        BUYBACK_VAULT = BuybackVault(buybackVaultAddress);
        DEFAULT_SETTLEMENT_TOKEN = IERC20(settlementTokenAddress);
        transferVenuePolicyURI = transferVenuePolicyUri_;
        settlementAssetAllowed[settlementTokenAddress] = true;

        emit SettlementAssetPolicyUpdated(settlementTokenAddress, true);
    }

    /// @notice Returns the product token governed by this registry.
    /// @return The SVT token instance.
    function productToken() public view returns (SteamRevenueToken) {
        return TOKEN;
    }

    /// @notice Returns the revenue distributor updated when claim-exclusion policy changes.
    /// @return The live revenue distributor instance.
    function revenueDistributor() public view returns (RevenueDistributor) {
        return REVENUE_DISTRIBUTOR;
    }

    /// @notice Returns the buyback vault used for reference pricing hints.
    /// @return The live buyback vault instance.
    function buybackVault() public view returns (BuybackVault) {
        return BUYBACK_VAULT;
    }

    /// @notice Returns the default settlement asset for registered venues.
    /// @return The default settlement token instance.
    function defaultSettlementToken() public view returns (IERC20) {
        return DEFAULT_SETTLEMENT_TOKEN;
    }

    function setRegistryAdmin(address newAdmin) external onlyOwner {
        emit RegistryAdminUpdated(registryAdmin, newAdmin);
        registryAdmin = newAdmin;
    }

    function setTransferVenuePolicyURI(string calldata newTransferVenuePolicyURI) external {
        require(msg.sender == owner || msg.sender == registryAdmin, "owner/registry admin only");
        emit TransferVenuePolicyURIUpdated(transferVenuePolicyURI, newTransferVenuePolicyURI);
        transferVenuePolicyURI = newTransferVenuePolicyURI;
    }

    function setSettlementAssetAllowed(address settlementAsset, bool allowed) external {
        require(msg.sender == owner || msg.sender == registryAdmin, "owner/registry admin only");
        require(settlementAsset != address(0), "settlement=0");
        settlementAssetAllowed[settlementAsset] = allowed;
        emit SettlementAssetPolicyUpdated(settlementAsset, allowed);
    }

    /// @notice Registers or refreshes policy for a supported venue.
    /// @param venue Venue contract address.
    /// @param kind Venue kind such as orderbook or AMM.
    /// @param active True when the venue should be treated as active.
    /// @param claimExcluded True when venue-held inventory should be excluded from claims.
    /// @param settlementAsset Settlement asset used by the venue.
    /// @param feeTier Fee tier hint for AMM-style venues.
    /// @param lowerPriceBound Lower reference price bound for AMM-style venues.
    /// @param upperPriceBound Upper reference price bound for AMM-style venues.
    /// @param venuePolicyURI URI to the venue-specific policy artifact.
    function registerVenue(
        address venue,
        VenueKind kind,
        bool active,
        bool claimExcluded,
        address settlementAsset,
        uint24 feeTier,
        uint256 lowerPriceBound,
        uint256 upperPriceBound,
        string calldata venuePolicyURI
    ) external {
        require(msg.sender == owner || msg.sender == registryAdmin, "owner/registry admin only");
        require(venue != address(0), "venue=0");
        require(venue.code.length > 0, "venue not contract");
        require(lowerPriceBound <= upperPriceBound, "invalid price band");

        if (kind == VenueKind.AMM || kind == VenueKind.ORDERBOOK) {
            require(settlementAsset != address(0), "settlement asset=0");
            require(settlementAssetAllowed[settlementAsset], "settlement asset unsupported");
        }
        if (kind == VenueKind.AMM) {
            require(feeTier > 0, "feeTier=0");
        }

        VenuePolicy storage venuePolicy = _venuePolicies[venue];
        bool currentExclusion = venuePolicy.claimExcluded;

        venuePolicy.registered = true;
        venuePolicy.active = active;
        venuePolicy.deprecated = false;
        venuePolicy.claimExcluded = claimExcluded;
        venuePolicy.kind = kind;
        venuePolicy.settlementAsset = settlementAsset;
        venuePolicy.feeTier = feeTier;
        venuePolicy.lowerPriceBound = lowerPriceBound;
        venuePolicy.upperPriceBound = upperPriceBound;
        venuePolicy.venuePolicyURI = venuePolicyURI;

        if (currentExclusion != claimExcluded) {
            REVENUE_DISTRIBUTOR.setSecondaryMarketVenueExcluded(venue, claimExcluded);
            emit VenueClaimExclusionUpdated(venue, claimExcluded);
        }

        emit VenueRegistered(
            venue,
            kind,
            active,
            claimExcluded,
            settlementAsset,
            feeTier,
            lowerPriceBound,
            upperPriceBound,
            venuePolicyURI
        );
    }

    /// @notice Activates or deactivates a registered venue.
    /// @param venue Venue address to update.
    /// @param active True when the venue should be treated as active.
    function setVenueActive(address venue, bool active) external {
        require(msg.sender == owner || msg.sender == registryAdmin, "owner/registry admin only");
        require(_venuePolicies[venue].registered, "venue not registered");
        require(!_venuePolicies[venue].deprecated || !active, "deprecated venue");
        _venuePolicies[venue].active = active;
        emit VenueStatusUpdated(venue, active);
    }

    /// @notice Deprecates or un-deprecates a registered venue and refreshes its policy URI.
    /// @param venue Venue address to update.
    /// @param deprecated True when the venue should be treated as deprecated.
    /// @param venuePolicyURI Updated venue policy URI.
    function setVenueDeprecated(address venue, bool deprecated, string calldata venuePolicyURI) external {
        require(msg.sender == owner || msg.sender == registryAdmin, "owner/registry admin only");
        require(_venuePolicies[venue].registered, "venue not registered");

        _venuePolicies[venue].deprecated = deprecated;
        if (deprecated) {
            _venuePolicies[venue].active = false;
        }

        string memory previousURI = _venuePolicies[venue].venuePolicyURI;
        _venuePolicies[venue].venuePolicyURI = venuePolicyURI;

        emit VenueDeprecationUpdated(venue, deprecated, venuePolicyURI);
        emit VenuePolicyURIUpdated(venue, previousURI, venuePolicyURI);
    }

    /// @notice Toggles whether a registered venue's inventory is excluded from holder claims.
    /// @param venue Venue address to update.
    /// @param excluded True when the venue inventory should be claim-excluded.
    function setVenueClaimExclusion(address venue, bool excluded) external {
        require(msg.sender == owner || msg.sender == registryAdmin, "owner/registry admin only");
        require(_venuePolicies[venue].registered, "venue not registered");

        bool currentExcluded = _venuePolicies[venue].claimExcluded;
        require(currentExcluded != excluded, "venue exclusion unchanged");

        _venuePolicies[venue].claimExcluded = excluded;
        REVENUE_DISTRIBUTOR.setSecondaryMarketVenueExcluded(venue, excluded);

        emit VenueClaimExclusionUpdated(venue, excluded);
    }

    function setVenuePolicyURI(address venue, string calldata venuePolicyURI) external {
        require(msg.sender == owner || msg.sender == registryAdmin, "owner/registry admin only");
        require(_venuePolicies[venue].registered, "venue not registered");
        string memory previousURI = _venuePolicies[venue].venuePolicyURI;
        _venuePolicies[venue].venuePolicyURI = venuePolicyURI;
        emit VenuePolicyURIUpdated(venue, previousURI, venuePolicyURI);
    }

    function isVenueTransferEnabled(address venue) external view returns (bool) {
        VenuePolicy storage venuePolicy = _venuePolicies[venue];
        return venuePolicy.registered && venuePolicy.active && !venuePolicy.deprecated;
    }

    /// @notice Returns the full stored policy state for a venue.
    /// @param venue Venue address to inspect.
    /// @return registered True when the venue has been registered.
    /// @return active True when the venue is active.
    /// @return deprecated True when the venue has been deprecated.
    /// @return claimExcluded True when venue-held inventory is excluded from claims.
    /// @return kind Venue kind classification.
    /// @return settlementAsset Settlement asset used by the venue.
    /// @return feeTier Fee tier hint for AMM-style venues.
    /// @return lowerPriceBound Lower reference price bound.
    /// @return upperPriceBound Upper reference price bound.
    /// @return venuePolicyURI URI to the venue-specific policy artifact.
    function venueState(address venue)
        external
        view
        returns (
            bool registered,
            bool active,
            bool deprecated,
            bool claimExcluded,
            VenueKind kind,
            address settlementAsset,
            uint24 feeTier,
            uint256 lowerPriceBound,
            uint256 upperPriceBound,
            string memory venuePolicyURI
        )
    {
        VenuePolicy storage venuePolicy = _venuePolicies[venue];
        return (
            venuePolicy.registered,
            venuePolicy.active,
            venuePolicy.deprecated,
            venuePolicy.claimExcluded,
            venuePolicy.kind,
            venuePolicy.settlementAsset,
            venuePolicy.feeTier,
            venuePolicy.lowerPriceBound,
            venuePolicy.upperPriceBound,
            venuePolicy.venuePolicyURI
        );
    }

    /// @notice Returns a reference AMM configuration anchored to the current buyback floor when available.
    /// @return settlementAsset Default settlement asset for the suggested venue.
    /// @return feeTier Suggested AMM fee tier.
    /// @return referenceBuybackPrice Current buyback reference price.
    /// @return lowerPriceBound Suggested lower price bound.
    /// @return upperPriceBound Suggested upper price bound.
    function recommendedAmmConfiguration()
        external
        view
        returns (
            address settlementAsset,
            uint24 feeTier,
            uint256 referenceBuybackPrice,
            uint256 lowerPriceBound,
            uint256 upperPriceBound
        )
    {
        uint256 buybackPrice = BUYBACK_VAULT.buybackPricePerToken();
        settlementAsset = address(DEFAULT_SETTLEMENT_TOKEN);
        feeTier = DEFAULT_AMM_FEE_TIER;
        referenceBuybackPrice = buybackPrice;

        if (buybackPrice == 0) {
            return (settlementAsset, feeTier, 0, 0, 0);
        }

        lowerPriceBound = (buybackPrice * DEFAULT_LOWER_BOUND_BPS) / BPS_SCALE;
        upperPriceBound = (buybackPrice * DEFAULT_UPPER_BOUND_BPS) / BPS_SCALE;
    }
}
