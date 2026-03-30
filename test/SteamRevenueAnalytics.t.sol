// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SteamRevenueAnalytics} from "../contracts/analytics/SteamRevenueAnalytics.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract SteamRevenueAnalyticsTest is SystemTestBase {
    uint256 internal constant BPS_SCALE = 10_000;

    function deployAnalyticsHelper(
        address tokenAddress,
        address primarySalePoolAddress,
        address revenueDistributorAddress,
        address buybackVaultAddress
    ) external returns (address deployed) {
        deployed = address(
            new SteamRevenueAnalytics(tokenAddress, primarySalePoolAddress, revenueDistributorAddress, buybackVaultAddress)
        );
    }

    function testInventoryAndPoolStateReflectPrimarySaleLifecycle() public {
        (
            uint256 totalSupply_,
            uint256 maxSupply_,
            uint256 burnedSupply_,
            uint256 treasuryInventory_,
            uint256 salePoolInventory_,
            uint256 circulatingSupply_
        ) = analytics.inventoryState();

        assertEq(totalSupply_, INITIAL_SUPPLY, "initial total supply mismatch");
        assertEq(maxSupply_, INITIAL_SUPPLY, "initial max supply mismatch");
        assertEq(burnedSupply_, 0, "initial burned supply mismatch");
        assertEq(treasuryInventory_, INITIAL_SUPPLY - SALE_INVENTORY, "initial treasury inventory mismatch");
        assertEq(salePoolInventory_, SALE_INVENTORY, "initial sale pool inventory mismatch");
        assertEq(circulatingSupply_, 0, "initial circulating supply mismatch");

        _purchase(INVESTOR, 100_000 * 1e6);

        (
            totalSupply_,
            maxSupply_,
            burnedSupply_,
            treasuryInventory_,
            salePoolInventory_,
            circulatingSupply_
        ) = analytics.inventoryState();

        assertEq(totalSupply_, INITIAL_SUPPLY, "post-sale total supply mismatch");
        assertEq(maxSupply_, INITIAL_SUPPLY, "post-sale max supply mismatch");
        assertEq(burnedSupply_, 0, "post-sale burned supply mismatch");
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

    function testRevenueStateReflectsCoverageAndShortfall() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        _depositRevenueFromOwner(1_000 * 1e6, "2027-02", "February net cash flow", keccak256("2027-02-report"));

        (
            uint256 totalRevenueDeposited_,
            uint256 totalRevenueClaimed_,
            uint256 totalClaimableRevenue_,
            uint256 payoutTokenAvailableForClaims_,
            uint256 eligibleSupply_,
            uint256 excludedSecondaryMarketInventory_,
            uint256 claimLiquidityCoverageBps_,
            uint256 claimLiquidityShortfall_
        ) = analytics.revenueState();

        assertEq(totalRevenueDeposited_, 1_000 * 1e6, "revenue deposited mismatch");
        assertEq(totalRevenueClaimed_, 0, "revenue claimed mismatch");
        assertEq(totalClaimableRevenue_, 1_000 * 1e6, "claimable revenue mismatch");
        assertEq(payoutTokenAvailableForClaims_, 1_000 * 1e6, "claim liquidity mismatch");
        assertEq(eligibleSupply_, 100_000 * 1e18, "eligible supply mismatch");
        assertEq(excludedSecondaryMarketInventory_, 0, "excluded venue inventory mismatch");
        assertEq(claimLiquidityCoverageBps_, BPS_SCALE, "claim coverage mismatch");
        assertEq(claimLiquidityShortfall_, 0, "claim shortfall mismatch");

        _simulateDistributorOutflow(950 * 1e6);

        (
            totalRevenueDeposited_,
            totalRevenueClaimed_,
            totalClaimableRevenue_,
            payoutTokenAvailableForClaims_,
            eligibleSupply_,
            excludedSecondaryMarketInventory_,
            claimLiquidityCoverageBps_,
            claimLiquidityShortfall_
        ) = analytics.revenueState();

        assertEq(totalRevenueDeposited_, 1_000 * 1e6, "revenue deposited should remain unchanged");
        assertEq(totalRevenueClaimed_, 0, "revenue claimed should remain unchanged");
        assertEq(totalClaimableRevenue_, 1_000 * 1e6, "claimable revenue should remain unchanged");
        assertEq(payoutTokenAvailableForClaims_, 50 * 1e6, "claims liquidity should reflect shortfall");
        assertEq(eligibleSupply_, 100_000 * 1e18, "eligible supply should remain unchanged");
        assertEq(excludedSecondaryMarketInventory_, 0, "excluded venue inventory should remain unchanged");
        assertEq(claimLiquidityCoverageBps_, 500, "claim coverage ratio mismatch");
        assertEq(claimLiquidityShortfall_, 950 * 1e6, "claim shortfall mismatch");
    }

    function testBuybackStateReportsReserveShortfallSeparatelyFromDistributor() public {
        _queueAndExecuteBuybackPriceUpdate(2_000_000);
        vault.setBuybackActive(true);
        _fundBuybackReserve(200 * 1e6);
        _simulateVaultOutflow(50 * 1e6);

        (
            bool buybackActive_,
            bool buybackWindowOpen_,
            uint256 buybackPricePerToken_,
            uint256 buybackReserveBalance_,
            uint256 actualSettlementTokenBalance_,
            uint256 minimumBuybackNoticePeriod_,
            uint256 buybackLiquidityCoverageBps_,
            uint256 buybackReserveShortfall_
        ) = analytics.buybackState();

        assertTrue(buybackActive_, "buyback should be active");
        assertTrue(buybackWindowOpen_, "buyback window should read as open");
        assertEq(buybackPricePerToken_, 2_000_000, "buyback price mismatch");
        assertEq(buybackReserveBalance_, 200 * 1e6, "reserve balance mismatch");
        assertEq(actualSettlementTokenBalance_, 150 * 1e6, "actual settlement balance mismatch");
        assertEq(minimumBuybackNoticePeriod_, 7 days, "minimum notice mismatch");
        assertEq(buybackLiquidityCoverageBps_, 7_500, "buyback coverage mismatch");
        assertEq(buybackReserveShortfall_, 50 * 1e6, "buyback shortfall mismatch");
    }

    function testPolicyAndOperationalStateReflectCurrentConfiguration() public {
        token.setMetadataAdmin(METADATA_ADMIN);
        token.setTreasuryAdmin(TREASURY_ADMIN);
        token.setPauseGuardian(PAUSE_GUARDIAN);
        pool.setSaleAdmin(SALE_ADMIN);
        pool.setEmergencyGuardian(SALE_GUARDIAN);
        distributor.setDistributionAdmin(DISTRIBUTION_ADMIN);
        distributor.setEmergencyGuardian(DISTRIBUTOR_GUARDIAN);
        vault.setBuybackAdmin(BUYBACK_ADMIN);
        vault.setReserveManager(RESERVE_MANAGER);
        vault.setEmergencyGuardian(VAULT_GUARDIAN);
        _queueAndExecuteHolderRevenueShareUpdate(7_000);
        _queueAndExecuteResidualRevenueRecipientUpdate(RESIDUAL_RECIPIENT);
        distributor.setRevenueOperator(EXTERNAL_RECIPIENT);
        token.setPolicyURI("ipfs://steam/policy-v2.json");
        _queueAndExecuteMinimumBuybackNoticePeriodUpdate(3 days);
        _purchase(INVESTOR, 50_000 * 1e6);
        _depositRevenueFromOwner(500 * 1e6, "2027-03", "March net cash flow", keccak256("2027-03-report"));
        token.pause();
        distributor.pause();
        vault.pause();

        (
            string memory contractUri_,
            string memory assetDocumentUri_,
            string memory policyUri_,
            uint256 holderRevenueShareBps_,
            address residualRevenueRecipient_,
            address revenueOperator_
        ) = analytics.policyState();

        assertEq(contractUri_, CONTRACT_URI, "contract uri mismatch");
        assertEq(assetDocumentUri_, ASSET_DOCUMENT_URI, "asset document uri mismatch");
        assertEq(policyUri_, "ipfs://steam/policy-v2.json", "policy uri mismatch");
        assertEq(holderRevenueShareBps_, 7_000, "holder share mismatch");
        assertEq(residualRevenueRecipient_, RESIDUAL_RECIPIENT, "residual recipient mismatch");
        assertEq(revenueOperator_, EXTERNAL_RECIPIENT, "operator mismatch");

        (
            bool tokenPaused_,
            bool distributorPaused_,
            bool buybackPaused_,
            uint256 distributionCount_,
            uint256 snapshotCount_,
            address treasury_,
            address distributor_,
            address settlementTokenForClaims_,
            address settlementTokenForBuyback_
        ) = analytics.operationalState();

        assertTrue(tokenPaused_, "token paused flag mismatch");
        assertTrue(distributorPaused_, "distributor paused flag mismatch");
        assertTrue(buybackPaused_, "buyback paused flag mismatch");
        assertEq(distributionCount_, 1, "distribution count mismatch");
        assertEq(snapshotCount_, 1, "snapshot count mismatch");
        assertEq(treasury_, TREASURY, "treasury mismatch");
        assertEq(distributor_, address(distributor), "distributor mismatch");
        assertEq(settlementTokenForClaims_, address(stable), "claims settlement mismatch");
        assertEq(settlementTokenForBuyback_, address(stable), "buyback settlement mismatch");

        (
            address metadataAdmin_,
            address treasuryAdmin_,
            address tokenPauseGuardian_,
            address saleAdmin_,
            address saleGuardian_,
            address distributionAdmin_,
            address secondaryMarketAdmin_,
            address revenueOperatorState_,
            address distributorGuardian_,
            address buybackAdmin_,
            address reserveManager_,
            address buybackGuardian_
        ) = analytics.governanceState();

        assertEq(metadataAdmin_, METADATA_ADMIN, "metadata admin mismatch");
        assertEq(treasuryAdmin_, TREASURY_ADMIN, "treasury admin mismatch");
        assertEq(tokenPauseGuardian_, PAUSE_GUARDIAN, "token guardian mismatch");
        assertEq(saleAdmin_, SALE_ADMIN, "sale admin mismatch");
        assertEq(saleGuardian_, SALE_GUARDIAN, "sale guardian mismatch");
        assertEq(distributionAdmin_, DISTRIBUTION_ADMIN, "distribution admin mismatch");
        assertEq(secondaryMarketAdmin_, address(marketManager), "secondary market admin mismatch");
        assertEq(revenueOperatorState_, EXTERNAL_RECIPIENT, "governance revenue operator mismatch");
        assertEq(distributorGuardian_, DISTRIBUTOR_GUARDIAN, "distributor guardian mismatch");
        assertEq(buybackAdmin_, BUYBACK_ADMIN, "buyback admin mismatch");
        assertEq(reserveManager_, RESERVE_MANAGER, "reserve manager mismatch");
        assertEq(buybackGuardian_, VAULT_GUARDIAN, "buyback guardian mismatch");

        (
            uint256 tokenRecoveryDelay_,
            uint256 saleRecoveryDelay_,
            uint256 distributorRecoveryDelay_,
            uint256 buybackRecoveryDelay_
        ) = analytics.recoveryPolicyState();

        assertEq(tokenRecoveryDelay_, 1 days, "token recovery delay mismatch");
        assertEq(saleRecoveryDelay_, 1 days, "sale recovery delay mismatch");
        assertEq(distributorRecoveryDelay_, 1 days, "distributor recovery delay mismatch");
        assertEq(buybackRecoveryDelay_, 1 days, "buyback recovery delay mismatch");

        (uint256 tokenGovernanceDelay_, uint256 distributorGovernanceDelay_, uint256 buybackGovernanceDelay_) =
            analytics.governanceDelayState();
        assertEq(tokenGovernanceDelay_, MIN_TEST_GOVERNANCE_DELAY, "token governance delay mismatch");
        assertEq(distributorGovernanceDelay_, MIN_TEST_GOVERNANCE_DELAY, "distributor governance delay mismatch");
        assertEq(buybackGovernanceDelay_, MIN_TEST_GOVERNANCE_DELAY, "buyback governance delay mismatch");
    }

    function testAnalyticsConstructorRejectsMismatchedTokenAddresses() public {
        SteamRevenueToken otherToken = new SteamRevenueToken(
            address(this),
            TREASURY,
            INITIAL_SUPPLY,
            "Alternative Revenue Pool",
            CONTRACT_URI,
            ASSET_DOCUMENT_URI,
            POLICY_URI
        );

        (bool success,) = address(this).call(
            abi.encodeWithSelector(
                this.deployAnalyticsHelper.selector,
                address(otherToken),
                address(pool),
                address(distributor),
                address(vault)
            )
        );

        assertTrue(!success, "analytics constructor should reject mismatched token wiring");
    }
}
