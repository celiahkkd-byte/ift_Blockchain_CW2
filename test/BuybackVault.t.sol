// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract BuybackVaultTest is SystemTestBase {
    function testFundedReserveCanRedeemApprovedTokens() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        _queueAndExecuteBuybackPriceUpdate(2_000_000);
        vault.setBuybackActive(true);
        _fundBuybackReserve(500 * 1e6);

        VM.startPrank(INVESTOR);
        token.approve(address(vault), 50 * 1e18);
        uint256 stableBefore = stable.balanceOf(INVESTOR);
        uint256 payoutAmount = vault.redeemToBuyback(50 * 1e18);
        uint256 stableAfter = stable.balanceOf(INVESTOR);
        VM.stopPrank();

        assertEq(payoutAmount, 100 * 1e6, "buyback payout mismatch");
        assertEq(stableAfter - stableBefore, 100 * 1e6, "buyback transfer mismatch");
        assertEq(vault.buybackReserveBalance(), 400 * 1e6, "reserve mismatch");
        assertEq(token.totalSupply(), INITIAL_SUPPLY - 50 * 1e18, "supply should reduce after redemption");
    }

    function testBuybackAdminsAndReserveManagersCanOperateModule() public {
        vault.setBuybackAdmin(BUYBACK_ADMIN);
        vault.setReserveManager(RESERVE_MANAGER);

        VM.prank(BUYBACK_ADMIN);
        vault.setBuybackPricePerToken(2_000_000);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackPricePerTokenUpdate();
        VM.prank(BUYBACK_ADMIN);
        vault.setBuybackActive(true);

        stable.mint(RESERVE_MANAGER, 200 * 1e6);
        VM.startPrank(RESERVE_MANAGER);
        stable.approve(address(vault), 200 * 1e6);
        vault.fundBuybackReserve(200 * 1e6);
        vault.withdrawBuybackReserve(RESERVE_MANAGER, 50 * 1e6);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackReserveWithdrawal();
        VM.stopPrank();

        assertEq(vault.buybackPricePerToken(), 2_000_000, "buyback admin price mismatch");
        assertTrue(vault.buybackActive(), "buyback admin activation mismatch");
        assertEq(vault.buybackReserveBalance(), 150 * 1e6, "reserve manager balance mismatch");
    }

    function testWindowAndNoticeRestrictionsAreEnforced() public {
        _queueAndExecuteBuybackPriceUpdate(1_000_000);

        (bool earlyWindowSuccess,) = address(vault)
            .call(abi.encodeWithSelector(vault.setBuybackWindow.selector, block.timestamp + 1 days, block.timestamp + 2 days));
        assertTrue(!earlyWindowSuccess, "window should respect minimum notice period");

        _queueAndExecuteMinimumBuybackNoticePeriodUpdate(1 days);
        _queueAndExecuteBuybackWindowUpdate(block.timestamp + 1 days, block.timestamp + 2 days);
        vault.setBuybackActive(true);
        _fundBuybackReserve(100 * 1e6);
        _purchase(INVESTOR, 10_000 * 1e6);

        VM.startPrank(INVESTOR);
        token.approve(address(vault), 1 * 1e18);
        (bool earlyRedeemSuccess,) = address(vault).call(abi.encodeWithSelector(vault.redeemToBuyback.selector, 1 * 1e18));
        VM.stopPrank();
        assertTrue(!earlyRedeemSuccess, "redemption should fail before the window opens");

        VM.warp(block.timestamp + 1 days + 1);

        VM.startPrank(INVESTOR);
        uint256 payoutAmount = vault.redeemToBuyback(1 * 1e18);
        VM.stopPrank();

        assertEq(payoutAmount, 1 * 1e6, "window redemption payout mismatch");
    }

    function testReserveInsufficiencyBlocksRedemption() public {
        _purchase(INVESTOR, 10_000 * 1e6);

        _queueAndExecuteBuybackPriceUpdate(2_000_000);
        vault.setBuybackActive(true);
        _fundBuybackReserve(10 * 1e6);

        VM.startPrank(INVESTOR);
        token.approve(address(vault), 10 * 1e18);
        (bool success,) = address(vault).call(abi.encodeWithSelector(vault.redeemToBuyback.selector, 10 * 1e18));
        VM.stopPrank();

        assertTrue(!success, "redemption should fail when reserve is insufficient");
    }

    function testEmergencyGuardianCanPauseVault() public {
        _purchase(INVESTOR, 10_000 * 1e6);
        vault.setBuybackAdmin(BUYBACK_ADMIN);
        vault.setReserveManager(RESERVE_MANAGER);
        vault.setEmergencyGuardian(VAULT_GUARDIAN);

        VM.prank(BUYBACK_ADMIN);
        vault.setBuybackPricePerToken(1_000_000);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackPricePerTokenUpdate();
        VM.prank(BUYBACK_ADMIN);
        vault.setBuybackActive(true);

        stable.mint(RESERVE_MANAGER, 100 * 1e6);
        VM.startPrank(RESERVE_MANAGER);
        stable.approve(address(vault), 100 * 1e6);
        vault.fundBuybackReserve(100 * 1e6);
        VM.stopPrank();

        VM.prank(VAULT_GUARDIAN);
        vault.pause();
        assertTrue(vault.paused(), "vault guardian pause failed");

        VM.startPrank(INVESTOR);
        token.approve(address(vault), 1 * 1e18);
        (bool redeemSuccess,) = address(vault).call(abi.encodeWithSelector(vault.redeemToBuyback.selector, 1 * 1e18));
        VM.stopPrank();
        assertTrue(!redeemSuccess, "redeem should fail while paused");

        VM.prank(VAULT_GUARDIAN);
        (bool unpauseSuccess,) = address(vault).call(abi.encodeWithSelector(vault.unpause.selector));
        assertTrue(!unpauseSuccess, "guardian should not unpause");

        vault.unpause();
        assertTrue(!vault.paused(), "owner unpause failed");
    }

    function testVaultReserveCanBecomeShortButRemainsSeparatedFromDistributor() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        _depositRevenueFromOwner(1_000 * 1e6, "2026-11", "November net cash flow", keccak256("2026-11-report"));

        _queueAndExecuteBuybackPriceUpdate(2_000_000);
        vault.setBuybackActive(true);
        _fundBuybackReserve(200 * 1e6);
        _simulateVaultOutflow(50 * 1e6);

        assertEq(vault.settlementTokenBalance(), 150 * 1e6, "vault payout balance mismatch");
        assertEq(vault.buybackReserveBalance(), 200 * 1e6, "vault reserve ledger mismatch");
        assertEq(distributor.payoutTokenAvailableForClaims(), 1_000 * 1e6, "distributor claims liquidity should remain intact");
    }

    function testBuybackPriceUpdateIsTimelocked() public {
        _configureTimedBuybackGovernance(1 days);

        vault.setBuybackPricePerToken(2_000_000);
        assertEq(vault.buybackPricePerToken(), 0, "price should not update immediately");

        (bool earlySuccess,) =
            address(vault).call(abi.encodeWithSelector(vault.executeBuybackPricePerTokenUpdate.selector));
        assertTrue(!earlySuccess, "price update should not execute before delay");

        VM.warp(block.timestamp + 1 days);
        vault.executeBuybackPricePerTokenUpdate();
        assertEq(vault.buybackPricePerToken(), 2_000_000, "price should update after delay");
    }

    function testBuybackWindowUpdateIsTimelocked() public {
        _configureTimedBuybackGovernance(1 days);
        vault.setMinimumBuybackNoticePeriod(1 days);
        VM.warp(block.timestamp + 1 days);
        vault.executeMinimumBuybackNoticePeriodUpdate();

        uint256 newWindowStart = block.timestamp + 2 days;
        uint256 newWindowEnd = block.timestamp + 3 days;
        vault.setBuybackWindow(newWindowStart, newWindowEnd);

        assertEq(vault.buybackWindowStart(), 0, "window should not update immediately");
        assertEq(vault.buybackWindowEnd(), 0, "window should not update immediately");

        (bool earlySuccess,) =
            address(vault).call(abi.encodeWithSelector(vault.executeBuybackWindowUpdate.selector));
        assertTrue(!earlySuccess, "window update should not execute before delay");

        VM.warp(block.timestamp + 1 days);
        vault.executeBuybackWindowUpdate();
        assertEq(vault.buybackWindowStart(), newWindowStart, "window start mismatch");
        assertEq(vault.buybackWindowEnd(), newWindowEnd, "window end mismatch");
    }

    function testReserveWithdrawalIsTimelocked() public {
        _configureTimedBuybackGovernance(1 days);
        _fundBuybackReserve(200 * 1e6);

        vault.withdrawBuybackReserve(EXTERNAL_RECIPIENT, 50 * 1e6);
        assertEq(vault.buybackReserveBalance(), 200 * 1e6, "reserve should not change immediately");

        (bool earlyExecuteSuccess,) =
            address(vault).call(abi.encodeWithSelector(vault.executeBuybackReserveWithdrawal.selector));
        assertTrue(!earlyExecuteSuccess, "reserve withdrawal should not execute before delay");

        VM.warp(block.timestamp + 1 days);
        vault.executeBuybackReserveWithdrawal();
        assertEq(vault.buybackReserveBalance(), 150 * 1e6, "reserve should update after delay");
        assertEq(stable.balanceOf(EXTERNAL_RECIPIENT), 50 * 1e6, "recipient payout mismatch");
    }

    function testBuybackGovernanceDelayCannotBeReducedBelowMinimum() public {
        (bool success,) = address(vault).call(abi.encodeWithSelector(vault.setGovernanceDelay.selector, 3599));
        assertTrue(!success, "buyback governance delay below minimum should fail");
        assertEq(vault.governanceDelay(), MIN_TEST_GOVERNANCE_DELAY, "buyback governance delay should remain unchanged");
    }

    function testVaultRecoveryIsTimelockedAndProtectsSettlementToken() public {
        (bool settlementRecoverySucceeded,) = address(vault).call(
            abi.encodeWithSelector(vault.queueUnsupportedTokenRecovery.selector, address(stable), RECOVERY_RECIPIENT, 1)
        );
        assertTrue(!settlementRecoverySucceeded, "settlement token recovery should fail");

        vault.queueUnsupportedTokenRecovery(address(auxiliaryToken), RECOVERY_RECIPIENT, 90 * 1e18);

        (bool earlyExecuteSucceeded,) =
            address(vault).call(abi.encodeWithSelector(vault.executeUnsupportedTokenRecovery.selector));
        assertTrue(!earlyExecuteSucceeded, "vault recovery should be timelocked");

        VM.warp(block.timestamp + vault.recoveryDelay());
        vault.executeUnsupportedTokenRecovery();

        assertEq(auxiliaryToken.balanceOf(RECOVERY_RECIPIENT), 90 * 1e18, "vault recovery mismatch");
    }
}
