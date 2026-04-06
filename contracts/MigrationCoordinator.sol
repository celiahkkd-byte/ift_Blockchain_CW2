// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Owned} from "./utils/Owned.sol";
import {
    IBuybackVaultMigrationControl,
    IBuybackVaultMigrationState,
    IMatchingEngineMigrationControl,
    IMatchingEngineMigrationState,
    IPrimaryIssuancePoolMigrationControl,
    IPrimaryIssuancePoolMigrationState,
    IRevenueDistributorMigrationControl,
    IRevenueDistributorMigrationState,
    ISecondaryTradingVenueMigrationControl,
    ISecondaryTradingVenueMigrationState
} from "./interfaces/IMigrationControl.sol";

/// @title Migration Coordinator
/// @notice Coordinates successor activation, cut-off signalling, and ingress-freeze policy across replaceable protocol modules.
contract MigrationCoordinator is Owned {
    bytes32 public constant MODULE_TOKEN = keccak256("TOKEN");
    bytes32 public constant MODULE_PRIMARY_ISSUANCE = keccak256("PRIMARY_ISSUANCE");
    bytes32 public constant MODULE_REVENUE_DISTRIBUTOR = keccak256("REVENUE_DISTRIBUTOR");
    bytes32 public constant MODULE_BUYBACK_VAULT = keccak256("BUYBACK_VAULT");
    bytes32 public constant MODULE_SECONDARY_VENUE = keccak256("SECONDARY_VENUE");
    bytes32 public constant MODULE_MATCHING_ENGINE = keccak256("MATCHING_ENGINE");
    bytes32 public constant MODULE_EMERGENCY_CONTROLLER = keccak256("EMERGENCY_CONTROLLER");

    enum ModuleLifecycleState {
        UNREGISTERED,
        REGISTERED_STANDBY,
        ACTIVE,
        DEPRECATED_PRE_CUTOFF,
        DEPRECATED_POST_CUTOFF,
        FINALIZED_LEGACY
    }

    enum ModuleOperationMode {
        NOT_AVAILABLE,
        LIVE,
        UNWIND_ONLY,
        RECONCILIATION_ONLY,
        HISTORICAL_ONLY
    }

    struct ModuleRecord {
        bytes32 moduleType;
        bool registered;
        bool deprecated;
        address successor;
        uint256 cutOffTime;
        string migrationURI;
    }

    mapping(address => ModuleRecord) private _moduleRecords;
    mapping(address => bool) public migrationFinalized;
    mapping(address => string) private _migrationCompletionUris;
    mapping(bytes32 => address) public activeModuleByType;

    event ModuleRegistered(bytes32 indexed moduleType, address indexed module, bool setActive);
    event ActiveModuleUpdated(bytes32 indexed moduleType, address indexed previousModule, address indexed newModule);
    event ModuleDeprecated(
        address indexed module,
        bytes32 indexed moduleType,
        address indexed successor,
        uint256 cutOffTime,
        string migrationURI
    );
    event RevenueDistributorMigrationFreezeUpdated(address indexed module, bool depositsFrozen, bool claimsFrozen);
    event BuybackVaultMigrationFreezeUpdated(address indexed module, bool fundingFrozen, bool redemptionFrozen);
    event PrimaryIssuanceMigrationStatusUpdated(address indexed module, bool closed);
    event SecondaryVenueMigrationStatusUpdated(address indexed module, bool closed);
    event MatchingEngineMigrationStatusUpdated(address indexed module, bool closed);
    event ModuleMigrationFinalized(
        address indexed legacyModule,
        bytes32 indexed moduleType,
        address indexed successor,
        string completionURI
    );

    /// @notice Deploys the migration coordinator.
    /// @param initialOwner Owner with authority over module registration and migration policy.
    constructor(address initialOwner) Owned(initialOwner) {}

    /// @notice Registers a module and optionally marks it as the active implementation for its type.
    /// @param moduleType Module-type identifier.
    /// @param module Module address to register.
    /// @param setActive True to set the module as the active module for its type.
    function registerModule(bytes32 moduleType, address module, bool setActive) external onlyOwner {
        require(module != address(0), "module=0");

        ModuleRecord storage record = _moduleRecords[module];
        record.moduleType = moduleType;
        record.registered = true;

        emit ModuleRegistered(moduleType, module, setActive);

        if (setActive) {
            _setActiveModule(moduleType, module);
        }
    }

    /// @notice Updates the active module for a given module type.
    /// @param moduleType Module-type identifier.
    /// @param module Registered module to set active.
    function setActiveModule(bytes32 moduleType, address module) external onlyOwner {
        require(_moduleRecords[module].registered, "module not registered");
        require(_moduleRecords[module].moduleType == moduleType, "module type mismatch");
        _setActiveModule(moduleType, module);
    }

    /// @notice Marks a module as deprecated and records its successor and cut-off details.
    /// @param module Legacy module being deprecated.
    /// @param successor Successor module, or zero address if not yet assigned.
    /// @param cutOffTime Timestamp after which the legacy module should be treated as cut off.
    /// @param migrationURI URI to the migration notice or plan.
    function deprecateModule(address module, address successor, uint256 cutOffTime, string calldata migrationURI)
        external
        onlyOwner
    {
        ModuleRecord storage record = _moduleRecords[module];
        require(record.registered, "module not registered");
        require(cutOffTime > 0, "cutoff=0");

        if (successor != address(0)) {
            require(_moduleRecords[successor].registered, "successor not registered");
            require(_moduleRecords[successor].moduleType == record.moduleType, "successor type mismatch");
        }

        record.deprecated = true;
        record.successor = successor;
        record.cutOffTime = cutOffTime;
        record.migrationURI = migrationURI;

        emit ModuleDeprecated(module, record.moduleType, successor, cutOffTime, migrationURI);
    }

    function moduleState(address module)
        external
        view
        returns (
            bytes32 moduleType,
            bool registered,
            bool deprecated,
            address successor,
            uint256 cutOffTime,
            string memory migrationURI
        )
    {
        ModuleRecord storage record = _moduleRecords[module];
        return (
            record.moduleType,
            record.registered,
            record.deprecated,
            record.successor,
            record.cutOffTime,
            record.migrationURI
        );
    }

    function activeModuleState(bytes32 moduleType)
        external
        view
        returns (
            address activeModule,
            bool registered,
            bool deprecated,
            address successor,
            uint256 cutOffTime,
            string memory migrationURI
        )
    {
        activeModule = activeModuleByType[moduleType];
        ModuleRecord storage record = _moduleRecords[activeModule];
        return (
            activeModule,
            record.registered,
            record.deprecated,
            record.successor,
            record.cutOffTime,
            record.migrationURI
        );
    }

    function migrationCompletionState(address legacyModule)
        external
        view
        returns (bool finalized, string memory completionURI)
    {
        return (migrationFinalized[legacyModule], _migrationCompletionUris[legacyModule]);
    }

    /// @notice Returns the interpreted lifecycle state for a module address.
    /// @param module Module address to inspect.
    /// @return Lifecycle state of the module inside migration coordination.
    function moduleLifecycleState(address module) public view returns (ModuleLifecycleState) {
        ModuleRecord storage record = _moduleRecords[module];
        if (!record.registered) {
            return ModuleLifecycleState.UNREGISTERED;
        }
        if (migrationFinalized[module]) {
            return ModuleLifecycleState.FINALIZED_LEGACY;
        }
        if (record.deprecated) {
            if (record.cutOffTime != 0 && block.timestamp >= record.cutOffTime) {
                return ModuleLifecycleState.DEPRECATED_POST_CUTOFF;
            }
            return ModuleLifecycleState.DEPRECATED_PRE_CUTOFF;
        }
        if (activeModuleByType[record.moduleType] == module) {
            return ModuleLifecycleState.ACTIVE;
        }
        return ModuleLifecycleState.REGISTERED_STANDBY;
    }

    function moduleLifecycleFacts(address module)
        external
        view
        returns (
            bytes32 moduleType,
            ModuleLifecycleState lifecycleState,
            bool isActive,
            bool deprecated,
            bool cutOffReached,
            bool successorActive,
            bool finalized,
            address successor,
            uint256 cutOffTime,
            string memory migrationURI,
            string memory completionURI
        )
    {
        ModuleRecord storage record = _moduleRecords[module];
        moduleType = record.moduleType;
        lifecycleState = moduleLifecycleState(module);
        isActive = record.registered && activeModuleByType[record.moduleType] == module;
        deprecated = record.deprecated;
        successor = record.successor;
        cutOffTime = record.cutOffTime;
        cutOffReached = cutOffTime != 0 && block.timestamp >= cutOffTime;
        successorActive = successor != address(0) && activeModuleByType[record.moduleType] == successor;
        finalized = migrationFinalized[module];
        migrationURI = record.migrationURI;
        completionURI = _migrationCompletionUris[module];
    }

    /// @notice Returns the operational routing posture for a module under the current migration state.
    /// @param module Module address to inspect.
    function moduleOperationPolicy(address module)
        external
        view
        returns (
            bytes32 moduleType,
            ModuleLifecycleState lifecycleState,
            ModuleOperationMode operationMode,
            bool shouldRouteNewWritesHere,
            bool shouldRouteWritesToSuccessor,
            bool treatAsHistoricalOnly,
            bool contractAcceptsEconomicIngress,
            bool contractAllowsResidualUserExit,
            bool cutOffReached,
            bool successorActive,
            bool migrationGuardMismatch
        )
    {
        ModuleRecord storage record = _moduleRecords[module];
        moduleType = record.moduleType;
        lifecycleState = moduleLifecycleState(module);
        operationMode = _operationModeForLifecycle(lifecycleState);
        shouldRouteNewWritesHere = operationMode == ModuleOperationMode.LIVE;
        successorActive = record.successor != address(0) && activeModuleByType[record.moduleType] == record.successor;
        shouldRouteWritesToSuccessor =
            successorActive && operationMode != ModuleOperationMode.LIVE && operationMode != ModuleOperationMode.NOT_AVAILABLE;
        treatAsHistoricalOnly = operationMode == ModuleOperationMode.HISTORICAL_ONLY;
        cutOffReached = record.cutOffTime != 0 && block.timestamp >= record.cutOffTime;
        (contractAcceptsEconomicIngress, contractAllowsResidualUserExit) = _moduleCallSurface(module, record.moduleType);
        migrationGuardMismatch = _expectsIngressClosed(operationMode) && contractAcceptsEconomicIngress;
    }

    function setRevenueDistributorMigrationFreeze(address module, bool depositsFrozen, bool claimsFrozen)
        external
        onlyOwner
    {
        _requireRegisteredModuleType(module, MODULE_REVENUE_DISTRIBUTOR);
        IRevenueDistributorMigrationControl(module).setMigrationFreeze(depositsFrozen, claimsFrozen);
        emit RevenueDistributorMigrationFreezeUpdated(module, depositsFrozen, claimsFrozen);
    }

    function setBuybackVaultMigrationFreeze(address module, bool fundingFrozen, bool redemptionFrozen)
        external
        onlyOwner
    {
        _requireRegisteredModuleType(module, MODULE_BUYBACK_VAULT);
        IBuybackVaultMigrationControl(module).setMigrationFreeze(fundingFrozen, redemptionFrozen);
        emit BuybackVaultMigrationFreezeUpdated(module, fundingFrozen, redemptionFrozen);
    }

    function setPrimaryIssuanceMigrationStatus(address module, bool closed) external onlyOwner {
        _requireRegisteredModuleType(module, MODULE_PRIMARY_ISSUANCE);
        IPrimaryIssuancePoolMigrationControl(module).setMigrationSaleClosed(closed);
        emit PrimaryIssuanceMigrationStatusUpdated(module, closed);
    }

    function setSecondaryVenueMigrationStatus(address module, bool closed) external onlyOwner {
        _requireRegisteredModuleType(module, MODULE_SECONDARY_VENUE);
        ISecondaryTradingVenueMigrationControl(module).setMigrationMarketClosed(closed);
        emit SecondaryVenueMigrationStatusUpdated(module, closed);
    }

    function setMatchingEngineMigrationStatus(address module, bool closed) external onlyOwner {
        _requireRegisteredModuleType(module, MODULE_MATCHING_ENGINE);
        IMatchingEngineMigrationControl(module).setMigrationMarketClosed(closed);
        emit MatchingEngineMigrationStatusUpdated(module, closed);
    }

    /// @notice Finalises a legacy module migration after successor activation and ingress closure.
    /// @param legacyModule Deprecated module being finalized.
    /// @param completionURI URI to the migration completion or reconciliation artifact.
    function finalizeMigration(address legacyModule, string calldata completionURI) external onlyOwner {
        ModuleRecord storage record = _moduleRecords[legacyModule];
        require(record.registered, "module not registered");
        require(record.deprecated, "module not deprecated");
        require(record.successor != address(0), "successor not set");
        require(block.timestamp >= record.cutOffTime, "cutoff not reached");
        require(activeModuleByType[record.moduleType] == record.successor, "successor not active");
        require(!migrationFinalized[legacyModule], "migration finalized");

        // For module types that expose ingress state via a tracked interface, require
        // that the legacy module's economic ingress is actually closed before finalizing.
        // _moduleCallSurface returns (false, false) for types without ingress tracking
        // (e.g. TOKEN, EMERGENCY_CONTROLLER), so those pass this check unconditionally.
        (bool contractAcceptsEconomicIngress,) = _moduleCallSurface(legacyModule, record.moduleType);
        require(!contractAcceptsEconomicIngress, "legacy module ingress not closed");

        migrationFinalized[legacyModule] = true;
        _migrationCompletionUris[legacyModule] = completionURI;

        emit ModuleMigrationFinalized(legacyModule, record.moduleType, record.successor, completionURI);
    }

    function _setActiveModule(bytes32 moduleType, address module) internal {
        address previousModule = activeModuleByType[moduleType];
        activeModuleByType[moduleType] = module;
        emit ActiveModuleUpdated(moduleType, previousModule, module);
    }

    function _operationModeForLifecycle(ModuleLifecycleState lifecycleState) internal pure returns (ModuleOperationMode) {
        if (lifecycleState == ModuleLifecycleState.ACTIVE) {
            return ModuleOperationMode.LIVE;
        }
        if (lifecycleState == ModuleLifecycleState.DEPRECATED_PRE_CUTOFF) {
            return ModuleOperationMode.UNWIND_ONLY;
        }
        if (lifecycleState == ModuleLifecycleState.DEPRECATED_POST_CUTOFF) {
            return ModuleOperationMode.RECONCILIATION_ONLY;
        }
        if (lifecycleState == ModuleLifecycleState.FINALIZED_LEGACY) {
            return ModuleOperationMode.HISTORICAL_ONLY;
        }
        return ModuleOperationMode.NOT_AVAILABLE;
    }

    function _moduleCallSurface(address module, bytes32 moduleType)
        internal
        view
        returns (bool contractAcceptsEconomicIngress, bool contractAllowsResidualUserExit)
    {
        if (moduleType == MODULE_PRIMARY_ISSUANCE) {
            contractAcceptsEconomicIngress = !IPrimaryIssuancePoolMigrationState(module).saleClosed();
            return (contractAcceptsEconomicIngress, false);
        }
        if (moduleType == MODULE_REVENUE_DISTRIBUTOR) {
            contractAcceptsEconomicIngress = !IRevenueDistributorMigrationState(module).depositsFrozenForMigration();
            contractAllowsResidualUserExit = !IRevenueDistributorMigrationState(module).claimsFrozenForMigration();
            return (contractAcceptsEconomicIngress, contractAllowsResidualUserExit);
        }
        if (moduleType == MODULE_BUYBACK_VAULT) {
            contractAcceptsEconomicIngress = !IBuybackVaultMigrationState(module).fundingFrozenForMigration();
            contractAllowsResidualUserExit = !IBuybackVaultMigrationState(module).redemptionFrozenForMigration();
            return (contractAcceptsEconomicIngress, contractAllowsResidualUserExit);
        }
        if (moduleType == MODULE_SECONDARY_VENUE) {
            contractAcceptsEconomicIngress = !ISecondaryTradingVenueMigrationState(module).marketClosed();
            return (contractAcceptsEconomicIngress, true);
        }
        if (moduleType == MODULE_MATCHING_ENGINE) {
            contractAcceptsEconomicIngress = !IMatchingEngineMigrationState(module).marketClosed();
            return (contractAcceptsEconomicIngress, false);
        }
    }

    function _expectsIngressClosed(ModuleOperationMode operationMode) internal pure returns (bool) {
        return operationMode == ModuleOperationMode.UNWIND_ONLY || operationMode == ModuleOperationMode.RECONCILIATION_ONLY
            || operationMode == ModuleOperationMode.HISTORICAL_ONLY;
    }

    function _requireRegisteredModuleType(address module, bytes32 expectedType) internal view {
        ModuleRecord storage record = _moduleRecords[module];
        require(record.registered, "module not registered");
        require(record.moduleType == expectedType, "module type mismatch");
    }
}
