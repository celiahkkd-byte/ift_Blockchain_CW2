// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MarketRiskControls} from "../contracts/MarketRiskControls.sol";
import {RoleManager} from "../contracts/RoleManager.sol";
import {SystemRoles} from "../contracts/utils/SystemRoles.sol";
import {TestBase} from "./utils/SystemTestBase.sol";

contract MarketRiskControlsTest is TestBase {
    address internal constant INITIAL_ASSET = address(0x1001);
    address internal constant OTHER_ASSET = address(0x1002);
    address internal constant RISK_ADMIN = address(0x2001);
    address internal constant MARKET_ADMIN = address(0x2002);
    address internal constant MARKET_GUARDIAN = address(0x2003);

    bytes32 internal constant STANDARD_ORDER_CLASS = keccak256("STANDARD_ORDER");

    RoleManager internal roleManager;
    MarketRiskControls internal controls;

    function setUp() public {
        roleManager = new RoleManager(address(this));
        controls = new MarketRiskControls(address(this), INITIAL_ASSET, "ipfs://steam/market/initial.json");
        controls.setRoleManager(address(roleManager));
        controls.setEmergencyGuardian(MARKET_GUARDIAN);

        roleManager.setRole(SystemRoles.MARKET_ADMIN_ROLE, MARKET_ADMIN, true);
        roleManager.setRole(SystemRoles.MARKET_GUARDIAN_ROLE, MARKET_GUARDIAN, true);
    }

    function testMarketAdminCanManageAssetClassFeeAndPolicyControls() public {
        VM.prank(MARKET_ADMIN);
        controls.setSettlementAssetAllowed(OTHER_ASSET, true);

        VM.prank(MARKET_ADMIN);
        controls.setInvalidOrderClass(STANDARD_ORDER_CLASS, true);

        VM.prank(MARKET_ADMIN);
        controls.setMaxProtocolFeeBps(750);

        VM.prank(MARKET_ADMIN);
        controls.setMarketPolicyURI("ipfs://steam/market/updated.json");

        assertTrue(controls.settlementAssetAllowed(OTHER_ASSET), "market admin asset policy mismatch");
        assertTrue(controls.invalidOrderClass(STANDARD_ORDER_CLASS), "market admin order class mismatch");
        assertEq(controls.maxProtocolFeeBps(), 750, "market admin fee cap mismatch");
        assertEq(controls.marketPolicyURI(), "ipfs://steam/market/updated.json", "market policy uri mismatch");
    }

    function testEmergencyGuardianCanHaltButCannotResumeTrading() public {
        VM.prank(MARKET_GUARDIAN);
        controls.setTradingHalted(true);
        assertTrue(controls.tradingHalted(), "guardian halt should succeed");

        VM.prank(MARKET_GUARDIAN);
        (bool resumeSuccess,) =
            address(controls).call(abi.encodeWithSelector(controls.setTradingHalted.selector, false));
        assertTrue(!resumeSuccess, "guardian resume should fail");

        VM.prank(MARKET_ADMIN);
        controls.setTradingHalted(false);
        assertTrue(!controls.tradingHalted(), "market admin should resume trading");
    }

    function testOwnerCanDelegateRiskAdminButFeeCapCannotExceedScale() public {
        controls.setRiskAdmin(RISK_ADMIN);

        VM.prank(RISK_ADMIN);
        controls.setSettlementAssetAllowed(OTHER_ASSET, true);
        assertTrue(controls.settlementAssetAllowed(OTHER_ASSET), "risk admin asset policy mismatch");

        VM.prank(RISK_ADMIN);
        (bool excessiveFeeSuccess,) =
            address(controls).call(abi.encodeWithSelector(controls.setMaxProtocolFeeBps.selector, 10_001));
        assertTrue(!excessiveFeeSuccess, "fee cap above scale should fail");
    }

    function testRevokedMarketAdminLosesConfigurationAuthority() public {
        roleManager.setRole(SystemRoles.MARKET_ADMIN_ROLE, MARKET_ADMIN, false);

        VM.prank(MARKET_ADMIN);
        (bool success,) =
            address(controls).call(abi.encodeWithSelector(controls.setSettlementAssetAllowed.selector, OTHER_ASSET, true));
        assertTrue(!success, "revoked market admin should lose access");
    }

    function testRoleGrantHasNoEffectUntilRoleManagerIsActuallyWired() public {
        RoleManager detachedRoleManager = new RoleManager(address(this));
        MarketRiskControls unwiredControls =
            new MarketRiskControls(address(this), INITIAL_ASSET, "ipfs://steam/market/unwired.json");

        detachedRoleManager.setRole(SystemRoles.MARKET_ADMIN_ROLE, MARKET_ADMIN, true);

        VM.prank(MARKET_ADMIN);
        (bool unwiredSuccess,) = address(unwiredControls).call(
            abi.encodeWithSelector(unwiredControls.setSettlementAssetAllowed.selector, OTHER_ASSET, true)
        );
        assertTrue(!unwiredSuccess, "role-based admin should fail before role manager wiring");

        unwiredControls.setRoleManager(address(detachedRoleManager));

        VM.prank(MARKET_ADMIN);
        unwiredControls.setSettlementAssetAllowed(OTHER_ASSET, true);
        assertTrue(unwiredControls.settlementAssetAllowed(OTHER_ASSET), "wired role manager should activate admin role");
    }

    function testDirectRiskAdminRemainsPrivilegedUntilExplicitlyCleared() public {
        controls.setRiskAdmin(RISK_ADMIN);
        roleManager.setRole(SystemRoles.MARKET_ADMIN_ROLE, RISK_ADMIN, true);
        roleManager.setRole(SystemRoles.MARKET_ADMIN_ROLE, RISK_ADMIN, false);

        VM.prank(RISK_ADMIN);
        controls.setMaxProtocolFeeBps(650);

        assertEq(controls.maxProtocolFeeBps(), 650, "direct risk admin should remain active despite role revocation");
    }
}
