// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {RoleManager} from "../contracts/RoleManager.sol";
import {SystemRoles} from "../contracts/utils/SystemRoles.sol";
import {TestBase} from "./utils/SystemTestBase.sol";

contract RoleManagerTest is TestBase {
    address internal constant ACCOUNT = address(0xBEEF);
    address internal constant ACCOUNT_TWO = address(0xBEE2);
    address internal constant ACCOUNT_THREE = address(0xBEE3);

    RoleManager internal roleManager;

    function setUp() public {
        roleManager = new RoleManager(address(this));
    }

    function testOwnerCanSetSingleAndBatchRoles() public {
        roleManager.setRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, ACCOUNT, true);
        assertTrue(roleManager.hasRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, ACCOUNT), "single role update failed");

        address[] memory accounts = new address[](2);
        accounts[0] = ACCOUNT_TWO;
        accounts[1] = ACCOUNT_THREE;
        roleManager.setRoleBatch(SystemRoles.MARKET_ADMIN_ROLE, accounts, true);

        assertTrue(roleManager.hasRole(SystemRoles.MARKET_ADMIN_ROLE, ACCOUNT_TWO), "batch role update failed");
        assertTrue(roleManager.hasRole(SystemRoles.MARKET_ADMIN_ROLE, ACCOUNT_THREE), "batch role update failed");
    }

    function testNonOwnerCannotManageRolesAndZeroAddressIsRejected() public {
        VM.prank(ACCOUNT);
        (bool unauthorisedSuccess,) = address(roleManager).call(
            abi.encodeWithSelector(roleManager.setRole.selector, SystemRoles.ELIGIBLE_INVESTOR_ROLE, ACCOUNT_TWO, true)
        );
        assertTrue(!unauthorisedSuccess, "non-owner role mutation should fail");

        (bool zeroAddressSuccess,) = address(roleManager).call(
            abi.encodeWithSelector(roleManager.setRole.selector, SystemRoles.ELIGIBLE_INVESTOR_ROLE, address(0), true)
        );
        assertTrue(!zeroAddressSuccess, "zero-address role update should fail");
    }

    function testTimelockOwnedRoleManagerCanOnlyBeChangedThroughQueuedGovernance() public {
        CoreTimelock timelock = new CoreTimelock(address(this), 1 hours, address(this), address(this), address(this));
        RoleManager governedRoleManager = new RoleManager(address(timelock));

        bytes memory grantRoleCall =
            abi.encodeWithSelector(governedRoleManager.setRole.selector, SystemRoles.MARKET_ADMIN_ROLE, ACCOUNT, true);

        (bool directOwnerCallSuccess,) = address(governedRoleManager).call(grantRoleCall);
        assertTrue(!directOwnerCallSuccess, "direct owner-style mutation should fail once timelock owns role manager");

        bytes32 salt = keccak256("grant-market-admin");
        timelock.schedule(address(governedRoleManager), 0, grantRoleCall, salt);
        VM.warp(block.timestamp + timelock.minDelay());
        timelock.execute(address(governedRoleManager), 0, grantRoleCall, salt);

        assertTrue(
            governedRoleManager.hasRole(SystemRoles.MARKET_ADMIN_ROLE, ACCOUNT),
            "timelocked role mutation should succeed"
        );
    }

    function testRoleRevocationTakesEffectImmediately() public {
        roleManager.setRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, ACCOUNT, true);
        assertTrue(roleManager.hasRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, ACCOUNT), "grant should succeed");

        roleManager.setRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, ACCOUNT, false);
        assertTrue(!roleManager.hasRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, ACCOUNT), "revocation should succeed");
    }
}
