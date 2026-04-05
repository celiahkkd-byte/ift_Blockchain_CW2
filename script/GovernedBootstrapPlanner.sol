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
import {SystemRoles} from "../contracts/utils/SystemRoles.sol";

library GovernedBootstrapPlanner {
    bytes32 private constant _MODULE_TOKEN = keccak256("TOKEN");
    bytes32 private constant _MODULE_PRIMARY_ISSUANCE = keccak256("PRIMARY_ISSUANCE");
    bytes32 private constant _MODULE_REVENUE_DISTRIBUTOR = keccak256("REVENUE_DISTRIBUTOR");
    bytes32 private constant _MODULE_BUYBACK_VAULT = keccak256("BUYBACK_VAULT");
    bytes32 private constant _MODULE_SECONDARY_VENUE = keccak256("SECONDARY_VENUE");
    bytes32 private constant _MODULE_MATCHING_ENGINE = keccak256("MATCHING_ENGINE");
    bytes32 private constant _MODULE_EMERGENCY_CONTROLLER = keccak256("EMERGENCY_CONTROLLER");

    struct SystemAddresses {
        address timelock;
        address treasury;
        address roleManager;
        address migrationCoordinator;
        address token;
        address pool;
        address distributor;
        address vault;
        address venueRegistry;
        address secondaryVenue;
        address emergencyController;
        address signedOrderBook;
        address marketRiskControls;
        address settlementRouter;
        address matchingEngine;
    }

    struct RoleAssignments {
        address venueRegistryAdmin;
        address emergencyOperator;
        address metadataAdmin;
        address treasuryAdmin;
        address allowlistAdmin;
        address saleAdmin;
        address distributionAdmin;
        address revenueOperator;
        address buybackAdmin;
        address reserveManager;
        address marketAdmin;
        address marketGuardian;
        bool grantSystemAllowlistBypass;
    }

    struct BootstrapConfig {
        address settlementToken;
        string secondaryVenuePolicyUri;
        string matchingEnginePolicyUri;
        uint256 makerFeeBps;
        uint256 takerFeeBps;
        uint256 requiredClaimReserveFloor;
        uint256 requiredBuybackReserveFloor;
        uint256 minimumClaimReserveCoverageBps;
        uint256 minimumBuybackReserveCoverageBps;
        uint256 maxReportingDefaults;
        uint256 distressCurePeriod;
        RoleAssignments roles;
    }

    function bootstrapSalt(string memory bootstrapLabel) internal pure returns (bytes32) {
        return keccak256(bytes(bootstrapLabel));
    }

    function buildBatch(SystemAddresses memory addresses, BootstrapConfig memory config)
        internal
        pure
        returns (address[] memory targets, uint256[] memory values, bytes[] memory data)
    {
        uint256 operationCount = _countOperations(config.roles);
        targets = new address[](operationCount);
        values = new uint256[](operationCount);
        data = new bytes[](operationCount);

        uint256 index;
        index = _pushRoleManagerWiring(targets, values, data, index, addresses);
        index = _pushMigrationCoordinatorWiring(targets, values, data, index, addresses);
        index = _pushMarketStackBootstrap(targets, values, data, index, addresses, config);
        index = _pushVenueBootstrap(targets, values, data, index, addresses, config);
        index = _pushModuleRegistrations(targets, values, data, index, addresses);
        index = _pushEmergencyGuardianWiring(targets, values, data, index, addresses);
        index = _pushLifecycleAndThresholdWiring(targets, values, data, index, addresses, config);
        index = _pushEmergencyControllerRoleGrants(targets, values, data, index, addresses);

        if (config.roles.grantSystemAllowlistBypass) {
            index = _pushAllowlistBypassGrants(targets, values, data, index, addresses);
        }

        if (config.roles.venueRegistryAdmin != address(0)) {
            index = _push(
                targets,
                values,
                data,
                index,
                addresses.venueRegistry,
                abi.encodeWithSelector(TransferVenueRegistry.setRegistryAdmin.selector, config.roles.venueRegistryAdmin)
            );
            index = _push(
                targets,
                values,
                data,
                index,
                addresses.roleManager,
                abi.encodeWithSelector(
                    RoleManager.setRole.selector, SystemRoles.VENUE_REGISTRY_ADMIN_ROLE, config.roles.venueRegistryAdmin, true
                )
            );
        }

        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.EMERGENCY_OPERATOR_ROLE, config.roles.emergencyOperator);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.METADATA_ADMIN_ROLE, config.roles.metadataAdmin);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.TREASURY_ADMIN_ROLE, config.roles.treasuryAdmin);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.ALLOWLIST_ADMIN_ROLE, config.roles.allowlistAdmin);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.SALE_ADMIN_ROLE, config.roles.saleAdmin);
        index = _pushOptionalRole(
            targets, values, data, index, addresses.roleManager, SystemRoles.DISTRIBUTION_ADMIN_ROLE, config.roles.distributionAdmin
        );
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.REVENUE_OPERATOR_ROLE, config.roles.revenueOperator);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.BUYBACK_ADMIN_ROLE, config.roles.buybackAdmin);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.RESERVE_MANAGER_ROLE, config.roles.reserveManager);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.MARKET_ADMIN_ROLE, config.roles.marketAdmin);
        index = _pushOptionalRole(targets, values, data, index, addresses.roleManager, SystemRoles.MARKET_GUARDIAN_ROLE, config.roles.marketGuardian);

        require(index == operationCount, "bootstrap plan mismatch");
    }

    function _pushRoleManagerWiring(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses
    ) private pure returns (uint256) {
        index = _push(targets, values, data, index, addresses.token, abi.encodeWithSelector(SteamRevenueToken.setRoleManager.selector, addresses.roleManager));
        index = _push(
            targets, values, data, index, addresses.pool, abi.encodeWithSelector(PrimaryIssuancePool.setRoleManager.selector, addresses.roleManager)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.distributor,
            abi.encodeWithSelector(RevenueDistributor.setRoleManager.selector, addresses.roleManager)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.vault,
            abi.encodeWithSelector(BuybackVault.setRoleManager.selector, addresses.roleManager)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.secondaryVenue,
            abi.encodeWithSelector(SecondaryTradingVenue.setRoleManager.selector, addresses.roleManager)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.marketRiskControls,
            abi.encodeWithSelector(MarketRiskControls.setRoleManager.selector, addresses.roleManager)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.matchingEngine,
            abi.encodeWithSelector(MatchingEngine.setRoleManager.selector, addresses.roleManager)
        );
        return _push(
            targets,
            values,
            data,
            index,
            addresses.emergencyController,
            abi.encodeWithSelector(SystemEmergencyController.setRoleManager.selector, addresses.roleManager)
        );
    }

    function _pushMigrationCoordinatorWiring(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses
    ) private pure returns (uint256) {
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.pool,
            abi.encodeWithSelector(PrimaryIssuancePool.setMigrationCoordinator.selector, addresses.migrationCoordinator)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.distributor,
            abi.encodeWithSelector(RevenueDistributor.setMigrationCoordinator.selector, addresses.migrationCoordinator)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.vault,
            abi.encodeWithSelector(BuybackVault.setMigrationCoordinator.selector, addresses.migrationCoordinator)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.secondaryVenue,
            abi.encodeWithSelector(SecondaryTradingVenue.setMigrationCoordinator.selector, addresses.migrationCoordinator)
        );
        return _push(
            targets,
            values,
            data,
            index,
            addresses.matchingEngine,
            abi.encodeWithSelector(MatchingEngine.setMigrationCoordinator.selector, addresses.migrationCoordinator)
        );
    }

    function _pushMarketStackBootstrap(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses,
        BootstrapConfig memory config
    ) private pure returns (uint256) {
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.emergencyController,
            abi.encodeWithSelector(
                SystemEmergencyController.setAdvancedMarketStack.selector,
                addresses.matchingEngine,
                addresses.marketRiskControls
            )
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.signedOrderBook,
            abi.encodeWithSelector(SignedOrderBook.setMatchingEngine.selector, addresses.matchingEngine)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.settlementRouter,
            abi.encodeWithSelector(SettlementRouter.setMatchingEngine.selector, addresses.matchingEngine)
        );
        return _push(
            targets,
            values,
            data,
            index,
            addresses.matchingEngine,
            abi.encodeWithSelector(MatchingEngine.setFeeModel.selector, config.makerFeeBps, config.takerFeeBps)
        );
    }

    function _pushVenueBootstrap(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses,
        BootstrapConfig memory config
    ) private pure returns (uint256) {
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.token,
            abi.encodeWithSelector(SteamRevenueToken.proposeRevenueDistributor.selector, addresses.distributor)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.distributor,
            abi.encodeWithSelector(RevenueDistributor.acceptTokenBinding.selector)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.distributor,
            abi.encodeWithSelector(RevenueDistributor.setVenueRegistryAdmin.selector, addresses.venueRegistry)
        );
        index = _push(targets, values, data, index, addresses.venueRegistry, _secondaryVenueRegistration(addresses, config));
        return _push(targets, values, data, index, addresses.venueRegistry, _matchingEngineRegistration(addresses, config));
    }

    function _secondaryVenueRegistration(SystemAddresses memory addresses, BootstrapConfig memory config)
        private
        pure
        returns (bytes memory)
    {
        return abi.encodeWithSelector(
            TransferVenueRegistry.registerVenue.selector,
            addresses.secondaryVenue,
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            true,
            config.settlementToken,
            uint24(0),
            uint256(0),
            uint256(0),
            config.secondaryVenuePolicyUri
        );
    }

    function _matchingEngineRegistration(SystemAddresses memory addresses, BootstrapConfig memory config)
        private
        pure
        returns (bytes memory)
    {
        return abi.encodeWithSelector(
            TransferVenueRegistry.registerVenue.selector,
            addresses.matchingEngine,
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            false,
            config.settlementToken,
            uint24(0),
            uint256(0),
            uint256(0),
            config.matchingEnginePolicyUri
        );
    }

    function _pushModuleRegistrations(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses
    ) private pure returns (uint256) {
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.migrationCoordinator,
            abi.encodeWithSelector(MigrationCoordinator.registerModule.selector, _MODULE_TOKEN, addresses.token, true)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.migrationCoordinator,
            abi.encodeWithSelector(MigrationCoordinator.registerModule.selector, _MODULE_PRIMARY_ISSUANCE, addresses.pool, true)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.migrationCoordinator,
            abi.encodeWithSelector(MigrationCoordinator.registerModule.selector, _MODULE_REVENUE_DISTRIBUTOR, addresses.distributor, true)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.migrationCoordinator,
            abi.encodeWithSelector(MigrationCoordinator.registerModule.selector, _MODULE_BUYBACK_VAULT, addresses.vault, true)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.migrationCoordinator,
            abi.encodeWithSelector(MigrationCoordinator.registerModule.selector, _MODULE_SECONDARY_VENUE, addresses.secondaryVenue, true)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.migrationCoordinator,
            abi.encodeWithSelector(MigrationCoordinator.registerModule.selector, _MODULE_MATCHING_ENGINE, addresses.matchingEngine, true)
        );
        return _push(
            targets,
            values,
            data,
            index,
            addresses.migrationCoordinator,
            abi.encodeWithSelector(
                MigrationCoordinator.registerModule.selector, _MODULE_EMERGENCY_CONTROLLER, addresses.emergencyController, true
            )
        );
    }

    function _pushEmergencyControllerRoleGrants(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses
    ) private pure returns (uint256) {
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.roleManager,
            abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.PAUSE_GUARDIAN_ROLE, addresses.emergencyController, true)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.roleManager,
            abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.SALE_GUARDIAN_ROLE, addresses.emergencyController, true)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.roleManager,
            abi.encodeWithSelector(
                RoleManager.setRole.selector, SystemRoles.DISTRIBUTOR_GUARDIAN_ROLE, addresses.emergencyController, true
            )
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.roleManager,
            abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.BUYBACK_GUARDIAN_ROLE, addresses.emergencyController, true)
        );
        return _push(
            targets,
            values,
            data,
            index,
            addresses.roleManager,
            abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.MARKET_GUARDIAN_ROLE, addresses.emergencyController, true)
        );
    }

    function _pushLifecycleAndThresholdWiring(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses,
        BootstrapConfig memory config
    ) private pure returns (uint256) {
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.token,
            abi.encodeWithSelector(SteamRevenueToken.setLifecycleController.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.pool,
            abi.encodeWithSelector(PrimaryIssuancePool.setLifecycleController.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.distributor,
            abi.encodeWithSelector(RevenueDistributor.setLifecycleController.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.vault,
            abi.encodeWithSelector(BuybackVault.setLifecycleController.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.secondaryVenue,
            abi.encodeWithSelector(SecondaryTradingVenue.setLifecycleController.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.marketRiskControls,
            abi.encodeWithSelector(MarketRiskControls.setLifecycleController.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.matchingEngine,
            abi.encodeWithSelector(MatchingEngine.setLifecycleController.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.emergencyController,
            abi.encodeWithSelector(
                SystemEmergencyController.setReserveObligations.selector,
                config.requiredClaimReserveFloor,
                config.requiredBuybackReserveFloor
            )
        );
        return _push(
            targets,
            values,
            data,
            index,
            addresses.emergencyController,
            abi.encodeWithSelector(
                SystemEmergencyController.setDistressThresholds.selector,
                config.minimumClaimReserveCoverageBps,
                config.minimumBuybackReserveCoverageBps,
                config.maxReportingDefaults,
                config.distressCurePeriod
            )
        );
    }

    function _pushEmergencyGuardianWiring(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses
    ) private pure returns (uint256) {
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.token,
            abi.encodeWithSelector(SteamRevenueToken.setPauseGuardian.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.pool,
            abi.encodeWithSelector(PrimaryIssuancePool.setEmergencyGuardian.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.distributor,
            abi.encodeWithSelector(RevenueDistributor.setEmergencyGuardian.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.vault,
            abi.encodeWithSelector(BuybackVault.setEmergencyGuardian.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.secondaryVenue,
            abi.encodeWithSelector(SecondaryTradingVenue.setEmergencyGuardian.selector, addresses.emergencyController)
        );
        index = _push(
            targets,
            values,
            data,
            index,
            addresses.marketRiskControls,
            abi.encodeWithSelector(MarketRiskControls.setEmergencyGuardian.selector, addresses.emergencyController)
        );
        return _push(
            targets,
            values,
            data,
            index,
            addresses.matchingEngine,
            abi.encodeWithSelector(MatchingEngine.setEmergencyGuardian.selector, addresses.emergencyController)
        );
    }

    function _countOperations(RoleAssignments memory roles) private pure returns (uint256 count) {
        count = 50;

        if (roles.grantSystemAllowlistBypass) {
            count += 7;
        }
        if (roles.venueRegistryAdmin != address(0)) {
            count += 2;
        }
        if (roles.emergencyOperator != address(0)) {
            count += 1;
        }
        if (roles.metadataAdmin != address(0)) {
            count += 1;
        }
        if (roles.treasuryAdmin != address(0)) {
            count += 1;
        }
        if (roles.allowlistAdmin != address(0)) {
            count += 1;
        }
        if (roles.saleAdmin != address(0)) {
            count += 1;
        }
        if (roles.distributionAdmin != address(0)) {
            count += 1;
        }
        if (roles.revenueOperator != address(0)) {
            count += 1;
        }
        if (roles.buybackAdmin != address(0)) {
            count += 1;
        }
        if (roles.reserveManager != address(0)) {
            count += 1;
        }
        if (roles.marketAdmin != address(0)) {
            count += 1;
        }
        if (roles.marketGuardian != address(0)) {
            count += 1;
        }
    }

    function _pushAllowlistBypassGrants(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        SystemAddresses memory addresses
    ) private pure returns (uint256) {
        index = _push(
            targets, values, data, index, addresses.roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.treasury, true)
        );
        index = _push(
            targets, values, data, index, addresses.roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.pool, true)
        );
        index = _push(
            targets, values, data, index, addresses.roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.secondaryVenue, true)
        );
        index = _push(
            targets, values, data, index, addresses.roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.vault, true)
        );
        index = _push(
            targets, values, data, index, addresses.roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.distributor, true)
        );
        index = _push(
            targets, values, data, index, addresses.roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.emergencyController, true)
        );
        index = _push(
            targets, values, data, index, addresses.roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, SystemRoles.ALLOWLIST_BYPASS_ROLE, addresses.timelock, true)
        );
        return index;
    }

    function _pushOptionalRole(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        address roleManager,
        bytes32 role,
        address account
    ) private pure returns (uint256) {
        if (account == address(0)) {
            return index;
        }
        return _push(
            targets, values, data, index, roleManager, abi.encodeWithSelector(RoleManager.setRole.selector, role, account, true)
        );
    }

    function _push(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory data,
        uint256 index,
        address target,
        bytes memory callData
    ) private pure returns (uint256) {
        targets[index] = target;
        values[index] = 0;
        data[index] = callData;
        return index + 1;
    }

}
