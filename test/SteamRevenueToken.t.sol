// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MockStablecoin} from "../contracts/mocks/MockStablecoin.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";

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
    address internal constant RECOVERY_RECIPIENT = address(0xD00D);

    string internal constant ASSET_REFERENCE = "Steam Network Revenue Pool - Park A";
    string internal constant CONTRACT_URI = "ipfs://steam/contract.json";
    string internal constant ASSET_DOCUMENT_URI = "ipfs://steam/asset.json";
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
            address(this), TREASURY, address(stable), INITIAL_SUPPLY, ASSET_REFERENCE, CONTRACT_URI, ASSET_DOCUMENT_URI
        );
        pool = new PrimaryIssuancePool(address(this), address(token), address(stable), address(this), TOKEN_PRICE);

        VM.prank(TREASURY);
        assertTrue(token.transfer(address(pool), SALE_INVENTORY), "sale inventory transfer failed");

        stable.mint(INVESTOR, 200_000 * 1e6);
        auxiliaryToken.mint(address(token), 1_000 * 1e18);
        auxiliaryToken.mint(address(pool), 1_000 * 1e18);
    }

    function testMetadataAndRevenueLifecycle() public {
        assertEq(token.maxSupply(), INITIAL_SUPPLY, "max supply mismatch");
        assertEq(address(token.payoutToken()), address(stable), "payout token mismatch");
        assertEq(token.contractURI(), CONTRACT_URI, "contract uri mismatch");
        assertEq(token.assetDocumentURI(), ASSET_DOCUMENT_URI, "asset document uri mismatch");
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
