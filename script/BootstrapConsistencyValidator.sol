// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../contracts/BuybackVault.sol";
import {MarketRiskControls} from "../contracts/MarketRiskControls.sol";
import {MatchingEngine} from "../contracts/MatchingEngine.sol";
import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {RoleManager} from "../contracts/RoleManager.sol";
import {SecondaryTradingVenue} from "../contracts/SecondaryTradingVenue.sol";
import {SettlementRouter} from "../contracts/SettlementRouter.sol";
import {SignedOrderBook} from "../contracts/SignedOrderBook.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";
import {SystemEmergencyController} from "../contracts/SystemEmergencyController.sol";
import {TransferVenueRegistry} from "../contracts/TransferVenueRegistry.sol";
import {GovernedBootstrapPlanner} from "./GovernedBootstrapPlanner.sol";
import {SystemRoles} from "../contracts/utils/SystemRoles.sol";

library BootstrapConsistencyValidator {
    struct RuntimeExpectations {
        string tokenPolicyUri;
        string transferVenuePolicyUri;
        bool transferRestrictionsEnabled;
        bool investorEligibilityEnforced;
        uint256 maxProtocolFeeBps;
        address feeRecipient;
        uint256 requiredClaimReserveFloor;
        uint256 requiredBuybackReserveFloor;
        uint256 minimumClaimReserveCoverageBps;
        uint256 minimumBuybackReserveCoverageBps;
        uint256 maxReportingDefaults;
        uint256 distressCurePeriod;
    }

    function validate(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        GovernedBootstrapPlanner.BootstrapConfig memory bootstrapConfig,
        RuntimeExpectations memory runtimeExpectations
    ) internal view {
        _validateModulePairings(addresses, bootstrapConfig);
        _validateRoleAndMigrationWiring(addresses);
        _validateGuardianConfiguration(addresses);
        _validateVenueAndMarketLinks(addresses, bootstrapConfig, runtimeExpectations);
        _validateRoleAssignments(addresses, bootstrapConfig);
        _validateRuntimeFlags(addresses, runtimeExpectations);
    }

    function _validateModulePairings(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        GovernedBootstrapPlanner.BootstrapConfig memory bootstrapConfig
    ) private view {
        SteamRevenueToken token = SteamRevenueToken(addresses.token);
        PrimaryIssuancePool pool = PrimaryIssuancePool(addresses.pool);
        RevenueDistributor distributor = RevenueDistributor(addresses.distributor);
        BuybackVault vault = BuybackVault(addresses.vault);
        SecondaryTradingVenue secondaryVenue = SecondaryTradingVenue(addresses.secondaryVenue);
        TransferVenueRegistry venueRegistry = TransferVenueRegistry(addresses.venueRegistry);

        require(token.revenueDistributor() == addresses.distributor, "token/distributor binding mismatch");
        require(address(pool.saleToken()) == addresses.token, "pool token mismatch");
        require(address(pool.paymentToken()) == bootstrapConfig.settlementToken, "pool settlement mismatch");
        require(address(distributor.productToken()) == addresses.token, "distributor token mismatch");
        require(address(distributor.primarySalePool()) == addresses.pool, "distributor pool mismatch");
        require(address(distributor.settlementToken()) == bootstrapConfig.settlementToken, "distributor settlement mismatch");
        require(address(vault.productToken()) == addresses.token, "vault token mismatch");
        require(address(vault.settlementToken()) == bootstrapConfig.settlementToken, "vault settlement mismatch");
        require(address(secondaryVenue.productToken()) == addresses.token, "secondary venue token mismatch");
        require(address(secondaryVenue.settlementToken()) == bootstrapConfig.settlementToken, "secondary venue settlement mismatch");
        require(address(venueRegistry.productToken()) == addresses.token, "registry token mismatch");
        require(address(venueRegistry.revenueDistributor()) == addresses.distributor, "registry distributor mismatch");
        require(address(venueRegistry.buybackVault()) == addresses.vault, "registry vault mismatch");
        require(address(venueRegistry.defaultSettlementToken()) == bootstrapConfig.settlementToken, "registry settlement mismatch");
    }

    function _validateRoleAndMigrationWiring(GovernedBootstrapPlanner.SystemAddresses memory addresses) private view {
        require(SteamRevenueToken(addresses.token).roleManager() == addresses.roleManager, "token role manager mismatch");
        require(PrimaryIssuancePool(addresses.pool).roleManager() == addresses.roleManager, "pool role manager mismatch");
        require(RevenueDistributor(addresses.distributor).roleManager() == addresses.roleManager, "distributor role manager mismatch");
        require(BuybackVault(addresses.vault).roleManager() == addresses.roleManager, "vault role manager mismatch");
        require(SecondaryTradingVenue(addresses.secondaryVenue).roleManager() == addresses.roleManager, "secondary venue role manager mismatch");
        require(MarketRiskControls(addresses.marketRiskControls).roleManager() == addresses.roleManager, "risk controls role manager mismatch");
        require(MatchingEngine(addresses.matchingEngine).roleManager() == addresses.roleManager, "matching engine role manager mismatch");
        require(SystemEmergencyController(addresses.emergencyController).roleManager() == addresses.roleManager, "controller role manager mismatch");
        require(
            SteamRevenueToken(addresses.token).lifecycleController() == addresses.emergencyController,
            "token lifecycle mismatch"
        );
        require(
            PrimaryIssuancePool(addresses.pool).lifecycleController() == addresses.emergencyController,
            "pool lifecycle mismatch"
        );
        require(
            RevenueDistributor(addresses.distributor).lifecycleController() == addresses.emergencyController,
            "distributor lifecycle mismatch"
        );
        require(BuybackVault(addresses.vault).lifecycleController() == addresses.emergencyController, "vault lifecycle mismatch");
        require(
            SecondaryTradingVenue(addresses.secondaryVenue).lifecycleController() == addresses.emergencyController,
            "secondary venue lifecycle mismatch"
        );
        require(
            MarketRiskControls(addresses.marketRiskControls).lifecycleController() == addresses.emergencyController,
            "risk controls lifecycle mismatch"
        );
        require(
            MatchingEngine(addresses.matchingEngine).lifecycleController() == addresses.emergencyController,
            "matching engine lifecycle mismatch"
        );

        require(PrimaryIssuancePool(addresses.pool).migrationCoordinator() == addresses.migrationCoordinator, "pool migration mismatch");
        require(RevenueDistributor(addresses.distributor).migrationCoordinator() == addresses.migrationCoordinator, "distributor migration mismatch");
        require(BuybackVault(addresses.vault).migrationCoordinator() == addresses.migrationCoordinator, "vault migration mismatch");
        require(
            SecondaryTradingVenue(addresses.secondaryVenue).migrationCoordinator() == addresses.migrationCoordinator,
            "secondary venue migration mismatch"
        );
        require(MatchingEngine(addresses.matchingEngine).migrationCoordinator() == addresses.migrationCoordinator, "matching engine migration mismatch");

        MigrationCoordinator coordinator = MigrationCoordinator(addresses.migrationCoordinator);
        require(coordinator.activeModuleByType(coordinator.MODULE_TOKEN()) == addresses.token, "token active module mismatch");
        require(
            coordinator.activeModuleByType(coordinator.MODULE_PRIMARY_ISSUANCE()) == addresses.pool,
            "pool active module mismatch"
        );
        require(
            coordinator.activeModuleByType(coordinator.MODULE_REVENUE_DISTRIBUTOR()) == addresses.distributor,
            "distributor active module mismatch"
        );
        require(
            coordinator.activeModuleByType(coordinator.MODULE_BUYBACK_VAULT()) == addresses.vault,
            "vault active module mismatch"
        );
        require(
            coordinator.activeModuleByType(coordinator.MODULE_SECONDARY_VENUE()) == addresses.secondaryVenue,
            "secondary venue active module mismatch"
        );
        require(
            coordinator.activeModuleByType(coordinator.MODULE_MATCHING_ENGINE()) == addresses.matchingEngine,
            "matching engine active module mismatch"
        );
        require(
            coordinator.activeModuleByType(coordinator.MODULE_EMERGENCY_CONTROLLER()) == addresses.emergencyController,
            "emergency controller active module mismatch"
        );
    }

    function _validateGuardianConfiguration(GovernedBootstrapPlanner.SystemAddresses memory addresses) private view {
        RoleManager roleManager = RoleManager(addresses.roleManager);

        require(SteamRevenueToken(addresses.token).pauseGuardian() == addresses.emergencyController, "token guardian mismatch");
        require(PrimaryIssuancePool(addresses.pool).emergencyGuardian() == addresses.emergencyController, "pool guardian mismatch");
        require(
            RevenueDistributor(addresses.distributor).emergencyGuardian() == addresses.emergencyController,
            "distributor guardian mismatch"
        );
        require(BuybackVault(addresses.vault).emergencyGuardian() == addresses.emergencyController, "vault guardian mismatch");
        require(
            SecondaryTradingVenue(addresses.secondaryVenue).emergencyGuardian() == addresses.emergencyController,
            "secondary venue guardian mismatch"
        );
        require(
            MarketRiskControls(addresses.marketRiskControls).emergencyGuardian() == addresses.emergencyController,
            "risk controls guardian mismatch"
        );
        require(
            MatchingEngine(addresses.matchingEngine).emergencyGuardian() == addresses.emergencyController,
            "matching engine guardian mismatch"
        );

        require(
            roleManager.hasRole(SystemRoles.PAUSE_GUARDIAN_ROLE, addresses.emergencyController),
            "pause guardian role missing"
        );
        require(
            roleManager.hasRole(SystemRoles.SALE_GUARDIAN_ROLE, addresses.emergencyController),
            "sale guardian role missing"
        );
        require(
            roleManager.hasRole(SystemRoles.DISTRIBUTOR_GUARDIAN_ROLE, addresses.emergencyController),
            "distributor guardian role missing"
        );
        require(
            roleManager.hasRole(SystemRoles.BUYBACK_GUARDIAN_ROLE, addresses.emergencyController),
            "buyback guardian role missing"
        );
        require(
            roleManager.hasRole(SystemRoles.MARKET_GUARDIAN_ROLE, addresses.emergencyController),
            "market guardian role missing"
        );
    }

    function _validateVenueAndMarketLinks(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        GovernedBootstrapPlanner.BootstrapConfig memory bootstrapConfig,
        RuntimeExpectations memory runtimeExpectations
    ) private view {
        TransferVenueRegistry venueRegistry = TransferVenueRegistry(addresses.venueRegistry);
        SignedOrderBook orderBook = SignedOrderBook(addresses.signedOrderBook);
        SettlementRouter router = SettlementRouter(addresses.settlementRouter);
        MatchingEngine matchingEngine = MatchingEngine(addresses.matchingEngine);
        MarketRiskControls riskControls = MarketRiskControls(addresses.marketRiskControls);
        SystemEmergencyController controller = SystemEmergencyController(addresses.emergencyController);
        RevenueDistributor distributor = RevenueDistributor(addresses.distributor);

        require(distributor.venueRegistryAdmin() == addresses.venueRegistry, "venue registry admin mismatch");
        require(keccak256(bytes(SteamRevenueToken(addresses.token).policyURI())) == keccak256(bytes(runtimeExpectations.tokenPolicyUri)), "token policy uri mismatch");
        require(
            keccak256(bytes(venueRegistry.transferVenuePolicyURI()))
                == keccak256(bytes(runtimeExpectations.transferVenuePolicyUri)),
            "registry policy uri mismatch"
        );
        require(
            keccak256(bytes(riskControls.marketPolicyURI())) == keccak256(bytes(bootstrapConfig.matchingEnginePolicyUri)),
            "market policy uri mismatch"
        );
        require(venueRegistry.settlementAssetAllowed(bootstrapConfig.settlementToken), "registry settlement asset missing");
        require(riskControls.settlementAssetAllowed(bootstrapConfig.settlementToken), "risk settlement asset missing");
        require(riskControls.maxProtocolFeeBps() == runtimeExpectations.maxProtocolFeeBps, "max protocol fee mismatch");

        require(orderBook.matchingEngine() == addresses.matchingEngine, "order book engine mismatch");
        require(router.matchingEngine() == addresses.matchingEngine, "router engine mismatch");
        require(address(matchingEngine.ORDER_BOOK()) == addresses.signedOrderBook, "matching engine order book mismatch");
        require(address(matchingEngine.SETTLEMENT_ROUTER()) == addresses.settlementRouter, "matching engine router mismatch");
        require(address(matchingEngine.RISK_CONTROLS()) == addresses.marketRiskControls, "matching engine risk controls mismatch");
        require(matchingEngine.feeRecipient() == runtimeExpectations.feeRecipient, "fee recipient mismatch");
        require(matchingEngine.makerFeeBps() == bootstrapConfig.makerFeeBps, "maker fee mismatch");
        require(matchingEngine.takerFeeBps() == bootstrapConfig.takerFeeBps, "taker fee mismatch");

        require(address(controller.matchingEngine()) == addresses.matchingEngine, "controller matching engine mismatch");
        require(address(controller.marketRiskControls()) == addresses.marketRiskControls, "controller risk controls mismatch");
        require(
            controller.requiredClaimReserveFloor() == runtimeExpectations.requiredClaimReserveFloor,
            "claim reserve floor mismatch"
        );
        require(
            controller.requiredBuybackReserveFloor() == runtimeExpectations.requiredBuybackReserveFloor,
            "buyback reserve floor mismatch"
        );
        require(
            controller.minimumClaimReserveCoverageBps() == runtimeExpectations.minimumClaimReserveCoverageBps,
            "claim coverage mismatch"
        );
        require(
            controller.minimumBuybackReserveCoverageBps() == runtimeExpectations.minimumBuybackReserveCoverageBps,
            "buyback coverage mismatch"
        );
        require(
            controller.maxReportingDefaults() == runtimeExpectations.maxReportingDefaults,
            "reporting default threshold mismatch"
        );
        require(
            controller.distressCurePeriod() == runtimeExpectations.distressCurePeriod,
            "distress cure period mismatch"
        );

        _requireVenueState(
            venueRegistry,
            addresses.secondaryVenue,
            bootstrapConfig.settlementToken,
            bootstrapConfig.secondaryVenuePolicyUri,
            true
        );
        _requireVenueState(
            venueRegistry,
            addresses.matchingEngine,
            bootstrapConfig.settlementToken,
            bootstrapConfig.matchingEnginePolicyUri,
            false
        );
    }

    function _validateRoleAssignments(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        GovernedBootstrapPlanner.BootstrapConfig memory bootstrapConfig
    ) private view {
        RoleManager roleManager = RoleManager(addresses.roleManager);

        if (bootstrapConfig.roles.grantSystemAllowlistBypass) {
            _requireRole(roleManager, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.treasury, "treasury bypass missing");
            _requireRole(roleManager, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.pool, "pool bypass missing");
            _requireRole(roleManager, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.secondaryVenue, "secondary venue bypass missing");
            _requireRole(roleManager, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.vault, "vault bypass missing");
            _requireRole(roleManager, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.distributor, "distributor bypass missing");
            _requireRole(roleManager, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.emergencyController, "controller bypass missing");
            _requireRole(roleManager, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.timelock, "timelock bypass missing");
        }

        if (bootstrapConfig.roles.venueRegistryAdmin != address(0)) {
            require(
                TransferVenueRegistry(addresses.venueRegistry).registryAdmin() == bootstrapConfig.roles.venueRegistryAdmin,
                "registry admin mismatch"
            );
            _requireRole(
                roleManager,
                SystemRoles.VENUE_REGISTRY_ADMIN_ROLE,
                bootstrapConfig.roles.venueRegistryAdmin,
                "registry admin role missing"
            );
        }

        _requireOptionalRole(roleManager, SystemRoles.EMERGENCY_OPERATOR_ROLE, bootstrapConfig.roles.emergencyOperator);
        _requireOptionalRole(roleManager, SystemRoles.METADATA_ADMIN_ROLE, bootstrapConfig.roles.metadataAdmin);
        _requireOptionalRole(roleManager, SystemRoles.TREASURY_ADMIN_ROLE, bootstrapConfig.roles.treasuryAdmin);
        _requireOptionalRole(roleManager, SystemRoles.ALLOWLIST_ADMIN_ROLE, bootstrapConfig.roles.allowlistAdmin);
        _requireOptionalRole(roleManager, SystemRoles.SALE_ADMIN_ROLE, bootstrapConfig.roles.saleAdmin);
        _requireOptionalRole(roleManager, SystemRoles.DISTRIBUTION_ADMIN_ROLE, bootstrapConfig.roles.distributionAdmin);
        _requireOptionalRole(roleManager, SystemRoles.REVENUE_OPERATOR_ROLE, bootstrapConfig.roles.revenueOperator);
        _requireOptionalRole(roleManager, SystemRoles.BUYBACK_ADMIN_ROLE, bootstrapConfig.roles.buybackAdmin);
        _requireOptionalRole(roleManager, SystemRoles.RESERVE_MANAGER_ROLE, bootstrapConfig.roles.reserveManager);
        _requireOptionalRole(roleManager, SystemRoles.MARKET_ADMIN_ROLE, bootstrapConfig.roles.marketAdmin);
        _requireOptionalRole(roleManager, SystemRoles.MARKET_GUARDIAN_ROLE, bootstrapConfig.roles.marketGuardian);

        if (bootstrapConfig.roles.revenueOperator != address(0)) {
            require(
                RevenueDistributor(addresses.distributor).revenueOperator() == bootstrapConfig.roles.revenueOperator,
                "revenue operator mismatch"
            );
        }
    }

    function _validateRuntimeFlags(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        RuntimeExpectations memory runtimeExpectations
    ) private view {
        require(
            SteamRevenueToken(addresses.token).transferRestrictionsEnabled() == runtimeExpectations.transferRestrictionsEnabled,
            "transfer restrictions mismatch"
        );
        require(
            PrimaryIssuancePool(addresses.pool).investorEligibilityEnforced() == runtimeExpectations.investorEligibilityEnforced,
            "investor eligibility mismatch"
        );
    }

    function _requireRole(RoleManager roleManager, bytes32 role, address account, string memory errorMessage) private view {
        require(roleManager.hasRole(role, account), errorMessage);
    }

    function _requireOptionalRole(RoleManager roleManager, bytes32 role, address account) private view {
        if (account == address(0)) {
            return;
        }
        require(roleManager.hasRole(role, account), "expected role missing");
    }

    function _requireVenueState(
        TransferVenueRegistry venueRegistry,
        address venue,
        address settlementToken,
        string memory expectedPolicyUri,
        bool claimExcluded
    ) private view {
        (
            bool registered,
            bool active,
            bool deprecated,
            bool venueClaimExcluded,
            TransferVenueRegistry.VenueKind kind,
            address settlementAsset,
            ,
            ,
            ,
            string memory venuePolicyURI
        ) = venueRegistry.venueState(venue);

        require(registered, "venue not registered");
        require(active, "venue not active");
        require(!deprecated, "venue deprecated");
        require(kind == TransferVenueRegistry.VenueKind.ORDERBOOK, "venue kind mismatch");
        require(venueClaimExcluded == claimExcluded, "venue exclusion mismatch");
        require(settlementAsset == settlementToken, "venue settlement mismatch");
        require(keccak256(bytes(venuePolicyURI)) == keccak256(bytes(expectedPolicyUri)), "venue policy uri mismatch");
    }
}
