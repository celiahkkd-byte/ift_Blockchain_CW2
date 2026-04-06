// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface ITransferVenueRegistryFull is IRemixOwned {
    function BPS_SCALE() external view returns (uint256);
    function DEFAULT_AMM_FEE_TIER() external view returns (uint24);
    function DEFAULT_LOWER_BOUND_BPS() external view returns (uint256);
    function DEFAULT_UPPER_BOUND_BPS() external view returns (uint256);
    function registryAdmin() external view returns (address);
    function transferVenuePolicyURI() external view returns (string memory);
    function settlementAssetAllowed(address settlementAsset) external view returns (bool);

    function productToken() external view returns (address);
    function revenueDistributor() external view returns (address);
    function buybackVault() external view returns (address);
    function defaultSettlementToken() external view returns (address);
    function setRegistryAdmin(address newAdmin) external;
    function setTransferVenuePolicyURI(string calldata newTransferVenuePolicyURI) external;
    function setSettlementAssetAllowed(address settlementAsset, bool allowed) external;
    function registerVenue(
        address venue,
        IRemixSharedTypes.VenueKind kind,
        bool active,
        bool claimExcluded,
        address settlementAsset,
        uint24 feeTier,
        uint256 lowerPriceBound,
        uint256 upperPriceBound,
        string calldata venuePolicyURI
    ) external;
    function setVenueActive(address venue, bool active) external;
    function setVenueDeprecated(address venue, bool deprecated, string calldata venuePolicyURI) external;
    function setVenueClaimExclusion(address venue, bool excluded) external;
    function setVenuePolicyURI(address venue, string calldata venuePolicyURI) external;
    function isVenueTransferEnabled(address venue) external view returns (bool);
    function venueState(address venue)
        external
        view
        returns (
            bool registered,
            bool active,
            bool deprecated,
            bool claimExcluded,
            IRemixSharedTypes.VenueKind kind,
            address settlementAsset,
            uint24 feeTier,
            uint256 lowerPriceBound,
            uint256 upperPriceBound,
            string memory venuePolicyURI
        );
    function recommendedAmmConfiguration()
        external
        view
        returns (
            address settlementAsset,
            uint24 feeTier,
            uint256 referenceBuybackPrice,
            uint256 lowerPriceBound,
            uint256 upperPriceBound
        );
}
