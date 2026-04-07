// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract SteamRevenueTokenTest is SystemTestBase {
    function testTokenMetadataAndFixedSupplyState() public view {
        assertEq(token.name(), "Steam Revenue Token", "name mismatch");
        assertEq(token.symbol(), "SVT", "symbol mismatch");
        assertEq(token.decimals(), 18, "decimals mismatch");
        assertEq(token.maxSupply(), INITIAL_SUPPLY, "max supply mismatch");
        assertEq(token.totalSupply(), INITIAL_SUPPLY, "total supply mismatch");
        assertEq(token.treasury(), TREASURY, "treasury mismatch");
        assertEq(token.revenueDistributor(), address(distributor), "distributor mismatch");
        assertEq(token.contractURI(), CONTRACT_URI, "contract uri mismatch");
        assertEq(token.assetDocumentURI(), ASSET_DOCUMENT_URI, "asset document uri mismatch");
        assertEq(token.policyURI(), POLICY_URI, "policy uri mismatch");
        assertEq(token.balanceOf(TREASURY), INITIAL_SUPPLY - SALE_INVENTORY, "treasury inventory mismatch");
        assertEq(token.balanceOf(address(pool)), SALE_INVENTORY, "sale pool inventory mismatch");
    }

    function testTreasuryReleaseDoesNotChangeTotalSupply() public {
        uint256 totalSupplyBefore = token.totalSupply();
        uint256 poolBalanceBefore = token.balanceOf(address(pool));
        uint256 treasuryBalanceBefore = token.balanceOf(TREASURY);

        VM.prank(TREASURY);
        bool released = token.releaseTreasuryInventory(address(pool), 10_000 * 1e18, "Series A top-up");

        assertTrue(released, "treasury release failed");
        assertEq(token.totalSupply(), totalSupplyBefore, "treasury release should not mint");
        assertEq(token.balanceOf(address(pool)), poolBalanceBefore + 10_000 * 1e18, "pool balance mismatch");
        assertEq(token.balanceOf(TREASURY), treasuryBalanceBefore - 10_000 * 1e18, "treasury balance mismatch");
    }

    function testTreasuryUpdateRequiresInventoryMigration() public {
        (bool success,) = address(token).call(abi.encodeWithSelector(token.setTreasury.selector, NEW_TREASURY));
        assertTrue(success, "treasury update queue should succeed");
        assertEq(token.treasury(), TREASURY, "treasury should remain unchanged");

        (bool executionSuccess,) = address(token).call(abi.encodeWithSelector(token.executeTreasuryUpdate.selector));
        assertTrue(!executionSuccess, "treasury update should require migration before execution");
    }

    function testTreasuryCanBeUpdatedAfterInventoryMigration() public {
        uint256 treasuryInventory = token.balanceOf(TREASURY);

        VM.prank(TREASURY);
        assertTrue(token.transfer(NEW_TREASURY, treasuryInventory), "treasury migration transfer failed");

        _queueAndExecuteTreasuryUpdate(NEW_TREASURY);

        assertEq(token.treasury(), NEW_TREASURY, "treasury update failed");
        assertEq(token.balanceOf(TREASURY), 0, "old treasury should be empty");
        assertEq(token.balanceOf(NEW_TREASURY), treasuryInventory, "new treasury inventory mismatch");

        VM.prank(NEW_TREASURY);
        bool released = token.releaseTreasuryInventory(address(pool), 5_000 * 1e18, "Migrated treasury tranche");

        assertTrue(released, "new treasury should release inventory");
        assertEq(token.balanceOf(address(pool)), SALE_INVENTORY + 5_000 * 1e18, "pool inventory mismatch");
    }

    function testPauseBlocksTransfersAndBurns() public {
        token.pause();

        VM.prank(TREASURY);
        (bool success,) = address(token).call(abi.encodeWithSelector(token.transfer.selector, INVESTOR, 1 * 1e18));
        assertTrue(!success, "paused transfer should fail");

        VM.prank(TREASURY);
        (bool burnSucceeded,) = address(token).call(abi.encodeWithSelector(token.burn.selector, 1_000 * 1e18));
        assertTrue(!burnSucceeded, "paused burn should fail");

        assertEq(token.totalSupply(), INITIAL_SUPPLY, "paused burn must not change supply");
    }

    function testMetadataAdminCanUpdateUris() public {
        token.setMetadataAdmin(METADATA_ADMIN);

        VM.prank(METADATA_ADMIN);
        token.setPolicyURI("ipfs://steam/policy-admin.json");

        assertEq(token.policyURI(), "ipfs://steam/policy-admin.json", "metadata admin update mismatch");
    }

    function testTreasuryAdminCanUpdateTreasuryAfterMigration() public {
        token.setTreasuryAdmin(TREASURY_ADMIN);

        uint256 treasuryInventory = token.balanceOf(TREASURY);
        VM.prank(TREASURY);
        assertTrue(token.transfer(NEW_TREASURY, treasuryInventory), "treasury migration transfer failed");

        VM.prank(TREASURY_ADMIN);
        token.setTreasury(NEW_TREASURY);
        VM.warp(block.timestamp + token.governanceDelay());
        VM.prank(TREASURY_ADMIN);
        token.executeTreasuryUpdate();

        assertEq(token.treasury(), NEW_TREASURY, "treasury admin update failed");
    }

    function testTreasuryUpdateIsTimelocked() public {
        _configureTimedTokenGovernance(1 days);
        uint256 treasuryInventory = token.balanceOf(TREASURY);

        VM.prank(TREASURY);
        assertTrue(token.transfer(NEW_TREASURY, treasuryInventory), "treasury migration transfer failed");

        token.setTreasury(NEW_TREASURY);
        assertEq(token.treasury(), TREASURY, "treasury should not update immediately");

        (bool earlyExecuteSuccess,) = address(token).call(abi.encodeWithSelector(token.executeTreasuryUpdate.selector));
        assertTrue(!earlyExecuteSuccess, "treasury update should not execute before delay");

        VM.warp(block.timestamp + 1 days);
        token.executeTreasuryUpdate();
        assertEq(token.treasury(), NEW_TREASURY, "treasury should update after delay");
    }

    function testTokenGovernanceDelayCannotBeReducedBelowMinimum() public {
        (bool success,) = address(token).call(abi.encodeWithSelector(token.setGovernanceDelay.selector, 3599));
        assertTrue(!success, "token governance delay below minimum should fail");
        assertEq(token.governanceDelay(), MIN_TEST_GOVERNANCE_DELAY, "token governance delay should remain unchanged");
    }

    function testPauseGuardianCanPauseButOnlyOwnerCanUnpause() public {
        token.setPauseGuardian(PAUSE_GUARDIAN);

        VM.prank(PAUSE_GUARDIAN);
        token.pause();

        assertTrue(token.paused(), "guardian pause failed");

        VM.prank(PAUSE_GUARDIAN);
        (bool guardianUnpauseSucceeded,) = address(token).call(abi.encodeWithSelector(token.unpause.selector));
        assertTrue(!guardianUnpauseSucceeded, "guardian should not unpause");

        token.unpause();
        assertTrue(!token.paused(), "owner unpause failed");
    }

    function testBurnFromUsesAllowance() public {
        VM.prank(TREASURY);
        assertTrue(token.transfer(INVESTOR, 100 * 1e18), "treasury transfer failed");

        VM.startPrank(INVESTOR);
        token.approve(address(this), 40 * 1e18);
        VM.stopPrank();

        token.burnFrom(INVESTOR, 25 * 1e18);

        assertEq(token.balanceOf(INVESTOR), 75 * 1e18, "burnFrom balance mismatch");
        assertEq(token.allowance(INVESTOR, address(this)), 15 * 1e18, "allowance mismatch");
        assertEq(token.totalSupply(), INITIAL_SUPPLY - 25 * 1e18, "supply mismatch");
    }

    function testRevenueDistributorProposalRequiresContractAddress() public {
        (bool success,) =
            address(token).call(abi.encodeWithSelector(token.proposeRevenueDistributor.selector, address(0x1234)));
        assertTrue(!success, "EOA distributor proposal should fail");
    }

    function testRevenueDistributorBindingUsesProposalAndAcceptance() public view {
        assertEq(token.pendingRevenueDistributor(), address(0), "pending distributor should be cleared");
        assertEq(token.revenueDistributor(), address(distributor), "accepted distributor mismatch");
        assertEq(token.revenueDistributorLocked(), false, "distributor should remain unlocked pre-live");
    }

    function testRevenueDistributorCanBeCorrectedBeforeLive() public {
        RevenueDistributor replacement =
            new RevenueDistributor(address(this), address(token), address(pool), address(stable), OPERATOR, TREASURY);

        token.proposeRevenueDistributor(address(replacement));
        assertEq(token.pendingRevenueDistributor(), address(replacement), "pending distributor mismatch");

        replacement.acceptTokenBinding();

        assertEq(token.revenueDistributor(), address(replacement), "replacement distributor mismatch");
        assertEq(token.pendingRevenueDistributor(), address(0), "pending distributor should clear");
    }

    function testRevenueDistributorManualLockBlocksFurtherChanges() public {
        token.lockRevenueDistributor();
        assertEq(token.revenueDistributorLocked(), true, "manual lock should persist");

        RevenueDistributor replacement =
            new RevenueDistributor(address(this), address(token), address(pool), address(stable), OPERATOR, TREASURY);

        (bool success,) =
            address(token).call(abi.encodeWithSelector(token.proposeRevenueDistributor.selector, address(replacement)));
        assertTrue(!success, "locked distributor should not be replaceable");
    }

    function testRevenueDistributorAutoLocksOnFirstDeposit() public {
        _purchase(INVESTOR, 100_000 * 1e6);
        assertEq(token.revenueDistributorLocked(), false, "distributor should start unlocked");

        _depositRevenueFromOwner(100 * 1e6, "2026-04", "April net revenue", REPORT_HASH);

        assertEq(token.revenueDistributorLocked(), true, "first live deposit should auto-lock distributor");

        RevenueDistributor replacement =
            new RevenueDistributor(address(this), address(token), address(pool), address(stable), OPERATOR, TREASURY);
        (bool success,) =
            address(token).call(abi.encodeWithSelector(token.proposeRevenueDistributor.selector, address(replacement)));
        assertTrue(!success, "live distributor should not be replaceable");
    }

    function testUnsupportedTokenRecoveryIsTimelockedAndProtectsToken() public {
        (bool selfQueueSucceeded,) = address(token).call(
            abi.encodeWithSelector(token.queueUnsupportedTokenRecovery.selector, address(token), RECOVERY_RECIPIENT, 1)
        );
        assertTrue(!selfQueueSucceeded, "self token recovery should fail");

        token.queueUnsupportedTokenRecovery(address(auxiliaryToken), RECOVERY_RECIPIENT, 50 * 1e18);

        (address tokenAddress, address recipient, uint256 amount,, bool pending) = token.recoveryRequest();
        assertEq(tokenAddress, address(auxiliaryToken), "queued token mismatch");
        assertEq(recipient, RECOVERY_RECIPIENT, "queued recipient mismatch");
        assertEq(amount, 50 * 1e18, "queued amount mismatch");
        assertTrue(pending, "recovery should be pending");

        (bool earlyExecuteSucceeded,) =
            address(token).call(abi.encodeWithSelector(token.executeUnsupportedTokenRecovery.selector));
        assertTrue(!earlyExecuteSucceeded, "recovery should be timelocked");

        VM.warp(block.timestamp + token.recoveryDelay());
        token.executeUnsupportedTokenRecovery();

        assertEq(auxiliaryToken.balanceOf(RECOVERY_RECIPIENT), 50 * 1e18, "recovery mismatch");
        (,,,, bool pendingAfterExecution) = token.recoveryRequest();
        assertTrue(!pendingAfterExecution, "recovery queue should clear after execution");
    }

    function testTwoStepOwnershipTransferStillControlsTokenAdministration() public {
        token.transferOwnership(NEXT_OWNER);
        assertEq(token.pendingOwner(), NEXT_OWNER, "pending owner mismatch");

        VM.prank(NEXT_OWNER);
        token.acceptOwnership();

        assertEq(token.owner(), NEXT_OWNER, "owner mismatch");

        VM.prank(NEXT_OWNER);
        token.setContractURI("ipfs://steam/contract-v2.json");

        assertEq(token.contractURI(), "ipfs://steam/contract-v2.json", "updated contract uri mismatch");
    }
}
