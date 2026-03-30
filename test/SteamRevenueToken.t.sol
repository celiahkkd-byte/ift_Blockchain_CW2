// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MockStablecoin} from "../contracts/mocks/MockStablecoin.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";

interface Vm {
    function prank(address newSender) external;
    function startPrank(address newSender) external;
    function stopPrank() external;
    function warp(uint256 newTimestamp) external;
}

contract TestBase {
    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function assertEq(uint256 left, uint256 right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(address left, address right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(bytes32 left, bytes32 right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(string memory left, string memory right, string memory err) internal pure {
        require(keccak256(bytes(left)) == keccak256(bytes(right)), err);
    }

    function assertTrue(bool condition, string memory err) internal pure {
        require(condition, err);
    }

    function assertApproxEq(uint256 left, uint256 right, uint256 tolerance, string memory err) internal pure {
        if (left > right) {
            require(left - right <= tolerance, err);
            return;
        }

        require(right - left <= tolerance, err);
    }
}

contract SteamRevenueTokenTest is TestBase {
    uint256 internal constant INITIAL_SUPPLY = 1_000_000 * 1e18;
    uint256 internal constant SALE_INVENTORY = 400_000 * 1e18;
    uint256 internal constant STABLE_INITIAL_SUPPLY = 2_000_000 * 1e6;
    uint256 internal constant TOKEN_PRICE = 1_000_000;

    address internal constant TREASURY = address(0xCAFE);
    address internal constant INVESTOR = address(0xBEEF);
    address internal constant NEXT_OWNER = address(0xABCD);
    address internal constant NEW_TREASURY = address(0xFADE);
    address internal constant RECOVERY_RECIPIENT = address(0xD00D);
    address internal constant RESIDUAL_RECIPIENT = address(0xFEE1);
    address internal constant REFERENCE_ORACLE = address(0x0A11CE);

    string internal constant ASSET_REFERENCE = "Steam Network Revenue Pool - Park A";
    string internal constant CONTRACT_URI = "ipfs://steam/contract.json";
    string internal constant ASSET_DOCUMENT_URI = "ipfs://steam/asset.json";
    string internal constant POLICY_URI = "ipfs://steam/policy.json";
    string internal constant REPORT_URI = "ipfs://steam/reports/2026-04.json";

    bytes32 internal constant REPORT_HASH = keccak256("2026-04-report");

    MockStablecoin internal stable;
    MockStablecoin internal auxiliaryToken;
    SteamRevenueToken internal token;
    PrimaryIssuancePool internal pool;

    function setUp() public {
        stable = new MockStablecoin("Mock USD", "mUSD", 6, address(this), STABLE_INITIAL_SUPPLY);
        auxiliaryToken = new MockStablecoin("Mock Reward", "mRWD", 18, address(this), 10_000 * 1e18);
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

        VM.prank(TREASURY);
        assertTrue(token.transfer(address(pool), SALE_INVENTORY), "sale inventory transfer failed");

        stable.mint(INVESTOR, 200_000 * 1e6);
        auxiliaryToken.mint(address(token), 1_000 * 1e18);
        auxiliaryToken.mint(address(pool), 1_000 * 1e18);
    }

    function _simulateUnexpectedPayoutOutflow(uint256 amount) internal {
        VM.prank(address(token));
        assertTrue(stable.transfer(RECOVERY_RECIPIENT, amount), "simulated payout drain failed");
    }

    function testMetadataAndRevenueLifecycle() public {
        assertEq(token.maxSupply(), INITIAL_SUPPLY, "max supply mismatch");
        assertEq(address(token.payoutToken()), address(stable), "payout token mismatch");
        assertEq(token.treasury(), TREASURY, "treasury mismatch");
        assertEq(token.contractURI(), CONTRACT_URI, "contract uri mismatch");
        assertEq(token.assetDocumentURI(), ASSET_DOCUMENT_URI, "asset document uri mismatch");
        assertEq(token.policyURI(), POLICY_URI, "policy uri mismatch");
        assertEq(token.holderRevenueShareBps(), 10_000, "default holder share mismatch");
        assertEq(token.residualRevenueRecipient(), TREASURY, "default residual recipient mismatch");
        assertEq(token.buybackPricePerToken(), 0, "default buyback price mismatch");
        assertTrue(!token.buybackActive(), "buyback should be inactive by default");
        assertEq(token.buybackWindowStart(), 0, "buyback window start mismatch");
        assertEq(token.buybackWindowEnd(), 0, "buyback window end mismatch");
        assertEq(
            token.minimumBuybackNoticePeriod(),
            7 days,
            "default minimum notice period mismatch"
        );
        assertEq(token.referenceOracle(), address(0), "default oracle mismatch");
        assertTrue(token.isBuybackWindowOpen(), "default buyback window should be open");
        assertTrue(!token.isDistributionPeriodProcessed("2026-04"), "period should be unused initially");
        assertEq(token.snapshotCount(), 0, "snapshot count should start at zero");
        assertEq(pool.quoteTokens(100_000 * 1e6), 100_000 * 1e18, "quote mismatch");
        assertEq(address(pool.saleToken()), address(token), "sale token mismatch");
        assertEq(address(pool.paymentToken()), address(stable), "payment token mismatch");
        assertEq(pool.saleTokenUnit(), 1e18, "sale token unit mismatch");

        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 100_000 * 1e6);
        uint256 purchasedAmount = pool.purchase(100_000 * 1e6, INVESTOR);
        VM.stopPrank();

        assertEq(purchasedAmount, 100_000 * 1e18, "purchase return mismatch");
        assertEq(token.balanceOf(INVESTOR), 100_000 * 1e18, "investor token balance mismatch");

        stable.approve(address(token), 1_000 * 1e6);
        token.depositRevenue(1_000 * 1e6, "2026-04", "April net cash flow", REPORT_URI, REPORT_HASH);

        assertApproxEq(token.withdrawableRevenueOf(INVESTOR), 100 * 1e6, 1, "claimable revenue mismatch");

        (
            uint256 amount,
            uint256 timestamp,
            string memory periodLabel,
            string memory distributionMemo,
            string memory reportURI,
            bytes32 reportHash
        ) = token.distributionAt(0);

        assertEq(amount, 1_000 * 1e6, "distribution amount mismatch");
        assertTrue(timestamp > 0, "timestamp missing");
        assertEq(periodLabel, "2026-04", "period mismatch");
        assertEq(distributionMemo, "April net cash flow", "memo mismatch");
        assertEq(reportURI, REPORT_URI, "report uri mismatch");
        assertEq(reportHash, REPORT_HASH, "report hash mismatch");
        assertTrue(token.isDistributionPeriodProcessed("2026-04"), "period should be marked as processed");
        assertEq(token.snapshotCount(), 1, "snapshot count mismatch");

        (
            uint256 distributionIndex,
            uint256 totalSupplyAtSnapshot,
            uint256 treasuryBalanceAtSnapshot,
            uint256 holderShareAtSnapshot,
            uint256 buybackPriceAtSnapshot,
            uint256 snapshotTimestamp,
            string memory snapshotPeriodLabel
        ) = token.snapshotAt(0);

        assertEq(distributionIndex, 0, "snapshot distribution index mismatch");
        assertEq(totalSupplyAtSnapshot, INITIAL_SUPPLY, "snapshot supply mismatch");
        assertEq(treasuryBalanceAtSnapshot, INITIAL_SUPPLY - SALE_INVENTORY, "snapshot treasury balance mismatch");
        assertEq(holderShareAtSnapshot, 10_000, "snapshot holder share mismatch");
        assertEq(buybackPriceAtSnapshot, 0, "snapshot buyback price mismatch");
        assertTrue(snapshotTimestamp > 0, "snapshot timestamp missing");
        assertEq(snapshotPeriodLabel, "2026-04", "snapshot period mismatch");

        uint256 stableBefore = stable.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        token.claimRevenue();
        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertApproxEq(stableAfter - stableBefore, 100 * 1e6, 1, "claimed amount mismatch");
        assertApproxEq(token.totalRevenueClaimed(), 100 * 1e6, 1, "claimed tracker mismatch");
    }

    function testDisclosureURIsCanBeUpdated() public {
        token.setContractURI("ipfs://steam/contract-v2.json");
        token.setAssetDocumentURI("ipfs://steam/asset-v2.json");

        assertEq(token.contractURI(), "ipfs://steam/contract-v2.json", "contract uri update failed");
        assertEq(token.assetDocumentURI(), "ipfs://steam/asset-v2.json", "asset uri update failed");
    }

    function testPolicyURICanBeUpdated() public {
        token.setPolicyURI("ipfs://steam/policy-v2.json");

        assertEq(token.policyURI(), "ipfs://steam/policy-v2.json", "policy uri update failed");
    }

    function testTreasuryUpdateRequiresInventoryMigration() public {
        (bool success,) = address(token).call(abi.encodeWithSelector(token.setTreasury.selector, NEW_TREASURY));
        assertTrue(!success, "treasury update should require prior inventory migration");
        assertEq(token.treasury(), TREASURY, "treasury should remain unchanged");
        assertEq(token.residualRevenueRecipient(), TREASURY, "residual recipient should remain unchanged");
    }

    function testTreasuryCanBeUpdatedAfterInventoryMigrationAndStillReleaseInventory() public {
        uint256 poolInventoryBefore = token.balanceOf(address(pool));
        uint256 treasuryInventory = token.balanceOf(TREASURY);

        VM.prank(TREASURY);
        assertTrue(token.transfer(NEW_TREASURY, treasuryInventory), "treasury migration transfer failed");

        token.setTreasury(NEW_TREASURY);

        assertEq(token.treasury(), NEW_TREASURY, "treasury update failed");
        assertEq(token.balanceOf(TREASURY), 0, "previous treasury inventory should be cleared");
        assertEq(token.balanceOf(NEW_TREASURY), treasuryInventory, "new treasury inventory mismatch");
        assertEq(token.residualRevenueRecipient(), NEW_TREASURY, "default residual recipient should track treasury");

        VM.prank(NEW_TREASURY);
        bool released = token.releaseTreasuryInventory(address(pool), 10_000 * 1e18, "Treasury migration tranche");

        assertTrue(released, "new treasury should be able to release inventory");
        assertEq(token.balanceOf(address(pool)), poolInventoryBefore + 10_000 * 1e18, "pool inventory mismatch");
        assertEq(token.balanceOf(NEW_TREASURY), treasuryInventory - 10_000 * 1e18, "new treasury balance mismatch");
    }

    function testReferenceOracleCanBeUpdatedWithoutChangingDistributionLogic() public {
        token.setReferenceOracle(REFERENCE_ORACLE);
        assertEq(token.referenceOracle(), REFERENCE_ORACLE, "reference oracle update failed");

        stable.approve(address(token), 100 * 1e6);
        token.depositRevenue(100 * 1e6, "2026-09", "September net cash flow", REPORT_URI, keccak256("2026-09-report"));

        assertApproxEq(token.withdrawableRevenueOf(TREASURY), 60 * 1e6, 1, "oracle reference should not alter payout logic");
    }

    function testTreasuryInventoryCanBeReleasedInStagesWithoutMinting() public {
        uint256 poolInventoryBefore = token.balanceOf(address(pool));
        uint256 treasuryBalanceBefore = token.balanceOf(TREASURY);
        uint256 totalSupplyBefore = token.totalSupply();

        VM.prank(TREASURY);
        bool released = token.releaseTreasuryInventory(address(pool), 10_000 * 1e18, "Series A top-up");

        assertTrue(released, "treasury inventory release should succeed");
        assertEq(token.balanceOf(address(pool)), poolInventoryBefore + 10_000 * 1e18, "pool inventory mismatch");
        assertEq(token.balanceOf(TREASURY), treasuryBalanceBefore - 10_000 * 1e18, "treasury balance mismatch");
        assertEq(token.totalSupply(), totalSupplyBefore, "treasury release should not change total supply");
    }

    function testPurchaseExactTokensUsesQuotedPayment() public {
        pool.setPricePerToken(2_500_000);

        uint256 expectedPayment = pool.quotePayment(100 * 1e18);
        assertEq(expectedPayment, 250 * 1e6, "payment quote mismatch");

        VM.startPrank(INVESTOR);
        stable.approve(address(pool), expectedPayment);
        uint256 paymentAmount = pool.purchaseExactTokens(100 * 1e18, INVESTOR);
        VM.stopPrank();

        assertEq(paymentAmount, expectedPayment, "purchaseExactTokens return mismatch");
        assertEq(token.balanceOf(INVESTOR), 100 * 1e18, "exact token purchase mismatch");
    }

    function testTransferApproveAndTransferFromFollowERC20Rules() public {
        VM.prank(TREASURY);
        assertTrue(token.transfer(INVESTOR, 100 * 1e18), "initial transfer failed");

        assertEq(token.balanceOf(INVESTOR), 100 * 1e18, "initial transfer mismatch");

        VM.startPrank(INVESTOR);
        token.approve(address(this), 40 * 1e18);
        VM.stopPrank();

        assertTrue(token.transferFrom(INVESTOR, NEXT_OWNER, 25 * 1e18), "transferFrom failed");

        assertEq(token.balanceOf(NEXT_OWNER), 25 * 1e18, "transferFrom recipient mismatch");
        assertEq(token.balanceOf(INVESTOR), 75 * 1e18, "transferFrom sender balance mismatch");
        assertEq(token.allowance(INVESTOR, address(this)), 15 * 1e18, "allowance reduction mismatch");
    }

    function testDepositRevenueRequiresReportProof() public {
        (bool success,) = address(token)
            .call(
                abi.encodeWithSelector(
                    token.depositRevenue.selector, 1_000 * 1e6, "2026-05", "May net cash flow", "", bytes32(0)
                )
            );

        assertTrue(!success, "deposit should require report proof");
    }

    function testHashOnlyRevenueProofIsAccepted() public {
        bytes32 hashOnlyProof = keccak256("2026-06-report");

        stable.approve(address(token), 250 * 1e6);
        token.depositRevenue(250 * 1e6, "2026-06", "June net cash flow", "", hashOnlyProof);

        (
            uint256 amount,
            uint256 timestamp,
            string memory periodLabel,
            string memory distributionMemo,
            string memory reportURI,
            bytes32 reportHash
        ) = token.distributionAt(0);

        assertEq(amount, 250 * 1e6, "distribution amount mismatch");
        assertTrue(timestamp > 0, "timestamp missing");
        assertEq(periodLabel, "2026-06", "period mismatch");
        assertEq(distributionMemo, "June net cash flow", "memo mismatch");
        assertEq(reportURI, "", "report uri should be empty");
        assertEq(reportHash, hashOnlyProof, "hash-only proof mismatch");
    }

    function testDuplicateDistributionPeriodIsRejected() public {
        stable.approve(address(token), 250 * 1e6);
        token.depositRevenue(250 * 1e6, "2026-06", "June net cash flow", REPORT_URI, keccak256("period-one"));

        stable.approve(address(token), 250 * 1e6);
        (bool success,) = address(token).call(
            abi.encodeWithSelector(
                token.depositRevenue.selector, 250 * 1e6, "2026-06", "Duplicate June cash flow", REPORT_URI, keccak256("period-two")
            )
        );

        assertTrue(!success, "duplicate distribution period should fail");
    }

    function testGrossRevenueCanBeSplitBetweenHoldersAndResidualRecipient() public {
        token.setHolderRevenueShareBps(7_000);
        token.setResidualRevenueRecipient(RESIDUAL_RECIPIENT);

        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 100_000 * 1e6);
        pool.purchase(100_000 * 1e6, INVESTOR);
        VM.stopPrank();

        uint256 residualRecipientBefore = stable.balanceOf(RESIDUAL_RECIPIENT);
        stable.approve(address(token), 1_000 * 1e6);
        (uint256 holderAmount, uint256 residualAmount) = token.depositGrossRevenue(
            1_000 * 1e6,
            "2026-07",
            "July gross cash flow",
            "ipfs://steam/reports/2026-07.json",
            keccak256("2026-07-report")
        );

        assertEq(holderAmount, 700 * 1e6, "holder amount mismatch");
        assertEq(residualAmount, 300 * 1e6, "residual amount mismatch");
        assertEq(token.totalGrossRevenueReported(), 1_000 * 1e6, "gross tracker mismatch");
        assertEq(token.totalRevenueDeposited(), 700 * 1e6, "deposited tracker mismatch");
        assertEq(token.totalResidualRevenueAllocated(), 300 * 1e6, "residual tracker mismatch");
        assertEq(
            stable.balanceOf(RESIDUAL_RECIPIENT) - residualRecipientBefore,
            300 * 1e6,
            "residual recipient transfer mismatch"
        );
        assertApproxEq(token.withdrawableRevenueOf(INVESTOR), 70 * 1e6, 1, "holder split claim mismatch");

        (
            uint256 grossAmount,
            uint256 recordedHolderAmount,
            uint256 recordedResidualAmount,
            uint256 timestamp,
            string memory periodLabel,
            string memory distributionMemo,
            string memory reportURI,
            bytes32 reportHash
        ) = token.distributionBreakdownAt(0);

        assertEq(grossAmount, 1_000 * 1e6, "gross amount record mismatch");
        assertEq(recordedHolderAmount, 700 * 1e6, "holder amount record mismatch");
        assertEq(recordedResidualAmount, 300 * 1e6, "residual amount record mismatch");
        assertTrue(timestamp > 0, "timestamp missing");
        assertEq(periodLabel, "2026-07", "period mismatch");
        assertEq(distributionMemo, "July gross cash flow", "memo mismatch");
        assertEq(reportURI, "ipfs://steam/reports/2026-07.json", "report uri mismatch");
        assertEq(reportHash, keccak256("2026-07-report"), "report hash mismatch");
    }

    function testBuybackReserveCanFundHolderRedemptionWithoutTouchingRevenuePool() public {
        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 100_000 * 1e6);
        pool.purchase(100_000 * 1e6, INVESTOR);
        VM.stopPrank();

        stable.approve(address(token), 1_000 * 1e6);
        token.depositRevenue(1_000 * 1e6, "2026-08", "August net cash flow", REPORT_URI, keccak256("2026-08-report"));

        token.setBuybackPricePerToken(2_000_000);
        token.setBuybackActive(true);

        stable.approve(address(token), 500 * 1e6);
        token.fundBuybackReserve(500 * 1e6);

        assertEq(token.buybackReserveBalance(), 500 * 1e6, "buyback reserve mismatch");
        assertEq(token.payoutTokenAvailableForClaims(), 1_000 * 1e6, "claims liquidity mismatch");
        assertApproxEq(token.withdrawableRevenueOf(INVESTOR), 100 * 1e6, 1, "claimable revenue mismatch");

        uint256 stableBefore = stable.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        uint256 payoutAmount = token.redeemToBuyback(50 * 1e18);
        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertEq(payoutAmount, 100 * 1e6, "buyback payout mismatch");
        assertEq(stableAfter - stableBefore, 100 * 1e6, "buyback transfer mismatch");
        assertEq(token.buybackReserveBalance(), 400 * 1e6, "buyback reserve after redemption mismatch");
        assertEq(token.payoutTokenAvailableForClaims(), 1_000 * 1e6, "revenue pool should remain untouched");
        assertEq(token.totalSupply(), INITIAL_SUPPLY - 50 * 1e18, "supply should reduce after redemption");
    }

    function testClaimRevenueCannotConsumeBuybackReserveLiquidity() public {
        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 100_000 * 1e6);
        pool.purchase(100_000 * 1e6, INVESTOR);
        VM.stopPrank();

        stable.approve(address(token), 1_000 * 1e6);
        token.depositRevenue(1_000 * 1e6, "2026-08B", "August reserve protection test", REPORT_URI, keccak256("2026-08B-report"));

        token.setBuybackPricePerToken(2_000_000);
        token.setBuybackActive(true);

        stable.approve(address(token), 200 * 1e6);
        token.fundBuybackReserve(200 * 1e6);

        _simulateUnexpectedPayoutOutflow(950 * 1e6);

        assertEq(token.buybackReserveBalance(), 200 * 1e6, "buyback reserve should remain booked");
        assertEq(token.payoutTokenAvailableForClaims(), 50 * 1e6, "claims should only see unreserved liquidity");

        VM.prank(INVESTOR);
        (bool claimSuccess,) = address(token).call(abi.encodeWithSelector(token.claimRevenue.selector));
        assertTrue(!claimSuccess, "claim should fail once only buyback reserve liquidity remains");

        uint256 stableBefore = stable.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        uint256 payoutAmount = token.redeemToBuyback(50 * 1e18);
        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertEq(payoutAmount, 100 * 1e6, "buyback payout mismatch after blocked claim");
        assertEq(stableAfter - stableBefore, 100 * 1e6, "buyback transfer mismatch after blocked claim");
        assertEq(token.buybackReserveBalance(), 100 * 1e6, "buyback reserve should fund redemption");
    }

    function testClaimRevenueCanSucceedWithoutReducingBuybackReserve() public {
        stable.mint(INVESTOR, 200_000 * 1e6);

        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 400_000 * 1e6);
        pool.purchase(400_000 * 1e6, INVESTOR);
        VM.stopPrank();

        VM.prank(TREASURY);
        assertTrue(token.transfer(INVESTOR, INITIAL_SUPPLY - SALE_INVENTORY), "treasury transfer failed");

        stable.approve(address(token), 100 * 1e6);
        token.depositRevenue(100 * 1e6, "2026-08C", "August successful claim isolation test", REPORT_URI, keccak256("2026-08C-report"));

        token.setBuybackPricePerToken(2_000_000);
        token.setBuybackActive(true);

        stable.approve(address(token), 200 * 1e6);
        token.fundBuybackReserve(200 * 1e6);
        assertTrue(stable.transfer(address(token), 50 * 1e6), "surplus transfer failed");

        uint256 claimableAmount = token.withdrawableRevenueOf(INVESTOR);
        assertApproxEq(claimableAmount, 100 * 1e6, 1, "claimable revenue mismatch");
        assertEq(token.payoutTokenAvailableForClaims(), 150 * 1e6, "claims liquidity mismatch");

        uint256 buybackReserveBefore = token.buybackReserveBalance();
        uint256 stableBefore = stable.balanceOf(INVESTOR);

        VM.prank(INVESTOR);
        token.claimRevenue();

        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertEq(stableAfter - stableBefore, claimableAmount, "claim transfer mismatch");
        assertEq(token.buybackReserveBalance(), buybackReserveBefore, "claim should not reduce buyback reserve");
        assertEq(
            token.payoutTokenAvailableForClaims(),
            (150 * 1e6) - claimableAmount,
            "unreserved claims liquidity should decrease only by the claim amount"
        );
    }

    function testClaimRevenueCanSucceedWithoutReducingBuybackReserveUnderPartialOwnership() public {
        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 100_000 * 1e6);
        pool.purchase(100_000 * 1e6, INVESTOR);
        VM.stopPrank();

        stable.approve(address(token), 1_000 * 1e6);
        token.depositRevenue(
            1_000 * 1e6,
            "2026-08D",
            "August partial ownership reserve isolation test",
            REPORT_URI,
            keccak256("2026-08D-report")
        );

        token.setBuybackPricePerToken(2_000_000);
        token.setBuybackActive(true);

        stable.approve(address(token), 200 * 1e6);
        token.fundBuybackReserve(200 * 1e6);

        uint256 claimableAmount = token.withdrawableRevenueOf(INVESTOR);
        uint256 claimsLiquidityBefore = token.payoutTokenAvailableForClaims();
        uint256 buybackReserveBefore = token.buybackReserveBalance();
        uint256 stableBefore = stable.balanceOf(INVESTOR);

        assertApproxEq(claimableAmount, 100 * 1e6, 1, "partial holder claimable revenue mismatch");
        assertEq(claimsLiquidityBefore, 1_000 * 1e6, "claims liquidity mismatch before partial-holder claim");

        VM.prank(INVESTOR);
        token.claimRevenue();

        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertEq(stableAfter - stableBefore, claimableAmount, "partial-holder claim transfer mismatch");
        assertEq(token.buybackReserveBalance(), buybackReserveBefore, "partial-holder claim should not reduce buyback reserve");
        assertEq(
            token.payoutTokenAvailableForClaims(),
            claimsLiquidityBefore - claimableAmount,
            "partial-holder claim should only reduce unreserved claims liquidity"
        );
    }

    function testBuybackMustBeActiveBeforeRedemption() public {
        VM.prank(TREASURY);
        assertTrue(token.transfer(INVESTOR, 10 * 1e18), "treasury transfer failed");

        token.setBuybackPricePerToken(1_000_000);
        stable.approve(address(token), 100 * 1e6);
        token.fundBuybackReserve(100 * 1e6);

        VM.prank(INVESTOR);
        (bool success,) = address(token).call(abi.encodeWithSelector(token.redeemToBuyback.selector, 1 * 1e18));
        assertTrue(!success, "buyback should require activation");
    }

    function testBuybackWindowRestrictsRedemption() public {
        VM.prank(TREASURY);
        assertTrue(token.transfer(INVESTOR, 10 * 1e18), "treasury transfer failed");

        token.setBuybackPricePerToken(1_000_000);
        token.setBuybackActive(true);
        token.setBuybackWindow(block.timestamp + 8 days, block.timestamp + 9 days);

        stable.approve(address(token), 100 * 1e6);
        token.fundBuybackReserve(100 * 1e6);

        VM.prank(INVESTOR);
        (bool earlySuccess,) = address(token).call(abi.encodeWithSelector(token.redeemToBuyback.selector, 1 * 1e18));
        assertTrue(!earlySuccess, "redemption should fail before the buyback window opens");

        VM.warp(block.timestamp + 8 days + 1);

        uint256 stableBefore = stable.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        uint256 payoutAmount = token.redeemToBuyback(1 * 1e18);
        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertEq(payoutAmount, 1 * 1e6, "window redemption payout mismatch");
        assertEq(stableAfter - stableBefore, 1 * 1e6, "window redemption transfer mismatch");
    }

    function testBuybackWindowMustRespectMinimumNoticePeriod() public {
        token.setBuybackPricePerToken(1_000_000);

        (bool success,) =
            address(token).call(abi.encodeWithSelector(token.setBuybackWindow.selector, block.timestamp + 1 days, block.timestamp + 2 days));
        assertTrue(!success, "buyback window should respect the minimum notice period");

        token.setMinimumBuybackNoticePeriod(1 days);
        token.setBuybackWindow(block.timestamp + 1 days, block.timestamp + 2 days);

        assertEq(token.buybackWindowStart(), block.timestamp + 1 days, "buyback window start should update");
        assertEq(token.buybackWindowEnd(), block.timestamp + 2 days, "buyback window end should update");
        assertEq(token.minimumBuybackNoticePeriod(), 1 days, "minimum notice period should update");
    }

    function testClaimRevenueStillWorksWhilePaused() public {
        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 50_000 * 1e6);
        pool.purchase(50_000 * 1e6, INVESTOR);
        VM.stopPrank();

        stable.approve(address(token), 500 * 1e6);
        token.depositRevenue(
            500 * 1e6, "2026-05", "May net cash flow", "ipfs://steam/reports/2026-05.json", keccak256("2026-05-report")
        );

        token.pause();

        uint256 stableBefore = stable.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        token.claimRevenue();
        uint256 stableAfter = stable.balanceOf(INVESTOR);

        assertApproxEq(stableAfter - stableBefore, 25 * 1e6, 1, "paused claim mismatch");
    }

    function testBurnReducesSupply() public {
        uint256 burnAmount = 10_000 * 1e18;
        uint256 treasuryBalanceBefore = token.balanceOf(TREASURY);

        VM.prank(TREASURY);
        token.burn(burnAmount);

        assertEq(token.totalSupply(), INITIAL_SUPPLY - burnAmount, "total supply should reduce");
        assertEq(token.balanceOf(TREASURY), treasuryBalanceBefore - burnAmount, "treasury balance should reduce");
        assertEq(token.maxSupply(), INITIAL_SUPPLY, "max supply should remain the issuance cap");
    }

    function testTransfersAreBlockedWhilePaused() public {
        token.pause();

        VM.startPrank(TREASURY);
        (bool success,) = address(token).call(abi.encodeWithSelector(token.transfer.selector, INVESTOR, 1 * 1e18));
        VM.stopPrank();

        assertTrue(!success, "paused transfer should revert");
        assertEq(token.balanceOf(INVESTOR), 0, "investor balance should remain unchanged");
    }

    function testProtectedTokensCannotBeRecovered() public {
        (bool tokenPayoutRecoverySucceeded,) = address(token)
            .call(
                abi.encodeWithSelector(token.recoverUnsupportedToken.selector, address(stable), RECOVERY_RECIPIENT, 0)
            );
        assertTrue(!tokenPayoutRecoverySucceeded, "payout token recovery should fail");

        (bool tokenSelfRecoverySucceeded,) = address(token)
            .call(abi.encodeWithSelector(token.recoverUnsupportedToken.selector, address(token), RECOVERY_RECIPIENT, 0));
        assertTrue(!tokenSelfRecoverySucceeded, "self token recovery should fail");

        (bool poolSaleRecoverySucceeded,) = address(pool)
            .call(abi.encodeWithSelector(pool.recoverUnsupportedToken.selector, address(token), RECOVERY_RECIPIENT, 0));
        assertTrue(!poolSaleRecoverySucceeded, "sale token recovery should fail");

        (bool poolPaymentRecoverySucceeded,) = address(pool)
            .call(abi.encodeWithSelector(pool.recoverUnsupportedToken.selector, address(stable), RECOVERY_RECIPIENT, 0));
        assertTrue(!poolPaymentRecoverySucceeded, "payment token recovery should fail");

        token.recoverUnsupportedToken(address(auxiliaryToken), RECOVERY_RECIPIENT, 50 * 1e18);
        pool.recoverUnsupportedToken(address(auxiliaryToken), RECOVERY_RECIPIENT, 75 * 1e18);

        assertEq(auxiliaryToken.balanceOf(RECOVERY_RECIPIENT), 125 * 1e18, "auxiliary token recovery mismatch");
    }

    function testTwoStepOwnershipTransferCanBeCancelledAndAccepted() public {
        token.transferOwnership(NEXT_OWNER);
        assertEq(token.pendingOwner(), NEXT_OWNER, "pending owner mismatch");

        token.cancelOwnershipTransfer();
        assertEq(token.pendingOwner(), address(0), "pending owner should clear");

        token.transferOwnership(NEXT_OWNER);
        VM.prank(NEXT_OWNER);
        token.acceptOwnership();

        assertEq(token.owner(), NEXT_OWNER, "owner did not update");

        (bool oldOwnerCallSucceeded,) = address(token)
            .call(abi.encodeWithSelector(token.setContractURI.selector, "ipfs://steam/old-owner-should-fail.json"));
        assertTrue(!oldOwnerCallSucceeded, "old owner should lose admin rights");

        VM.prank(NEXT_OWNER);
        token.setContractURI("ipfs://steam/new-owner.json");
        assertEq(token.contractURI(), "ipfs://steam/new-owner.json", "new owner uri update failed");
    }
}
