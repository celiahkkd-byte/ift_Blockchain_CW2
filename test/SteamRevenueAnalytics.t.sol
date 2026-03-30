// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MockStablecoin} from "../contracts/mocks/MockStablecoin.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";
import {SteamRevenueAnalytics} from "../contracts/analytics/SteamRevenueAnalytics.sol";

interface Vm {
    function prank(address newSender) external;
    function startPrank(address newSender) external;
    function stopPrank() external;
}

contract TestBase {
    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function assertEq(uint256 left, uint256 right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(address left, address right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(string memory left, string memory right, string memory err) internal pure {
        require(keccak256(bytes(left)) == keccak256(bytes(right)), err);
    }

    function assertTrue(bool condition, string memory err) internal pure {
        require(condition, err);
    }
}

contract SteamRevenueAnalyticsTest is TestBase {
    uint256 internal constant INITIAL_SUPPLY = 1_000_000 * 1e18;
    uint256 internal constant SALE_INVENTORY = 400_000 * 1e18;
    uint256 internal constant STABLE_INITIAL_SUPPLY = 2_000_000 * 1e6;
    uint256 internal constant TOKEN_PRICE = 1_000_000;
    uint256 internal constant BPS_SCALE = 10_000;

    address internal constant TREASURY = address(0xCAFE);
    address internal constant INVESTOR = address(0xBEEF);
    address internal constant RESIDUAL_RECIPIENT = address(0xFEE1);
    address internal constant REFERENCE_ORACLE = address(0x0A11CE);
    address internal constant EXTERNAL_RECIPIENT = address(0xD00D);

    string internal constant ASSET_REFERENCE = "Steam Network Revenue Pool - Park A";
    string internal constant CONTRACT_URI = "ipfs://steam/contract.json";
    string internal constant ASSET_DOCUMENT_URI = "ipfs://steam/asset.json";
    string internal constant POLICY_URI = "ipfs://steam/policy.json";
    string internal constant REPORT_URI = "ipfs://steam/reports/2026-04.json";

    MockStablecoin internal stable;
    SteamRevenueToken internal token;
    PrimaryIssuancePool internal pool;
    SteamRevenueAnalytics internal analytics;

    function setUp() public {
        stable = new MockStablecoin("Mock USD", "mUSD", 6, address(this), STABLE_INITIAL_SUPPLY);
        token = new SteamRevenueToken(
            address(this),
            TREASURY,
            address(stable),
            INITIAL_SUPPLY,
            ASSET_REFERENCE,
            CONTRACT_URI,
            ASSET_DOCUMENT_URI,
            POLICY_URI
        );
        pool = new PrimaryIssuancePool(address(this), address(token), address(stable), address(this), TOKEN_PRICE);
        analytics = new SteamRevenueAnalytics(address(token), address(pool));

        VM.prank(TREASURY);
        assertTrue(token.transfer(address(pool), SALE_INVENTORY), "sale inventory transfer failed");

        stable.mint(INVESTOR, 200_000 * 1e6);
    }

    function _simulateUnexpectedPayoutOutflow(uint256 amount) internal {
        VM.prank(address(token));
        assertTrue(stable.transfer(EXTERNAL_RECIPIENT, amount), "simulated payout drain failed");
    }

    function testInventoryAndPoolStateReflectPrimarySaleLifecycle() public {
        (uint256 totalSupply_, uint256 treasuryInventory_, uint256 salePoolInventory_, uint256 circulatingSupply_) =
            analytics.inventoryState();

        assertEq(totalSupply_, INITIAL_SUPPLY, "initial total supply mismatch");
        assertEq(treasuryInventory_, INITIAL_SUPPLY - SALE_INVENTORY, "initial treasury inventory mismatch");
        assertEq(salePoolInventory_, SALE_INVENTORY, "initial sale pool inventory mismatch");
        assertEq(circulatingSupply_, 0, "initial circulating supply mismatch");

        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 100_000 * 1e6);
        pool.purchase(100_000 * 1e6, INVESTOR);
        VM.stopPrank();

        (totalSupply_, treasuryInventory_, salePoolInventory_, circulatingSupply_) = analytics.inventoryState();

        assertEq(totalSupply_, INITIAL_SUPPLY, "post-sale total supply mismatch");
        assertEq(treasuryInventory_, INITIAL_SUPPLY - SALE_INVENTORY, "post-sale treasury inventory mismatch");
        assertEq(salePoolInventory_, 300_000 * 1e18, "post-sale pool inventory mismatch");
        assertEq(circulatingSupply_, 100_000 * 1e18, "post-sale circulating supply mismatch");

        (
            address proceedsRecipient_,
            uint256 pricePerToken_,
            bool saleClosed_,
            uint256 totalPaymentsCollected_,
            uint256 totalTokensSold_,
            uint256 remainingInventory_
        ) = analytics.poolState();

        assertEq(proceedsRecipient_, address(this), "pool proceeds recipient mismatch");
        assertEq(pricePerToken_, TOKEN_PRICE, "pool price mismatch");
        assertTrue(!saleClosed_, "sale should remain open");
        assertEq(totalPaymentsCollected_, 100_000 * 1e6, "pool payments mismatch");
        assertEq(totalTokensSold_, 100_000 * 1e18, "pool tokens sold mismatch");
        assertEq(remainingInventory_, 300_000 * 1e18, "pool remaining inventory mismatch");
    }

    function testRevenueStateReflectsCoverageAndShortfallSeparatelyFromBuybackReserve() public {
        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 100_000 * 1e6);
        pool.purchase(100_000 * 1e6, INVESTOR);
        VM.stopPrank();

        stable.approve(address(token), 1_000 * 1e6);
        token.depositRevenue(1_000 * 1e6, "2026-10", "October net cash flow", REPORT_URI, keccak256("2026-10-report"));

        stable.approve(address(token), 200 * 1e6);
        token.fundBuybackReserve(200 * 1e6);

        (
            uint256 totalRevenueDeposited_,
            uint256 totalRevenueClaimed_,
            uint256 totalClaimableRevenue_,
            uint256 payoutTokenAvailableForClaims_,
            uint256 claimLiquidityCoverageBps_,
            uint256 claimLiquidityShortfall_
        ) = analytics.revenueState();

        assertEq(totalRevenueDeposited_, 1_000 * 1e6, "revenue deposited mismatch");
        assertEq(totalRevenueClaimed_, 0, "revenue claimed mismatch");
        assertEq(totalClaimableRevenue_, 1_000 * 1e6, "claimable revenue mismatch");
        assertEq(payoutTokenAvailableForClaims_, 1_000 * 1e6, "claim liquidity mismatch");
        assertEq(claimLiquidityCoverageBps_, BPS_SCALE, "claim coverage should be full");
        assertEq(claimLiquidityShortfall_, 0, "claim shortfall should be zero");

        _simulateUnexpectedPayoutOutflow(950 * 1e6);

        (
            totalRevenueDeposited_,
            totalRevenueClaimed_,
            totalClaimableRevenue_,
            payoutTokenAvailableForClaims_,
            claimLiquidityCoverageBps_,
            claimLiquidityShortfall_
        ) = analytics.revenueState();

        assertEq(totalRevenueDeposited_, 1_000 * 1e6, "revenue deposited should remain unchanged");
        assertEq(totalRevenueClaimed_, 0, "revenue claimed should remain unchanged");
        assertEq(totalClaimableRevenue_, 1_000 * 1e6, "claimable revenue should remain unchanged");
        assertEq(payoutTokenAvailableForClaims_, 50 * 1e6, "claims liquidity should reflect the shortfall");
        assertEq(claimLiquidityCoverageBps_, 500, "claim coverage ratio mismatch");
        assertEq(claimLiquidityShortfall_, 950 * 1e6, "claim shortfall mismatch");

        (
            bool buybackActive_,
            bool buybackWindowOpen_,
            uint256 buybackPricePerToken_,
            uint256 buybackReserveBalance_,
            uint256 actualPayoutTokenBalance_,
            uint256 buybackLiquidityCoverageBps_,
            uint256 buybackReserveShortfall_
        ) = analytics.buybackState();

        assertTrue(!buybackActive_, "buyback should remain inactive");
        assertTrue(buybackWindowOpen_, "default buyback window should read as open");
        assertEq(buybackPricePerToken_, 0, "buyback price should remain unset");
        assertEq(buybackReserveBalance_, 200 * 1e6, "buyback reserve mismatch");
        assertEq(actualPayoutTokenBalance_, 250 * 1e6, "actual payout balance mismatch");
        assertEq(buybackLiquidityCoverageBps_, BPS_SCALE, "buyback coverage should remain full");
        assertEq(buybackReserveShortfall_, 0, "buyback reserve should remain fully funded");
    }

    function testBuybackStateReportsReserveShortfallWhenBalanceFallsBelowReserve() public {
        token.setBuybackPricePerToken(2_000_000);
        token.setBuybackActive(true);

        stable.approve(address(token), 200 * 1e6);
        token.fundBuybackReserve(200 * 1e6);
        _simulateUnexpectedPayoutOutflow(50 * 1e6);

        (
            bool buybackActive_,
            bool buybackWindowOpen_,
            uint256 buybackPricePerToken_,
            uint256 buybackReserveBalance_,
            uint256 actualPayoutTokenBalance_,
            uint256 buybackLiquidityCoverageBps_,
            uint256 buybackReserveShortfall_
        ) = analytics.buybackState();

        assertTrue(buybackActive_, "buyback should be active");
        assertTrue(buybackWindowOpen_, "buyback window should be open by default");
        assertEq(buybackPricePerToken_, 2_000_000, "buyback price mismatch");
        assertEq(buybackReserveBalance_, 200 * 1e6, "buyback reserve mismatch");
        assertEq(actualPayoutTokenBalance_, 150 * 1e6, "actual payout balance mismatch");
        assertEq(buybackLiquidityCoverageBps_, 7_500, "buyback coverage ratio mismatch");
        assertEq(buybackReserveShortfall_, 50 * 1e6, "buyback reserve shortfall mismatch");
    }

    function testPolicyAndOperationalStateReflectCurrentConfiguration() public {
        token.setHolderRevenueShareBps(7_000);
        token.setResidualRevenueRecipient(RESIDUAL_RECIPIENT);
        token.setReferenceOracle(REFERENCE_ORACLE);
        token.setPolicyURI("ipfs://steam/policy-v2.json");
        token.setMinimumBuybackNoticePeriod(3 days);

        stable.approve(address(token), 100 * 1e6);
        token.depositRevenue(100 * 1e6, "2026-11", "November net cash flow", REPORT_URI, keccak256("2026-11-report"));
        token.pause();

        (
            uint256 holderRevenueShareBps_,
            address residualRevenueRecipient_,
            string memory policyUri_,
            address referenceOracle_
        ) = analytics.policyState();

        assertEq(holderRevenueShareBps_, 7_000, "holder share mismatch");
        assertEq(residualRevenueRecipient_, RESIDUAL_RECIPIENT, "residual recipient mismatch");
        assertEq(policyUri_, "ipfs://steam/policy-v2.json", "policy uri mismatch");
        assertEq(referenceOracle_, REFERENCE_ORACLE, "reference oracle mismatch");

        (
            bool paused_,
            uint256 distributionCount_,
            uint256 snapshotCount_,
            uint256 minimumBuybackNoticePeriod_
        ) = analytics.operationalState();

        assertTrue(paused_, "paused flag mismatch");
        assertEq(distributionCount_, 1, "distribution count mismatch");
        assertEq(snapshotCount_, 1, "snapshot count mismatch");
        assertEq(minimumBuybackNoticePeriod_, 3 days, "minimum notice period mismatch");
    }
}
