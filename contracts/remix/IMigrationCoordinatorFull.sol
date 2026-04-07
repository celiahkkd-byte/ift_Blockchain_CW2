// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface IMigrationCoordinatorFull is IRemixOwned {
    function MODULE_TOKEN() external view returns (bytes32);
    function MODULE_PRIMARY_ISSUANCE() external view returns (bytes32);
    function MODULE_REVENUE_DISTRIBUTOR() external view returns (bytes32);
    function MODULE_BUYBACK_VAULT() external view returns (bytes32);
    function MODULE_SECONDARY_VENUE() external view returns (bytes32);
    function MODULE_MATCHING_ENGINE() external view returns (bytes32);
    function MODULE_EMERGENCY_CONTROLLER() external view returns (bytes32);
    function migrationFinalized(address module) external view returns (bool);
    function activeModuleByType(bytes32 moduleType) external view returns (address);

    function registerModule(bytes32 moduleType, address module, bool setActive) external;
    function setActiveModule(bytes32 moduleType, address module) external;
    function deprecateModule(address module, address successor, uint256 cutOffTime, string calldata migrationURI)
        external;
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
        );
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
        );
    function migrationCompletionState(address legacyModule)
        external
        view
        returns (bool finalized, string memory completionURI);
    function moduleLifecycleState(address module) external view returns (IRemixSharedTypes.ModuleLifecycleState);
    function moduleLifecycleFacts(address module)
        external
        view
        returns (
            bytes32 moduleType,
            IRemixSharedTypes.ModuleLifecycleState lifecycleState,
            bool isActive,
            bool deprecated,
            bool cutOffReached,
            bool successorActive,
            bool finalized,
            address successor,
            uint256 cutOffTime,
            string memory migrationURI,
            string memory completionURI
        );
    function moduleOperationPolicy(address module)
        external
        view
        returns (
            bytes32 moduleType,
            IRemixSharedTypes.ModuleLifecycleState lifecycleState,
            IRemixSharedTypes.ModuleOperationMode operationMode,
            bool shouldRouteNewWritesHere,
            bool shouldRouteWritesToSuccessor,
            bool treatAsHistoricalOnly,
            bool contractAcceptsEconomicIngress,
            bool contractAllowsResidualUserExit,
            bool cutOffReached,
            bool successorActive,
            bool migrationGuardMismatch
        );
    function setRevenueDistributorMigrationFreeze(address module, bool depositsFrozen, bool claimsFrozen) external;
    function setBuybackVaultMigrationFreeze(address module, bool fundingFrozen, bool redemptionFrozen) external;
    function setPrimaryIssuanceMigrationStatus(address module, bool closed) external;
    function setSecondaryVenueMigrationStatus(address module, bool closed) external;
    function setMatchingEngineMigrationStatus(address module, bool closed) external;
    function finalizeMigration(address legacyModule, string calldata completionURI) external;
}
