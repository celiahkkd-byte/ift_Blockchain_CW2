// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../contracts/BuybackVault.sol";
import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {MarketRiskControls} from "../contracts/MarketRiskControls.sol";
import {MatchingEngine} from "../contracts/MatchingEngine.sol";
import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {MockStablecoin} from "../contracts/mocks/MockStablecoin.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {RoleManager} from "../contracts/RoleManager.sol";
import {SecondaryTradingVenue} from "../contracts/SecondaryTradingVenue.sol";
import {SettlementRouter} from "../contracts/SettlementRouter.sol";
import {SignedOrderBook} from "../contracts/SignedOrderBook.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";
import {SystemEmergencyController} from "../contracts/SystemEmergencyController.sol";
import {TransferVenueRegistry} from "../contracts/TransferVenueRegistry.sol";
import {BootstrapConsistencyValidator} from "../script/BootstrapConsistencyValidator.sol";
import {GovernedBootstrapPlanner} from "../script/GovernedBootstrapPlanner.sol";
import {GovernancePostureValidator} from "../script/GovernancePostureValidator.sol";
import {SystemRoles} from "../contracts/utils/SystemRoles.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract GovernedBootstrapWorkflowTest is SystemTestBase {
    address internal constant VENUE_REGISTRY_ADMIN = address(0xA00B);
    address internal constant MARKET_ADMIN = address(0xA00C);
    address internal constant MARKET_GUARDIAN = address(0xA00D);

    CoreTimelock internal timelock;
    RoleManager internal centralRoleManager;
    MigrationCoordinator internal coordinator;

    function setUp() public override {
        stable = new MockStablecoin("Mock USD", "mUSD", 6, address(this), STABLE_INITIAL_SUPPLY);
        auxiliaryToken = new MockStablecoin("Mock Reward", "mRWD", 18, address(this), 20_000 * 1e18);

        timelock = new CoreTimelock(address(this), MIN_TEST_GOVERNANCE_DELAY, address(this), address(this), address(this));
        centralRoleManager = new RoleManager(address(timelock));
        coordinator = new MigrationCoordinator(address(timelock));

        token = new SteamRevenueToken(
            address(timelock),
            TREASURY,
            INITIAL_SUPPLY,
            ASSET_REFERENCE,
            CONTRACT_URI,
            ASSET_DOCUMENT_URI,
            POLICY_URI
        );
        pool = new PrimaryIssuancePool(address(timelock), address(token), address(stable), address(this), TOKEN_PRICE);
        distributor =
            new RevenueDistributor(address(timelock), address(token), address(pool), address(stable), OPERATOR, TREASURY);
        vault = new BuybackVault(address(timelock), address(token), address(stable));
        venueRegistry = new TransferVenueRegistry(
            address(timelock),
            address(token),
            address(distributor),
            address(vault),
            address(stable),
            TRANSFER_VENUE_POLICY_URI
        );
        secondaryVenue = new SecondaryTradingVenue(address(timelock), address(token), address(stable));
        emergencyController = new SystemEmergencyController(
            address(timelock),
            address(token),
            address(pool),
            address(distributor),
            address(vault),
            address(secondaryVenue)
        );
        marketOrderBook = new SignedOrderBook(address(timelock));
        marketRiskControls = new MarketRiskControls(address(timelock), address(stable), MARKET_POLICY_URI);
        marketSettlementRouter = new SettlementRouter(address(timelock));
        marketMatchingEngine = new MatchingEngine(
            address(timelock),
            address(marketOrderBook),
            address(marketSettlementRouter),
            address(marketRiskControls),
            TREASURY
        );

        _queueAndExecuteBootstrap();
    }

    function testBootstrapBatchWiresGovernedSystemAndDelegatesRoles() public {
        assertEq(token.roleManager(), address(centralRoleManager), "token role manager mismatch");
        assertEq(pool.roleManager(), address(centralRoleManager), "pool role manager mismatch");
        assertEq(distributor.roleManager(), address(centralRoleManager), "distributor role manager mismatch");
        assertEq(vault.roleManager(), address(centralRoleManager), "vault role manager mismatch");
        assertEq(secondaryVenue.roleManager(), address(centralRoleManager), "secondary venue role manager mismatch");
        assertEq(marketRiskControls.roleManager(), address(centralRoleManager), "risk controls role manager mismatch");
        assertEq(marketMatchingEngine.roleManager(), address(centralRoleManager), "matching engine role manager mismatch");
        assertEq(emergencyController.roleManager(), address(centralRoleManager), "controller role manager mismatch");

        assertEq(pool.migrationCoordinator(), address(coordinator), "pool migration coordinator mismatch");
        assertEq(distributor.migrationCoordinator(), address(coordinator), "distributor migration coordinator mismatch");
        assertEq(vault.migrationCoordinator(), address(coordinator), "vault migration coordinator mismatch");
        assertEq(secondaryVenue.migrationCoordinator(), address(coordinator), "secondary venue migration coordinator mismatch");
        assertEq(marketMatchingEngine.migrationCoordinator(), address(coordinator), "matching engine migration coordinator mismatch");

        assertEq(token.revenueDistributor(), address(distributor), "token binding mismatch");
        assertEq(distributor.venueRegistryAdmin(), address(venueRegistry), "venue registry admin mismatch");
        assertEq(marketOrderBook.matchingEngine(), address(marketMatchingEngine), "order book engine mismatch");
        assertEq(marketSettlementRouter.matchingEngine(), address(marketMatchingEngine), "router engine mismatch");
        assertEq(marketMatchingEngine.makerFeeBps(), 100, "maker fee mismatch");
        assertEq(marketMatchingEngine.takerFeeBps(), 50, "taker fee mismatch");
        assertEq(venueRegistry.registryAdmin(), VENUE_REGISTRY_ADMIN, "registry admin mismatch");
        assertTrue(venueRegistry.isVenueTransferEnabled(address(secondaryVenue)), "secondary venue should be active");
        assertTrue(venueRegistry.isVenueTransferEnabled(address(marketMatchingEngine)), "matching engine venue should be active");

        assertEq(coordinator.activeModuleByType(coordinator.MODULE_TOKEN()), address(token), "token active module mismatch");
        assertEq(
            coordinator.activeModuleByType(coordinator.MODULE_REVENUE_DISTRIBUTOR()),
            address(distributor),
            "distributor active module mismatch"
        );
        assertEq(
            coordinator.activeModuleByType(coordinator.MODULE_MATCHING_ENGINE()),
            address(marketMatchingEngine),
            "matching engine active module mismatch"
        );

        assertTrue(
            centralRoleManager.hasRole(SystemRoles.PAUSE_GUARDIAN_ROLE, address(emergencyController)),
            "controller pause guardian role missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.SALE_GUARDIAN_ROLE, address(emergencyController)),
            "controller sale guardian role missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.BUYBACK_GUARDIAN_ROLE, address(emergencyController)),
            "controller buyback guardian role missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.MARKET_GUARDIAN_ROLE, address(emergencyController)),
            "controller market guardian role missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(pool)),
            "pool allowlist bypass missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(secondaryVenue)),
            "secondary venue allowlist bypass missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, TREASURY),
            "treasury allowlist bypass missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.VENUE_REGISTRY_ADMIN_ROLE, VENUE_REGISTRY_ADMIN),
            "venue registry admin role missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.EMERGENCY_OPERATOR_ROLE, EMERGENCY_OPERATOR),
            "emergency operator role missing"
        );
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.REVENUE_OPERATOR_ROLE, OPERATOR),
            "revenue operator role missing"
        );
        assertTrue(centralRoleManager.hasRole(SystemRoles.MARKET_ADMIN_ROLE, MARKET_ADMIN), "market admin role missing");
        assertTrue(
            centralRoleManager.hasRole(SystemRoles.MARKET_GUARDIAN_ROLE, MARKET_GUARDIAN),
            "market guardian role missing"
        );

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateSecondaryVenueIncidentPosture();
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should close under emergency operator");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should close under emergency operator");
        assertTrue(marketRiskControls.tradingHalted(), "risk controls should halt under emergency operator");

        VM.prank(MARKET_ADMIN);
        marketMatchingEngine.setMarketClosed(false);
        VM.prank(MARKET_ADMIN);
        marketRiskControls.setTradingHalted(false);
        VM.prank(MARKET_ADMIN);
        marketMatchingEngine.setFeeModel(75, 60);
        assertEq(marketMatchingEngine.makerFeeBps(), 75, "market admin maker fee update failed");
        assertEq(marketMatchingEngine.takerFeeBps(), 60, "market admin taker fee update failed");
    }

    function testBootstrapValidatorsAcceptExpectedConfigurationAndRejectMismatch() public {
        timelock.disableOwnerBypass();

        GovernedBootstrapPlanner.SystemAddresses memory addresses = _buildAddresses();
        GovernedBootstrapPlanner.BootstrapConfig memory bootstrapConfig = _buildBootstrapConfig();
        GovernancePostureValidator.Expectations memory governanceExpectations;
        BootstrapConsistencyValidator.RuntimeExpectations memory runtimeExpectations;

        governanceExpectations.timelockOwner = address(this);
        governanceExpectations.minDelay = MIN_TEST_GOVERNANCE_DELAY;
        governanceExpectations.proposer = address(this);
        governanceExpectations.executor = address(this);
        governanceExpectations.canceller = address(this);
        governanceExpectations.requireOwnerBypassDisabled = true;

        runtimeExpectations.tokenPolicyUri = POLICY_URI;
        runtimeExpectations.transferVenuePolicyUri = TRANSFER_VENUE_POLICY_URI;
        runtimeExpectations.transferRestrictionsEnabled = false;
        runtimeExpectations.investorEligibilityEnforced = false;
        runtimeExpectations.maxProtocolFeeBps = 1_000;
        runtimeExpectations.feeRecipient = TREASURY;
        runtimeExpectations.requiredClaimReserveFloor = 250_000_000;
        runtimeExpectations.requiredBuybackReserveFloor = 100_000_000;
        runtimeExpectations.minimumClaimReserveCoverageBps = 10_000;
        runtimeExpectations.minimumBuybackReserveCoverageBps = 10_000;
        runtimeExpectations.maxReportingDefaults = 1;
        runtimeExpectations.distressCurePeriod = 7 days;

        GovernancePostureValidator.validate(addresses, governanceExpectations);
        BootstrapConsistencyValidator.validate(addresses, bootstrapConfig, runtimeExpectations);

        runtimeExpectations.feeRecipient = address(0xFEE0);
        (bool success,) = address(this).call(
            abi.encodeWithSelector(this._validateBootstrapExternal.selector, addresses, bootstrapConfig, runtimeExpectations)
        );
        assertTrue(!success, "validator should reject mismatched fee recipient");
    }

    function _validateBootstrapExternal(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        GovernedBootstrapPlanner.BootstrapConfig memory bootstrapConfig,
        BootstrapConsistencyValidator.RuntimeExpectations memory runtimeExpectations
    ) external view {
        BootstrapConsistencyValidator.validate(addresses, bootstrapConfig, runtimeExpectations);
    }

    function _queueAndExecuteBootstrap() internal {
        GovernedBootstrapPlanner.SystemAddresses memory addresses = _buildAddresses();
        GovernedBootstrapPlanner.BootstrapConfig memory config = _buildBootstrapConfig();

        bytes32 salt = GovernedBootstrapPlanner.bootstrapSalt("governed-bootstrap-test");
        (address[] memory targets, uint256[] memory values, bytes[] memory data) =
            GovernedBootstrapPlanner.buildBatch(addresses, config);

        timelock.scheduleBatch(targets, values, data, salt);
        VM.warp(block.timestamp + timelock.minDelay());
        timelock.executeBatch(targets, values, data, salt);
    }

    function _buildAddresses() internal view returns (GovernedBootstrapPlanner.SystemAddresses memory addresses) {
        addresses.timelock = address(timelock);
        addresses.treasury = TREASURY;
        addresses.roleManager = address(centralRoleManager);
        addresses.migrationCoordinator = address(coordinator);
        addresses.token = address(token);
        addresses.pool = address(pool);
        addresses.distributor = address(distributor);
        addresses.vault = address(vault);
        addresses.venueRegistry = address(venueRegistry);
        addresses.secondaryVenue = address(secondaryVenue);
        addresses.emergencyController = address(emergencyController);
        addresses.signedOrderBook = address(marketOrderBook);
        addresses.marketRiskControls = address(marketRiskControls);
        addresses.settlementRouter = address(marketSettlementRouter);
        addresses.matchingEngine = address(marketMatchingEngine);
    }

    function _buildBootstrapConfig() internal view returns (GovernedBootstrapPlanner.BootstrapConfig memory config) {
        config.settlementToken = address(stable);
        config.secondaryVenuePolicyUri = "ipfs://steam/venues/secondary-trading-venue.json";
        config.matchingEnginePolicyUri = MARKET_POLICY_URI;
        config.makerFeeBps = 100;
        config.takerFeeBps = 50;
        config.requiredClaimReserveFloor = 250_000_000;
        config.requiredBuybackReserveFloor = 100_000_000;
        config.minimumClaimReserveCoverageBps = 10_000;
        config.minimumBuybackReserveCoverageBps = 10_000;
        config.maxReportingDefaults = 1;
        config.distressCurePeriod = 7 days;
        config.roles.venueRegistryAdmin = VENUE_REGISTRY_ADMIN;
        config.roles.emergencyOperator = EMERGENCY_OPERATOR;
        config.roles.metadataAdmin = METADATA_ADMIN;
        config.roles.treasuryAdmin = TREASURY_ADMIN;
        config.roles.allowlistAdmin = METADATA_ADMIN;
        config.roles.saleAdmin = SALE_ADMIN;
        config.roles.distributionAdmin = DISTRIBUTION_ADMIN;
        config.roles.revenueOperator = OPERATOR;
        config.roles.buybackAdmin = BUYBACK_ADMIN;
        config.roles.reserveManager = RESERVE_MANAGER;
        config.roles.marketAdmin = MARKET_ADMIN;
        config.roles.marketGuardian = MARKET_GUARDIAN;
        config.roles.grantSystemAllowlistBypass = true;
    }
}
