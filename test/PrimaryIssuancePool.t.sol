// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract PrimaryIssuancePoolTest is SystemTestBase {
    function testQuotesAndPurchaseRoutePrimarySaleCorrectly() public {
        assertEq(pool.quoteTokens(100_000 * 1e6), 100_000 * 1e18, "quoteTokens mismatch");
        assertEq(pool.quotePayment(100 * 1e18), 100 * 1e6, "quotePayment mismatch");

        uint256 purchasedAmount = _purchase(INVESTOR, 100_000 * 1e6);

        assertEq(purchasedAmount, 100_000 * 1e18, "purchase return mismatch");
        assertEq(token.balanceOf(INVESTOR), 100_000 * 1e18, "investor token balance mismatch");
        assertEq(pool.totalPaymentsCollected(), 100_000 * 1e6, "payments collected mismatch");
        assertEq(pool.totalTokensSold(), 100_000 * 1e18, "tokens sold mismatch");
        assertEq(pool.remainingInventory(), 300_000 * 1e18, "remaining inventory mismatch");
    }

    function testPurchaseExactTokensUsesCeilingQuote() public {
        pool.setPricePerToken(2_500_000);

        uint256 paymentAmount = _purchaseExact(INVESTOR, 100 * 1e18);

        assertEq(paymentAmount, 250 * 1e6, "purchaseExact payment mismatch");
        assertEq(token.balanceOf(INVESTOR), 100 * 1e18, "purchaseExact token balance mismatch");
    }

    function testSaleAdminCanUpdatePriceAndEmergencyGuardianCanCloseSale() public {
        pool.setSaleAdmin(SALE_ADMIN);
        pool.setEmergencyGuardian(SALE_GUARDIAN);

        VM.prank(SALE_ADMIN);
        pool.setPricePerToken(2_500_000);
        assertEq(pool.pricePerToken(), 2_500_000, "sale admin price update failed");

        VM.prank(SALE_GUARDIAN);
        pool.setSaleClosed(true);
        assertTrue(pool.saleClosed(), "guardian should close sale");

        VM.prank(SALE_GUARDIAN);
        (bool reopenSuccess,) = address(pool).call(abi.encodeWithSelector(pool.setSaleClosed.selector, false));
        assertTrue(!reopenSuccess, "guardian should not reopen sale");
    }

    function testSaleCloseBlocksPurchases() public {
        pool.setSaleClosed(true);

        VM.startPrank(INVESTOR);
        stable.approve(address(pool), 1_000 * 1e6);
        (bool success,) = address(pool).call(abi.encodeWithSelector(pool.purchase.selector, 1_000 * 1e6, INVESTOR));
        VM.stopPrank();

        assertTrue(!success, "purchase should fail when sale is closed");
    }

    function testUnsoldInventoryCanBeWithdrawnByOwner() public {
        pool.withdrawUnsoldInventory(TREASURY, 50_000 * 1e18);

        assertEq(token.balanceOf(TREASURY), (INITIAL_SUPPLY - SALE_INVENTORY) + 50_000 * 1e18, "treasury inventory mismatch");
        assertEq(pool.remainingInventory(), SALE_INVENTORY - 50_000 * 1e18, "pool inventory mismatch");
    }

    function testPoolRecoveryIsTimelockedAndProtectsCoreAssets() public {
        (bool saleTokenRecoverySucceeded,) = address(pool).call(
            abi.encodeWithSelector(pool.queueUnsupportedTokenRecovery.selector, address(token), RECOVERY_RECIPIENT, 1)
        );
        assertTrue(!saleTokenRecoverySucceeded, "sale token recovery should fail");

        (bool paymentTokenRecoverySucceeded,) = address(pool).call(
            abi.encodeWithSelector(pool.queueUnsupportedTokenRecovery.selector, address(stable), RECOVERY_RECIPIENT, 1)
        );
        assertTrue(!paymentTokenRecoverySucceeded, "payment token recovery should fail");

        pool.queueUnsupportedTokenRecovery(address(auxiliaryToken), RECOVERY_RECIPIENT, 75 * 1e18);

        (bool earlyExecuteSucceeded,) =
            address(pool).call(abi.encodeWithSelector(pool.executeUnsupportedTokenRecovery.selector));
        assertTrue(!earlyExecuteSucceeded, "pool recovery should be timelocked");

        VM.warp(block.timestamp + pool.recoveryDelay());
        pool.executeUnsupportedTokenRecovery();

        assertEq(auxiliaryToken.balanceOf(RECOVERY_RECIPIENT), 75 * 1e18, "auxiliary recovery mismatch");
    }
}
