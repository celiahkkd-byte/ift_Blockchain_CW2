// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {TransferVenueRegistry} from "../contracts/TransferVenueRegistry.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract MockSecondaryVenue {}

contract TransferVenueRegistryTest is SystemTestBase {
    function testRegistryCanRegisterExcludedAmmVenue() public {
        MockSecondaryVenue venue = new MockSecondaryVenue();

        _purchase(INVESTOR, 100_000 * 1e6);

        VM.prank(INVESTOR);
        assertTrue(token.transfer(address(venue), 40_000 * 1e18), "transfer to venue failed");

        venueRegistry.registerVenue(
            address(venue),
            TransferVenueRegistry.VenueKind.AMM,
            true,
            true,
            address(stable),
            3_000,
            1_900_000,
            6_000_000,
            "ipfs://steam/venues/mock-amm.json"
        );

        (
            bool registered,
            bool active,
            bool deprecated,
            bool claimExcluded,
            TransferVenueRegistry.VenueKind kind,
            address settlementAsset,
            uint24 feeTier,
            uint256 lowerPriceBound,
            uint256 upperPriceBound,
            string memory venuePolicyURI
        ) = venueRegistry.venueState(address(venue));

        assertTrue(registered, "venue should be registered");
        assertTrue(active, "venue should be active");
        assertTrue(!deprecated, "venue should not be deprecated");
        assertTrue(claimExcluded, "venue should be excluded");
        assertEq(uint256(kind), uint256(TransferVenueRegistry.VenueKind.AMM), "venue kind mismatch");
        assertEq(settlementAsset, address(stable), "settlement asset mismatch");
        assertEq(uint256(feeTier), 3_000, "fee tier mismatch");
        assertEq(lowerPriceBound, 1_900_000, "lower bound mismatch");
        assertEq(upperPriceBound, 6_000_000, "upper bound mismatch");
        assertEq(venuePolicyURI, "ipfs://steam/venues/mock-amm.json", "venue policy uri mismatch");

        assertEq(distributor.claimableSupply(), 60_000 * 1e18, "excluded venue should reduce claimable supply");
        assertEq(distributor.withdrawableRevenueOf(address(venue)), 0, "excluded venue should not accrue claims");
    }

    function testRegistryCanToggleVenueClaimExclusion() public {
        MockSecondaryVenue venue = new MockSecondaryVenue();

        _purchase(INVESTOR, 100_000 * 1e6);

        VM.prank(INVESTOR);
        assertTrue(token.transfer(address(venue), 40_000 * 1e18), "transfer to venue failed");

        venueRegistry.registerVenue(
            address(venue),
            TransferVenueRegistry.VenueKind.AMM,
            true,
            true,
            address(stable),
            3_000,
            1_900_000,
            6_000_000,
            "ipfs://steam/venues/mock-amm.json"
        );
        assertEq(distributor.claimableSupply(), 60_000 * 1e18, "claimable supply after exclusion mismatch");

        venueRegistry.setVenueClaimExclusion(address(venue), false);
        assertEq(distributor.claimableSupply(), 100_000 * 1e18, "claimable supply after inclusion mismatch");
    }

    function testRegistryRequiresSettlementAssetToBeAllowed() public {
        MockSecondaryVenue venue = new MockSecondaryVenue();
        address unsupportedSettlementAsset = address(auxiliaryToken);

        (bool success,) = address(venueRegistry).call(
            abi.encodeWithSelector(
                venueRegistry.registerVenue.selector,
                address(venue),
                TransferVenueRegistry.VenueKind.ORDERBOOK,
                true,
                false,
                unsupportedSettlementAsset,
                uint24(0),
                uint256(0),
                uint256(0),
                "ipfs://steam/venues/mock-orderbook.json"
            )
        );
        assertTrue(!success, "unsupported settlement asset should fail");

        venueRegistry.setSettlementAssetAllowed(unsupportedSettlementAsset, true);
        venueRegistry.registerVenue(
            address(venue),
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            false,
            unsupportedSettlementAsset,
            0,
            0,
            0,
            "ipfs://steam/venues/mock-orderbook.json"
        );

        assertTrue(venueRegistry.settlementAssetAllowed(unsupportedSettlementAsset), "settlement asset should be allowed");
    }

    function testRegistryCanDeprecateVenueAndDisableTransferStatus() public {
        MockSecondaryVenue venue = new MockSecondaryVenue();

        venueRegistry.registerVenue(
            address(venue),
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            false,
            address(stable),
            0,
            0,
            0,
            "ipfs://steam/venues/mock-orderbook.json"
        );
        assertTrue(venueRegistry.isVenueTransferEnabled(address(venue)), "venue should start enabled");

        venueRegistry.setVenueDeprecated(address(venue), true, "ipfs://steam/venues/mock-orderbook-deprecated.json");

        (
            bool registered,
            bool active,
            bool deprecated,
            ,
            ,
            ,
            ,
            ,
            ,
            string memory venuePolicyURI
        ) = venueRegistry.venueState(address(venue));

        assertTrue(registered, "venue should stay registered");
        assertTrue(!active, "deprecated venue should not stay active");
        assertTrue(deprecated, "venue should be deprecated");
        assertEq(
            venuePolicyURI,
            "ipfs://steam/venues/mock-orderbook-deprecated.json",
            "deprecated venue policy uri mismatch"
        );
        assertTrue(!venueRegistry.isVenueTransferEnabled(address(venue)), "deprecated venue should not be transfer enabled");
    }

    function testRecommendedAmmConfigurationUsesBuybackFloor() public {
        (address settlementAsset, uint24 feeTier, uint256 referenceBuybackPrice, uint256 lowerPriceBound, uint256 upperPriceBound)
        = venueRegistry.recommendedAmmConfiguration();

        assertEq(settlementAsset, address(stable), "settlement asset mismatch");
        assertEq(uint256(feeTier), 3_000, "default fee tier mismatch");
        assertEq(referenceBuybackPrice, 0, "initial buyback price should be zero");
        assertEq(lowerPriceBound, 0, "initial lower bound should be zero");
        assertEq(upperPriceBound, 0, "initial upper bound should be zero");

        _queueAndExecuteBuybackPriceUpdate(2_000_000);

        (settlementAsset, feeTier, referenceBuybackPrice, lowerPriceBound, upperPriceBound) =
            venueRegistry.recommendedAmmConfiguration();

        assertEq(settlementAsset, address(stable), "settlement asset mismatch after buyback config");
        assertEq(uint256(feeTier), 3_000, "fee tier mismatch after buyback config");
        assertEq(referenceBuybackPrice, 2_000_000, "buyback price mismatch");
        assertEq(lowerPriceBound, 1_900_000, "lower bound mismatch");
        assertEq(upperPriceBound, 6_000_000, "upper bound mismatch");
    }
}
