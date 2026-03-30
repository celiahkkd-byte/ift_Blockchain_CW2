// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SecondaryMarketManager} from "../contracts/SecondaryMarketManager.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract MockSecondaryVenue {}

contract SecondaryMarketManagerTest is SystemTestBase {
    function testMarketManagerCanConfigureExcludedAmmVenue() public {
        MockSecondaryVenue venue = new MockSecondaryVenue();

        _purchase(INVESTOR, 100_000 * 1e6);

        VM.prank(INVESTOR);
        assertTrue(token.transfer(address(venue), 40_000 * 1e18), "transfer to venue failed");

        marketManager.configureVenue(
            address(venue),
            SecondaryMarketManager.VenueKind.AMM,
            true,
            true,
            address(stable),
            3_000,
            1_900_000,
            6_000_000
        );

        (
            bool registered,
            bool active,
            bool claimExcluded,
            SecondaryMarketManager.VenueKind kind,
            address pairedAsset,
            uint24 feeTier,
            uint256 lowerPriceBound,
            uint256 upperPriceBound
        ) = marketManager.venueState(address(venue));

        assertTrue(registered, "venue should be registered");
        assertTrue(active, "venue should be active");
        assertTrue(claimExcluded, "venue should be excluded");
        assertEq(uint256(kind), uint256(SecondaryMarketManager.VenueKind.AMM), "venue kind mismatch");
        assertEq(pairedAsset, address(stable), "paired asset mismatch");
        assertEq(uint256(feeTier), 3_000, "fee tier mismatch");
        assertEq(lowerPriceBound, 1_900_000, "lower bound mismatch");
        assertEq(upperPriceBound, 6_000_000, "upper bound mismatch");

        assertEq(distributor.claimableSupply(), 60_000 * 1e18, "excluded venue should reduce claimable supply");
        assertEq(distributor.withdrawableRevenueOf(address(venue)), 0, "excluded venue should not accrue claims");
    }

    function testMarketManagerCanToggleVenueClaimExclusion() public {
        MockSecondaryVenue venue = new MockSecondaryVenue();

        _purchase(INVESTOR, 100_000 * 1e6);

        VM.prank(INVESTOR);
        assertTrue(token.transfer(address(venue), 40_000 * 1e18), "transfer to venue failed");

        marketManager.configureVenue(
            address(venue),
            SecondaryMarketManager.VenueKind.AMM,
            true,
            true,
            address(stable),
            3_000,
            1_900_000,
            6_000_000
        );
        assertEq(distributor.claimableSupply(), 60_000 * 1e18, "claimable supply after exclusion mismatch");

        marketManager.setVenueClaimExclusion(address(venue), false);
        assertEq(distributor.claimableSupply(), 100_000 * 1e18, "claimable supply after inclusion mismatch");
    }

    function testRecommendedAmmConfigurationUsesBuybackFloor() public {
        (address pairedAsset, uint24 feeTier, uint256 referenceBuybackPrice, uint256 lowerPriceBound, uint256 upperPriceBound)
        = marketManager.recommendedAmmConfiguration();

        assertEq(pairedAsset, address(stable), "paired asset mismatch");
        assertEq(uint256(feeTier), 3_000, "default fee tier mismatch");
        assertEq(referenceBuybackPrice, 0, "initial buyback price should be zero");
        assertEq(lowerPriceBound, 0, "initial lower bound should be zero");
        assertEq(upperPriceBound, 0, "initial upper bound should be zero");

        _queueAndExecuteBuybackPriceUpdate(2_000_000);

        (pairedAsset, feeTier, referenceBuybackPrice, lowerPriceBound, upperPriceBound) =
            marketManager.recommendedAmmConfiguration();

        assertEq(pairedAsset, address(stable), "paired asset mismatch after buyback config");
        assertEq(uint256(feeTier), 3_000, "fee tier mismatch after buyback config");
        assertEq(referenceBuybackPrice, 2_000_000, "buyback price mismatch");
        assertEq(lowerPriceBound, 1_900_000, "lower bound mismatch");
        assertEq(upperPriceBound, 6_000_000, "upper bound mismatch");
    }
}
