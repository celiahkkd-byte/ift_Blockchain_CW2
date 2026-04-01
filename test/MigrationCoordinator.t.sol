// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {TestBase} from "./utils/SystemTestBase.sol";

contract RevenueDistributorMigrationStub {
    bool public depositsFrozenForMigration;
    bool public claimsFrozenForMigration;

    function setMigrationFreeze(bool newDepositsFrozen, bool newClaimsFrozen) external {
        depositsFrozenForMigration = newDepositsFrozen;
        claimsFrozenForMigration = newClaimsFrozen;
    }
}

contract BuybackVaultMigrationStub {
    bool public fundingFrozenForMigration;
    bool public redemptionFrozenForMigration;

    function setMigrationFreeze(bool newFundingFrozen, bool newRedemptionFrozen) external {
        fundingFrozenForMigration = newFundingFrozen;
        redemptionFrozenForMigration = newRedemptionFrozen;
    }
}

contract PrimaryIssuanceMigrationStub {
    bool public saleClosed;
    bool public migrationSaleCloseLocked;

    function setMigrationSaleClosed(bool closed) external {
        saleClosed = closed;
        migrationSaleCloseLocked = closed;
    }

    function setSaleClosed(bool closed) external {
        saleClosed = closed;
    }
}

contract MarketMigrationStub {
    bool public marketClosed;
    bool public migrationMarketCloseLocked;

    function setMigrationMarketClosed(bool closed) external {
        marketClosed = closed;
        migrationMarketCloseLocked = closed;
    }

    function setMarketClosed(bool closed) external {
        marketClosed = closed;
    }
}

contract MigrationCoordinatorTest is TestBase {
    struct OperationPolicyView {
        bytes32 moduleType;
        MigrationCoordinator.ModuleLifecycleState lifecycleState;
        MigrationCoordinator.ModuleOperationMode operationMode;
        bool shouldRouteNewWritesHere;
        bool shouldRouteWritesToSuccessor;
        bool treatAsHistoricalOnly;
        bool contractAcceptsEconomicIngress;
        bool contractAllowsResidualUserExit;
        bool cutOffReached;
        bool successorActive;
        bool migrationGuardMismatch;
    }

    MigrationCoordinator internal coordinator;

    RevenueDistributorMigrationStub internal distributorModule;
    RevenueDistributorMigrationStub internal distributorSuccessor;
    BuybackVaultMigrationStub internal buybackModule;
    PrimaryIssuanceMigrationStub internal issuanceModule;
    MarketMigrationStub internal secondaryVenueModule;
    MarketMigrationStub internal secondaryVenueSuccessor;
    MarketMigrationStub internal matchingEngineModule;

    function setUp() public {
        coordinator = new MigrationCoordinator(address(this));
        distributorModule = new RevenueDistributorMigrationStub();
        distributorSuccessor = new RevenueDistributorMigrationStub();
        buybackModule = new BuybackVaultMigrationStub();
        issuanceModule = new PrimaryIssuanceMigrationStub();
        secondaryVenueModule = new MarketMigrationStub();
        secondaryVenueSuccessor = new MarketMigrationStub();
        matchingEngineModule = new MarketMigrationStub();
    }

    function testRegisterAndSwitchActiveModuleSource() public {
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorModule), true);
        assertEq(
            coordinator.activeModuleByType(coordinator.MODULE_REVENUE_DISTRIBUTOR()),
            address(distributorModule),
            "initial active module mismatch"
        );

        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorSuccessor), false);
        coordinator.setActiveModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorSuccessor));

        assertEq(
            coordinator.activeModuleByType(coordinator.MODULE_REVENUE_DISTRIBUTOR()),
            address(distributorSuccessor),
            "active module switch mismatch"
        );

        (address activeModule, bool registered, bool deprecated, address successor,,) =
            coordinator.activeModuleState(coordinator.MODULE_REVENUE_DISTRIBUTOR());
        assertEq(activeModule, address(distributorSuccessor), "active module state mismatch");
        assertTrue(registered, "active module should be registered");
        assertTrue(!deprecated, "successor should not be deprecated");
        assertEq(successor, address(0), "successor should be empty for active v2 module");
    }

    function testDeprecationRequiresMatchingSuccessorType() public {
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorModule), true);
        coordinator.registerModule(coordinator.MODULE_BUYBACK_VAULT(), address(buybackModule), false);

        (bool mismatchedSuccessorSuccess,) = address(coordinator).call(
            abi.encodeWithSelector(
                coordinator.deprecateModule.selector,
                address(distributorModule),
                address(buybackModule),
                block.timestamp + 7 days,
                "ipfs://steam/migration/invalid-successor.json"
            )
        );
        assertTrue(!mismatchedSuccessorSuccess, "mismatched successor type should fail");
    }

    function testFreezeControlsRequireRegisteredModuleTypeAndDriveAllSupportedPaths() public {
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorModule), true);
        coordinator.registerModule(coordinator.MODULE_BUYBACK_VAULT(), address(buybackModule), true);
        coordinator.registerModule(coordinator.MODULE_PRIMARY_ISSUANCE(), address(issuanceModule), true);
        coordinator.registerModule(coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenueModule), true);
        coordinator.registerModule(coordinator.MODULE_MATCHING_ENGINE(), address(matchingEngineModule), true);

        coordinator.setRevenueDistributorMigrationFreeze(address(distributorModule), true, true);
        coordinator.setBuybackVaultMigrationFreeze(address(buybackModule), true, true);
        coordinator.setPrimaryIssuanceMigrationStatus(address(issuanceModule), true);
        coordinator.setSecondaryVenueMigrationStatus(address(secondaryVenueModule), true);
        coordinator.setMatchingEngineMigrationStatus(address(matchingEngineModule), true);

        assertTrue(distributorModule.depositsFrozenForMigration(), "distributor deposits should freeze");
        assertTrue(distributorModule.claimsFrozenForMigration(), "distributor claims should freeze");
        assertTrue(buybackModule.fundingFrozenForMigration(), "buyback funding should freeze");
        assertTrue(buybackModule.redemptionFrozenForMigration(), "buyback redemption should freeze");
        assertTrue(issuanceModule.saleClosed(), "issuance should close");
        assertTrue(secondaryVenueModule.marketClosed(), "secondary venue should close");
        assertTrue(matchingEngineModule.marketClosed(), "matching engine should close");

        (bool wrongTypeFreezeSuccess,) = address(coordinator).call(
            abi.encodeWithSelector(
                coordinator.setMatchingEngineMigrationStatus.selector, address(secondaryVenueModule), true
            )
        );
        assertTrue(!wrongTypeFreezeSuccess, "wrong module type should fail");

        (bool unregisteredModuleSuccess,) = address(coordinator).call(
            abi.encodeWithSelector(
                coordinator.setPrimaryIssuanceMigrationStatus.selector, address(distributorSuccessor), true
            )
        );
        assertTrue(!unregisteredModuleSuccess, "unregistered module should fail");
    }

    function testMigrationFinalisationRequiresSuccessorActivationAndCutoff() public {
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorModule), true);
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorSuccessor), false);
        coordinator.deprecateModule(
            address(distributorModule), address(distributorSuccessor), block.timestamp + 3 days, "ipfs://steam/migration/v2.json"
        );

        (bool earlyFinalizeSuccess,) = address(coordinator).call(
            abi.encodeWithSelector(
                coordinator.finalizeMigration.selector,
                address(distributorModule),
                "ipfs://steam/migration/finalized-too-early.json"
            )
        );
        assertTrue(!earlyFinalizeSuccess, "migration should not finalize before successor activation and cutoff");

        coordinator.setActiveModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorSuccessor));
        VM.warp(block.timestamp + 3 days);

        // ingress still open — must fail even though successor is active and cutoff reached
        (bool openIngressFinalizeSuccess,) = address(coordinator).call(
            abi.encodeWithSelector(
                coordinator.finalizeMigration.selector,
                address(distributorModule),
                "ipfs://steam/migration/ingress-still-open.json"
            )
        );
        assertTrue(!openIngressFinalizeSuccess, "finalization should fail when legacy module ingress is open");

        coordinator.setRevenueDistributorMigrationFreeze(address(distributorModule), true, false);
        coordinator.finalizeMigration(address(distributorModule), "ipfs://steam/migration/finalized.json");

        (bool finalized, string memory completionURI) = coordinator.migrationCompletionState(address(distributorModule));
        assertTrue(finalized, "migration should finalize");
        assertEq(completionURI, "ipfs://steam/migration/finalized.json", "completion uri mismatch");
    }

    function testModuleLifecycleStateMachineAndFactsExposeCutoffSuccessorAndFinalisation() public {
        uint256 cutOffTime = block.timestamp + 5 days;

        assertEq(
            uint256(coordinator.moduleLifecycleState(address(0xBEEF))),
            uint256(MigrationCoordinator.ModuleLifecycleState.UNREGISTERED),
            "unknown module should be unregistered"
        );

        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorModule), true);
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorSuccessor), false);

        assertEq(
            uint256(coordinator.moduleLifecycleState(address(distributorModule))),
            uint256(MigrationCoordinator.ModuleLifecycleState.ACTIVE),
            "live module should report active"
        );
        assertEq(
            uint256(coordinator.moduleLifecycleState(address(distributorSuccessor))),
            uint256(MigrationCoordinator.ModuleLifecycleState.REGISTERED_STANDBY),
            "registered successor should start as standby"
        );

        coordinator.deprecateModule(
            address(distributorModule), address(distributorSuccessor), cutOffTime, "ipfs://steam/migration/legacy-v1.json"
        );

        (
            bytes32 moduleType,
            MigrationCoordinator.ModuleLifecycleState lifecycleState,
            bool isActive,
            bool deprecated,
            bool cutOffReached,
            bool successorActive,
            bool finalized,
            address successor,
            uint256 recordedCutOffTime,
            string memory migrationURI,
            string memory completionURI
        ) = coordinator.moduleLifecycleFacts(address(distributorModule));

        assertEq(moduleType, coordinator.MODULE_REVENUE_DISTRIBUTOR(), "legacy module type mismatch");
        assertEq(
            uint256(lifecycleState),
            uint256(MigrationCoordinator.ModuleLifecycleState.DEPRECATED_PRE_CUTOFF),
            "legacy module should report deprecated pre-cutoff"
        );
        assertTrue(isActive, "legacy module should stay active until successor switch");
        assertTrue(deprecated, "legacy module should be deprecated");
        assertTrue(!cutOffReached, "cutoff should not be reached yet");
        assertTrue(!successorActive, "successor should not yet be active");
        assertTrue(!finalized, "migration should not be finalized yet");
        assertEq(successor, address(distributorSuccessor), "legacy successor mismatch");
        assertEq(recordedCutOffTime, cutOffTime, "legacy cutoff mismatch");
        assertEq(migrationURI, "ipfs://steam/migration/legacy-v1.json", "migration uri mismatch");
        assertEq(completionURI, "", "completion uri should be empty before finalization");

        coordinator.setActiveModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorSuccessor));
        assertEq(
            uint256(coordinator.moduleLifecycleState(address(distributorSuccessor))),
            uint256(MigrationCoordinator.ModuleLifecycleState.ACTIVE),
            "successor should become active after cut-over"
        );

        (,, isActive,, cutOffReached, successorActive, finalized,,,,) =
            coordinator.moduleLifecycleFacts(address(distributorModule));
        assertTrue(!isActive, "legacy module should stop being active after successor switch");
        assertTrue(!cutOffReached, "cutoff should still be pending");
        assertTrue(successorActive, "successor should be active after cut-over");
        assertTrue(!finalized, "legacy module should still await finalization");

        VM.warp(cutOffTime);
        assertEq(
            uint256(coordinator.moduleLifecycleState(address(distributorModule))),
            uint256(MigrationCoordinator.ModuleLifecycleState.DEPRECATED_POST_CUTOFF),
            "legacy module should report post-cutoff state once cutoff passes"
        );

        coordinator.setRevenueDistributorMigrationFreeze(address(distributorModule), true, false);
        coordinator.finalizeMigration(address(distributorModule), "ipfs://steam/migration/reconciled-v1.json");
        assertEq(
            uint256(coordinator.moduleLifecycleState(address(distributorModule))),
            uint256(MigrationCoordinator.ModuleLifecycleState.FINALIZED_LEGACY),
            "legacy module should report finalized state after reconciliation"
        );

        (,,,,,,, successor,, migrationURI, completionURI) = coordinator.moduleLifecycleFacts(address(distributorModule));
        assertEq(successor, address(distributorSuccessor), "successor should stay recorded after finalization");
        assertEq(migrationURI, "ipfs://steam/migration/legacy-v1.json", "migration uri should remain stable");
        assertEq(
            completionURI,
            "ipfs://steam/migration/reconciled-v1.json",
            "completion uri should point to final reconciliation artifact"
        );
    }

    function testModuleOperationPolicyFlagsExpectedModeAndDetectsMissingIngressFreeze() public {
        uint256 cutOffTime = block.timestamp + 2 days;

        coordinator.registerModule(coordinator.MODULE_PRIMARY_ISSUANCE(), address(issuanceModule), true);
        coordinator.registerModule(coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenueModule), true);
        coordinator.registerModule(coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenueSuccessor), false);
        coordinator.registerModule(coordinator.MODULE_MATCHING_ENGINE(), address(matchingEngineModule), true);
        coordinator.registerModule(coordinator.MODULE_REVENUE_DISTRIBUTOR(), address(distributorModule), false);
        coordinator.registerModule(coordinator.MODULE_BUYBACK_VAULT(), address(buybackModule), false);

        OperationPolicyView memory policy = _policy(address(issuanceModule));

        assertEq(policy.moduleType, coordinator.MODULE_PRIMARY_ISSUANCE(), "primary issuance module type mismatch");
        assertEq(
            uint256(policy.lifecycleState), uint256(MigrationCoordinator.ModuleLifecycleState.ACTIVE), "active state expected"
        );
        assertEq(uint256(policy.operationMode), uint256(MigrationCoordinator.ModuleOperationMode.LIVE), "live mode expected");
        assertTrue(policy.shouldRouteNewWritesHere, "active module should accept routed writes");
        assertTrue(!policy.shouldRouteWritesToSuccessor, "active module should not route to successor");
        assertTrue(!policy.treatAsHistoricalOnly, "active module should not be historical");
        assertTrue(policy.contractAcceptsEconomicIngress, "active primary issuance should accept sale ingress");
        assertTrue(!policy.contractAllowsResidualUserExit, "primary issuance has no residual user exit path");
        assertTrue(!policy.cutOffReached, "cutoff should not be reached");
        assertTrue(!policy.successorActive, "successor should not be active");
        assertTrue(!policy.migrationGuardMismatch, "live module should not report migration mismatch");

        coordinator.deprecateModule(address(issuanceModule), address(0), cutOffTime, "ipfs://steam/migration/issuance-v2.json");
        policy = _policy(address(issuanceModule));
        assertEq(
            uint256(policy.lifecycleState),
            uint256(MigrationCoordinator.ModuleLifecycleState.DEPRECATED_PRE_CUTOFF),
            "deprecated pre-cutoff state expected"
        );
        assertEq(
            uint256(policy.operationMode),
            uint256(MigrationCoordinator.ModuleOperationMode.UNWIND_ONLY),
            "deprecated module should report unwind-only mode"
        );
        assertTrue(!policy.shouldRouteNewWritesHere, "deprecated module should stop taking routed writes");
        assertTrue(!policy.shouldRouteWritesToSuccessor, "no successor should mean no successor routing yet");
        assertTrue(!policy.treatAsHistoricalOnly, "pre-cutoff module is not historical only");
        assertTrue(policy.contractAcceptsEconomicIngress, "module still accepts ingress until freeze is applied");
        assertTrue(!policy.contractAllowsResidualUserExit, "primary issuance still has no unwind path");
        assertTrue(!policy.cutOffReached, "cutoff should still be pending");
        assertTrue(!policy.successorActive, "no successor should be active");
        assertTrue(policy.migrationGuardMismatch, "deprecated but unfrozen module should be flagged as misconfigured");

        coordinator.setPrimaryIssuanceMigrationStatus(address(issuanceModule), true);
        policy = _policy(address(issuanceModule));
        assertTrue(!policy.contractAllowsResidualUserExit, "primary issuance exit policy should stay unchanged");
        assertTrue(!policy.migrationGuardMismatch, "migration close should clear the ingress mismatch");

        coordinator.deprecateModule(
            address(secondaryVenueModule), address(secondaryVenueSuccessor), cutOffTime, "ipfs://steam/migration/venue-v2.json"
        );
        coordinator.setActiveModule(coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenueSuccessor));
        coordinator.setSecondaryVenueMigrationStatus(address(secondaryVenueModule), true);
        policy = _policy(address(secondaryVenueModule));

        assertEq(policy.moduleType, coordinator.MODULE_SECONDARY_VENUE(), "secondary venue module type mismatch");
        assertEq(
            uint256(policy.lifecycleState),
            uint256(MigrationCoordinator.ModuleLifecycleState.DEPRECATED_PRE_CUTOFF),
            "legacy venue should be deprecated pre-cutoff"
        );
        assertEq(
            uint256(policy.operationMode),
            uint256(MigrationCoordinator.ModuleOperationMode.UNWIND_ONLY),
            "legacy venue should be unwind-only before cutoff"
        );
        assertTrue(!policy.shouldRouteNewWritesHere, "legacy venue should stop receiving new routed writes");
        assertTrue(policy.shouldRouteWritesToSuccessor, "legacy venue should route writes to active successor");
        assertTrue(!policy.treatAsHistoricalOnly, "legacy venue is not historical before finalization");
        assertTrue(!policy.contractAcceptsEconomicIngress, "closed legacy venue should reject new ingress");
        assertTrue(policy.contractAllowsResidualUserExit, "legacy venue should still permit unwind paths");
        assertTrue(policy.successorActive, "successor venue should be active");
        assertTrue(!policy.migrationGuardMismatch, "closed legacy venue should not report ingress mismatch");

        VM.warp(cutOffTime);
        coordinator.finalizeMigration(address(secondaryVenueModule), "ipfs://steam/migration/venue-reconciled.json");
        policy = _policy(address(secondaryVenueModule));

        assertEq(
            uint256(policy.lifecycleState),
            uint256(MigrationCoordinator.ModuleLifecycleState.FINALIZED_LEGACY),
            "finalized legacy venue should report finalized state"
        );
        assertEq(
            uint256(policy.operationMode),
            uint256(MigrationCoordinator.ModuleOperationMode.HISTORICAL_ONLY),
            "finalized legacy venue should be historical only"
        );
        assertTrue(!policy.shouldRouteNewWritesHere, "historical module should not take new writes");
        assertTrue(policy.shouldRouteWritesToSuccessor, "historical legacy module should still direct writes to successor");
        assertTrue(policy.treatAsHistoricalOnly, "finalized module should be historical only");
        assertTrue(!policy.contractAcceptsEconomicIngress, "finalized legacy venue should still reject ingress");
        assertTrue(policy.contractAllowsResidualUserExit, "legacy unwind view remains visible for auditability");
        assertTrue(policy.cutOffReached, "cutoff should be reached by finalization");
        assertTrue(policy.successorActive, "successor should remain active");
        assertTrue(!policy.migrationGuardMismatch, "finalized closed legacy venue should not report mismatch");
    }

    function _policy(address module) internal view returns (OperationPolicyView memory policy) {
        (bool success, bytes memory data) = address(coordinator).staticcall(
            abi.encodeWithSelector(coordinator.moduleOperationPolicy.selector, module)
        );
        require(success, "policy read failed");
        policy = abi.decode(data, (OperationPolicyView));
    }
}
