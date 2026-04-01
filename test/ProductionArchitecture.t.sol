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
import {SystemRoles} from "../contracts/utils/SystemRoles.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract ProductionArchitectureTest is SystemTestBase {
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

    CoreTimelock internal timelock;
    RoleManager internal centralRoleManager;
    MigrationCoordinator internal coordinator;
    uint256 private _saltNonce;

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

        _timelockExecute(address(token), abi.encodeWithSelector(token.setRoleManager.selector, address(centralRoleManager)));
        _timelockExecute(address(pool), abi.encodeWithSelector(pool.setRoleManager.selector, address(centralRoleManager)));
        _timelockExecute(
            address(distributor), abi.encodeWithSelector(distributor.setRoleManager.selector, address(centralRoleManager))
        );
        _timelockExecute(address(vault), abi.encodeWithSelector(vault.setRoleManager.selector, address(centralRoleManager)));
        _timelockExecute(
            address(secondaryVenue),
            abi.encodeWithSelector(secondaryVenue.setRoleManager.selector, address(centralRoleManager))
        );
        _timelockExecute(
            address(marketRiskControls),
            abi.encodeWithSelector(marketRiskControls.setRoleManager.selector, address(centralRoleManager))
        );
        _timelockExecute(
            address(marketMatchingEngine),
            abi.encodeWithSelector(marketMatchingEngine.setRoleManager.selector, address(centralRoleManager))
        );
        _timelockExecute(
            address(emergencyController),
            abi.encodeWithSelector(emergencyController.setRoleManager.selector, address(centralRoleManager))
        );

        _timelockExecute(
            address(pool), abi.encodeWithSelector(pool.setMigrationCoordinator.selector, address(coordinator))
        );
        _timelockExecute(
            address(distributor), abi.encodeWithSelector(distributor.setMigrationCoordinator.selector, address(coordinator))
        );
        _timelockExecute(
            address(vault), abi.encodeWithSelector(vault.setMigrationCoordinator.selector, address(coordinator))
        );
        _timelockExecute(
            address(secondaryVenue),
            abi.encodeWithSelector(secondaryVenue.setMigrationCoordinator.selector, address(coordinator))
        );
        _timelockExecute(
            address(marketMatchingEngine),
            abi.encodeWithSelector(marketMatchingEngine.setMigrationCoordinator.selector, address(coordinator))
        );

        _timelockExecute(
            address(token), abi.encodeWithSelector(token.setPauseGuardian.selector, address(emergencyController))
        );
        _timelockExecute(
            address(pool), abi.encodeWithSelector(pool.setEmergencyGuardian.selector, address(emergencyController))
        );
        _timelockExecute(
            address(distributor), abi.encodeWithSelector(distributor.setEmergencyGuardian.selector, address(emergencyController))
        );
        _timelockExecute(
            address(vault), abi.encodeWithSelector(vault.setEmergencyGuardian.selector, address(emergencyController))
        );
        _timelockExecute(
            address(secondaryVenue),
            abi.encodeWithSelector(secondaryVenue.setEmergencyGuardian.selector, address(emergencyController))
        );
        _timelockExecute(
            address(marketRiskControls),
            abi.encodeWithSelector(marketRiskControls.setEmergencyGuardian.selector, address(emergencyController))
        );
        _timelockExecute(
            address(marketMatchingEngine),
            abi.encodeWithSelector(marketMatchingEngine.setEmergencyGuardian.selector, address(emergencyController))
        );
        _timelockExecute(
            address(emergencyController),
            abi.encodeWithSelector(
                emergencyController.setAdvancedMarketStack.selector,
                address(marketMatchingEngine),
                address(marketRiskControls)
            )
        );
        _timelockExecute(
            address(marketOrderBook),
            abi.encodeWithSelector(marketOrderBook.setMatchingEngine.selector, address(marketMatchingEngine))
        );
        _timelockExecute(
            address(marketSettlementRouter),
            abi.encodeWithSelector(marketSettlementRouter.setMatchingEngine.selector, address(marketMatchingEngine))
        );
        _timelockExecute(address(marketMatchingEngine), abi.encodeWithSelector(marketMatchingEngine.setFeeModel.selector, 100, 50));

        _timelockExecute(
            address(token), abi.encodeWithSelector(token.proposeRevenueDistributor.selector, address(distributor))
        );
        _timelockExecute(address(distributor), abi.encodeWithSelector(distributor.acceptTokenBinding.selector));
        _timelockExecute(
            address(distributor), abi.encodeWithSelector(distributor.setVenueRegistryAdmin.selector, address(venueRegistry))
        );
        _timelockExecute(
            address(venueRegistry),
            abi.encodeWithSelector(
                venueRegistry.registerVenue.selector,
                address(secondaryVenue),
                TransferVenueRegistry.VenueKind.ORDERBOOK,
                true,
                true,
                address(stable),
                uint24(0),
                uint256(0),
                uint256(0),
                "ipfs://steam/venues/secondary-trading-venue.json"
            )
        );
        _timelockExecute(
            address(venueRegistry),
            abi.encodeWithSelector(
                venueRegistry.registerVenue.selector,
                address(marketMatchingEngine),
                TransferVenueRegistry.VenueKind.ORDERBOOK,
                true,
                false,
                address(stable),
                uint24(0),
                uint256(0),
                uint256(0),
                MARKET_POLICY_URI
            )
        );

        _grantRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, TREASURY, true);
        _grantRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(pool), true);
        _grantRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(secondaryVenue), true);
        _grantRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(vault), true);
        _grantRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(distributor), true);
        _grantRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(emergencyController), true);
        _grantRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, address(timelock), true);

        stable.mint(INVESTOR, 500_000 * 1e6);
        stable.mint(INVESTOR_TWO, 500_000 * 1e6);

        VM.prank(TREASURY);
        token.releaseTreasuryInventory(address(pool), SALE_INVENTORY, "Initial primary sale tranche");
    }

    function testGovernedAllowlistControlsPrimarySaleAndSecondaryTransfers() public {
        _grantRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, INVESTOR, true);
        _timelockExecute(address(pool), abi.encodeWithSelector(pool.setInvestorEligibilityEnforced.selector, true));
        _timelockExecute(address(token), abi.encodeWithSelector(token.setTransferRestrictionsEnabled.selector, true));

        _purchase(INVESTOR, 100_000 * 1e6);

        VM.prank(INVESTOR);
        (bool blockedTransferSuccess,) =
            address(token).call(abi.encodeWithSelector(token.transfer.selector, INVESTOR_TWO, 1_000 * 1e18));
        assertTrue(!blockedTransferSuccess, "transfer to non-eligible holder should fail");

        VM.startPrank(INVESTOR_TWO);
        stable.approve(address(pool), 10_000 * 1e6);
        (bool blockedPurchaseSuccess,) =
            address(pool).call(abi.encodeWithSelector(pool.purchase.selector, 10_000 * 1e6, INVESTOR_TWO));
        VM.stopPrank();
        assertTrue(!blockedPurchaseSuccess, "purchase for non-eligible investor should fail");

        _grantRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, INVESTOR_TWO, true);

        VM.prank(INVESTOR);
        assertTrue(token.transfer(INVESTOR_TWO, 1_000 * 1e18), "transfer to eligible holder should succeed");

        uint256 investorTwoBefore = token.balanceOf(INVESTOR_TWO);
        _purchase(INVESTOR_TWO, 10_000 * 1e6);
        assertTrue(token.balanceOf(INVESTOR_TWO) > investorTwoBefore, "eligible investor purchase should succeed");
    }

    function testGovernedTransferVenueRegistryExcludesEscrowedVenueInventory() public {
        _purchase(INVESTOR, 100_000 * 1e6);

        VM.startPrank(INVESTOR);
        token.approve(address(secondaryVenue), 40_000 * 1e18);
        secondaryVenue.createListing(40_000 * 1e18, 2_000_000, block.timestamp + 3 days, INVESTOR);
        VM.stopPrank();

        assertTrue(venueRegistry.isVenueTransferEnabled(address(secondaryVenue)), "registered venue should be active");
        assertEq(distributor.claimableSupply(), 60_000 * 1e18, "escrowed venue inventory should be excluded");
        assertEq(distributor.withdrawableRevenueOf(address(secondaryVenue)), 0, "excluded venue should not accrue claims");
    }

    function testHighRiskPrimarySaleParameterChangeMustGoThroughTimelock() public {
        (bool directUpdateSuccess,) = address(pool).call(
            abi.encodeWithSelector(pool.setPricePerToken.selector, TOKEN_PRICE + 250_000)
        );
        assertTrue(!directUpdateSuccess, "direct price update should fail");

        _timelockExecute(address(pool), abi.encodeWithSelector(pool.setPricePerToken.selector, TOKEN_PRICE + 250_000));
        assertEq(pool.pricePerToken(), TOKEN_PRICE + 250_000, "timelocked price update should succeed");
    }

    function testMigrationCoordinatorCanDeprecateAndFreezeRevenueModule() public {
        _grantRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, INVESTOR, true);
        _grantRole(SystemRoles.REVENUE_OPERATOR_ROLE, address(this), true);
        _timelockExecute(address(pool), abi.encodeWithSelector(pool.setInvestorEligibilityEnforced.selector, true));
        _timelockExecute(address(token), abi.encodeWithSelector(token.setTransferRestrictionsEnabled.selector, true));

        _purchase(INVESTOR, 100_000 * 1e6);
        stable.approve(address(distributor), 500 * 1e6);
        distributor.depositRevenue(500 * 1e6, "2027-M1", "Pre-migration deposit", REPORT_URI, keccak256("2027-m1"));

        RevenueDistributor successor =
            new RevenueDistributor(address(timelock), address(token), address(pool), address(stable), OPERATOR, TREASURY);

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector,
                coordinator.MODULE_REVENUE_DISTRIBUTOR(),
                address(distributor),
                true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector,
                coordinator.MODULE_REVENUE_DISTRIBUTOR(),
                address(successor),
                false
            )
        );

        uint256 cutOffTime = block.timestamp + 7 days;
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.deprecateModule.selector,
                address(distributor),
                address(successor),
                cutOffTime,
                "ipfs://steam/migration/distributor-v2.json"
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setRevenueDistributorMigrationFreeze.selector, address(distributor), true, true
            )
        );

        (, bool registered, bool deprecated, address successorAddress, uint256 recordedCutoff,) =
            coordinator.moduleState(address(distributor));
        assertTrue(registered, "old distributor should be registered");
        assertTrue(deprecated, "old distributor should be deprecated");
        assertEq(successorAddress, address(successor), "successor mismatch");
        assertEq(recordedCutoff, cutOffTime, "cutoff mismatch");

        stable.approve(address(distributor), 100 * 1e6);
        (bool depositSuccess,) = address(distributor).call(
            abi.encodeWithSelector(
                distributor.depositRevenue.selector, 100 * 1e6, "2027-M2", "Frozen deposit", REPORT_URI, REPORT_HASH
            )
        );
        assertTrue(!depositSuccess, "deposits should be frozen after migration cutoff");

        VM.prank(INVESTOR);
        (bool claimSuccess,) = address(distributor).call(abi.encodeWithSelector(distributor.claimRevenue.selector));
        assertTrue(!claimSuccess, "claims should be frozen after migration cutoff");
    }

    function testMigrationOperationPolicyFlagsIngressMismatchUntilLegacyPrimarySaleIsClosed() public {
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_PRIMARY_ISSUANCE(), address(pool), true
            )
        );

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.deprecateModule.selector,
                address(pool),
                address(0),
                block.timestamp + 3 days,
                "ipfs://steam/migration/primary-sale-v2.json"
            )
        );

        OperationPolicyView memory policy = _policy(address(pool));

        assertEq(policy.moduleType, coordinator.MODULE_PRIMARY_ISSUANCE(), "module type mismatch");
        assertEq(
            uint256(policy.lifecycleState),
            uint256(MigrationCoordinator.ModuleLifecycleState.DEPRECATED_PRE_CUTOFF),
            "legacy primary sale should be deprecated pre-cutoff"
        );
        assertEq(
            uint256(policy.operationMode),
            uint256(MigrationCoordinator.ModuleOperationMode.UNWIND_ONLY),
            "legacy primary sale should be unwind-only"
        );
        assertTrue(!policy.shouldRouteNewWritesHere, "legacy primary sale should not receive routed writes");
        assertTrue(!policy.shouldRouteWritesToSuccessor, "no successor should mean no successor routing yet");
        assertTrue(!policy.treatAsHistoricalOnly, "pre-cutoff primary sale is not historical only");
        assertTrue(policy.contractAcceptsEconomicIngress, "legacy primary sale still accepts ingress before close");
        assertTrue(!policy.contractAllowsResidualUserExit, "primary sale has no residual user-exit path");
        assertTrue(!policy.cutOffReached, "cutoff should not yet be reached");
        assertTrue(!policy.successorActive, "no successor should be active");
        assertTrue(policy.migrationGuardMismatch, "deprecated but open primary sale should be flagged");

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(coordinator.setPrimaryIssuanceMigrationStatus.selector, address(pool), true)
        );

        policy = _policy(address(pool));
        assertTrue(!policy.contractAllowsResidualUserExit, "primary sale exit policy should remain closed");
        assertTrue(!policy.migrationGuardMismatch, "closing legacy primary sale should clear mismatch");
    }

    function testDeprecatedLegacyVenueRejectsNewCallsAfterMigrationSwitchButSellerCanUnwind() public {
        uint256 listedAmount = 8_000 * 1e18;
        _purchase(INVESTOR, 100_000 * 1e6);

        VM.startPrank(INVESTOR);
        token.approve(address(secondaryVenue), listedAmount);
        uint256 listingId = secondaryVenue.createListing(listedAmount, 2_000_000, block.timestamp + 2 days, INVESTOR);
        VM.stopPrank();

        SecondaryTradingVenue successorVenue = new SecondaryTradingVenue(address(timelock), address(token), address(stable));

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenue), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_SECONDARY_VENUE(), address(successorVenue), false
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.deprecateModule.selector,
                address(secondaryVenue),
                address(successorVenue),
                block.timestamp + 5 days,
                "ipfs://steam/migration/secondary-venue-v2.json"
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setSecondaryVenueMigrationStatus.selector, address(secondaryVenue), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setActiveModule.selector, coordinator.MODULE_SECONDARY_VENUE(), address(successorVenue)
            )
        );

        VM.prank(INVESTOR);
        (bool createSuccess,) = address(secondaryVenue).call(
            abi.encodeWithSelector(
                secondaryVenue.createListing.selector, 1_000 * 1e18, 2_100_000, block.timestamp + 1 days, INVESTOR
            )
        );
        assertTrue(!createSuccess, "deprecated and closed legacy venue should reject new listings");

        VM.prank(INVESTOR_TWO);
        (bool purchaseSuccess,) = address(secondaryVenue).call(
            abi.encodeWithSelector(secondaryVenue.purchase.selector, listingId, 1_000 * 1e18, INVESTOR_TWO)
        );
        assertTrue(!purchaseSuccess, "deprecated and closed legacy venue should reject settlement attempts");

        uint256 investorBalanceBeforeCancel = token.balanceOf(INVESTOR);
        VM.prank(INVESTOR);
        secondaryVenue.cancelListing(listingId);

        assertEq(token.balanceOf(address(secondaryVenue)), 0, "legacy venue should unwind escrow on seller cancellation");
        assertEq(
            token.balanceOf(INVESTOR),
            investorBalanceBeforeCancel + listedAmount,
            "seller should recover escrowed inventory from deprecated venue"
        );
        assertEq(
            coordinator.activeModuleByType(coordinator.MODULE_SECONDARY_VENUE()),
            address(successorVenue),
            "successor venue should become the active module"
        );
    }

    function testMigrationOperationPolicyTracksLegacyVenueFromUnwindOnlyToHistoricalOnly() public {
        SecondaryTradingVenue successorVenue = new SecondaryTradingVenue(address(timelock), address(token), address(stable));

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenue), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_SECONDARY_VENUE(), address(successorVenue), false
            )
        );

        uint256 cutOffTime = block.timestamp + 4 days;
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.deprecateModule.selector,
                address(secondaryVenue),
                address(successorVenue),
                cutOffTime,
                "ipfs://steam/migration/secondary-venue-successor.json"
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setSecondaryVenueMigrationStatus.selector, address(secondaryVenue), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setActiveModule.selector, coordinator.MODULE_SECONDARY_VENUE(), address(successorVenue)
            )
        );

        OperationPolicyView memory policy = _policy(address(secondaryVenue));

        assertEq(policy.moduleType, coordinator.MODULE_SECONDARY_VENUE(), "legacy venue module type mismatch");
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
        assertTrue(!policy.shouldRouteNewWritesHere, "legacy venue should not receive new routed writes");
        assertTrue(policy.shouldRouteWritesToSuccessor, "legacy venue should direct writes to successor");
        assertTrue(!policy.treatAsHistoricalOnly, "legacy venue should not yet be historical only");
        assertTrue(!policy.contractAcceptsEconomicIngress, "closed legacy venue should reject new ingress");
        assertTrue(policy.contractAllowsResidualUserExit, "legacy venue should still expose unwind paths");
        assertTrue(!policy.cutOffReached, "cutoff should still be pending");
        assertTrue(policy.successorActive, "successor venue should be active");
        assertTrue(!policy.migrationGuardMismatch, "closed legacy venue should not report mismatch");

        VM.warp(cutOffTime);
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.finalizeMigration.selector,
                address(secondaryVenue),
                "ipfs://steam/migration/secondary-venue-finalized.json"
            )
        );

        policy = _policy(address(secondaryVenue));

        assertEq(
            uint256(policy.lifecycleState),
            uint256(MigrationCoordinator.ModuleLifecycleState.FINALIZED_LEGACY),
            "finalized venue should report finalized state"
        );
        assertEq(
            uint256(policy.operationMode),
            uint256(MigrationCoordinator.ModuleOperationMode.HISTORICAL_ONLY),
            "finalized venue should report historical-only mode"
        );
        assertTrue(!policy.shouldRouteNewWritesHere, "historical module should not accept direct routed writes");
        assertTrue(policy.shouldRouteWritesToSuccessor, "historical legacy venue should still direct writes to successor");
        assertTrue(policy.treatAsHistoricalOnly, "finalized venue should be historical only");
        assertTrue(!policy.contractAcceptsEconomicIngress, "historical legacy venue should reject ingress");
        assertTrue(policy.contractAllowsResidualUserExit, "legacy unwind visibility should remain intact");
        assertTrue(policy.cutOffReached, "cutoff should be reached at finalization");
        assertTrue(policy.successorActive, "successor should remain active");
        assertTrue(!policy.migrationGuardMismatch, "finalized closed legacy venue should not report mismatch");
    }

    function testBuybackMigrationFreezeBlocksLiveFundingAndRedemption() public {
        _grantRole(SystemRoles.BUYBACK_ADMIN_ROLE, address(this), true);
        _grantRole(SystemRoles.RESERVE_MANAGER_ROLE, address(this), true);

        uint256 purchasedAmount = _purchase(INVESTOR, 80_000 * 1e6);

        vault.setBuybackPricePerToken(1_500_000);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackPricePerTokenUpdate();

        vault.setMinimumBuybackNoticePeriod(1 days);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeMinimumBuybackNoticePeriodUpdate();

        vault.setBuybackWindow(block.timestamp + 2 days, block.timestamp + 4 days);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackWindowUpdate();

        vault.setBuybackActive(true);
        stable.approve(address(vault), 5_000 * 1e6);
        vault.fundBuybackReserve(5_000 * 1e6);

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_BUYBACK_VAULT(), address(vault), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.deprecateModule.selector,
                address(vault),
                address(0),
                block.timestamp + 5 days,
                "ipfs://steam/migration/buyback-v2.json"
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setBuybackVaultMigrationFreeze.selector, address(vault), true, true
            )
        );

        stable.approve(address(vault), 100 * 1e6);
        (bool fundSuccess,) =
            address(vault).call(abi.encodeWithSelector(vault.fundBuybackReserve.selector, 100 * 1e6));
        assertTrue(!fundSuccess, "migration freeze should block reserve funding");

        VM.warp(vault.buybackWindowStart() + 1);
        VM.startPrank(INVESTOR);
        token.approve(address(vault), purchasedAmount);
        (bool redeemSuccess,) =
            address(vault).call(abi.encodeWithSelector(vault.redeemToBuyback.selector, purchasedAmount / 4));
        VM.stopPrank();
        assertTrue(!redeemSuccess, "migration freeze should block redemption even during an open window");
    }

    function testEmergencyControllerAcceptsCentralEmergencyOperatorRole() public {
        _grantRole(SystemRoles.EMERGENCY_OPERATOR_ROLE, EMERGENCY_OPERATOR, true);

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateSettlementTokenIncidentPosture();

        assertTrue(pool.saleClosed(), "primary sale should close");
        assertTrue(distributor.paused(), "distributor should pause");
        assertTrue(vault.paused(), "buyback vault should pause");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should close");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should close");
        assertTrue(marketRiskControls.tradingHalted(), "risk controls should halt");
        assertTrue(!token.paused(), "token should remain transferable");
    }

    function testEmergencyOperatorCanFreezeButCannotReopenMarketsWithoutMarketAdminAuthority() public {
        address marketAdmin = address(0xA55E7);

        _grantRole(SystemRoles.EMERGENCY_OPERATOR_ROLE, EMERGENCY_OPERATOR, true);
        _grantRole(SystemRoles.MARKET_ADMIN_ROLE, marketAdmin, true);

        VM.prank(EMERGENCY_OPERATOR);
        emergencyController.activateSecondaryVenueIncidentPosture();

        VM.prank(EMERGENCY_OPERATOR);
        (bool reopenMarketSuccess,) = address(marketMatchingEngine).call(
            abi.encodeWithSelector(marketMatchingEngine.setMarketClosed.selector, false)
        );
        assertTrue(!reopenMarketSuccess, "emergency operator should not inherit market-admin reopen authority");

        VM.prank(EMERGENCY_OPERATOR);
        (bool unhaltTradingSuccess,) = address(marketRiskControls).call(
            abi.encodeWithSelector(marketRiskControls.setTradingHalted.selector, false)
        );
        assertTrue(!unhaltTradingSuccess, "emergency operator should not be able to resume trading directly");

        VM.prank(marketAdmin);
        marketMatchingEngine.setMarketClosed(false);
        VM.prank(marketAdmin);
        marketRiskControls.setTradingHalted(false);

        assertTrue(!marketMatchingEngine.marketClosed(), "market admin should reopen matching engine");
        assertTrue(!marketRiskControls.tradingHalted(), "market admin should resume signed-order trading");
    }

    function testMigrationCoordinatorCanCloseMatchingEngineDuringMarketMigration() public {
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_MATCHING_ENGINE(), address(marketMatchingEngine), true
            )
        );

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.deprecateModule.selector,
                address(marketMatchingEngine),
                address(0),
                block.timestamp + 5 days,
                "ipfs://steam/migration/matching-engine-v2.json"
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setMatchingEngineMigrationStatus.selector, address(marketMatchingEngine), true
            )
        );

        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should close under migration coordinator");
    }

    function testMigrationCoordinatorCloseLocksOutAdminReopenAcrossPrimaryAndSecondaryMarkets() public {
        address saleAdmin = address(0xA551);
        address marketAdmin = address(0xA552);

        _grantRole(SystemRoles.SALE_ADMIN_ROLE, saleAdmin, true);
        _grantRole(SystemRoles.MARKET_ADMIN_ROLE, marketAdmin, true);

        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_PRIMARY_ISSUANCE(), address(pool), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenue), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.registerModule.selector, coordinator.MODULE_MATCHING_ENGINE(), address(marketMatchingEngine), true
            )
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(coordinator.setPrimaryIssuanceMigrationStatus.selector, address(pool), true)
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(coordinator.setSecondaryVenueMigrationStatus.selector, address(secondaryVenue), true)
        );
        _timelockExecute(
            address(coordinator),
            abi.encodeWithSelector(
                coordinator.setMatchingEngineMigrationStatus.selector, address(marketMatchingEngine), true
            )
        );

        VM.prank(saleAdmin);
        (bool reopenSaleSuccess,) =
            address(pool).call(abi.encodeWithSelector(pool.setSaleClosed.selector, false));
        assertTrue(!reopenSaleSuccess, "sale admin should not reopen a migration-locked primary sale");

        VM.prank(marketAdmin);
        (bool reopenVenueSuccess,) =
            address(secondaryVenue).call(abi.encodeWithSelector(secondaryVenue.setMarketClosed.selector, false));
        assertTrue(!reopenVenueSuccess, "market admin should not reopen a migration-locked venue");

        VM.prank(marketAdmin);
        (bool reopenEngineSuccess,) =
            address(marketMatchingEngine).call(abi.encodeWithSelector(marketMatchingEngine.setMarketClosed.selector, false));
        assertTrue(!reopenEngineSuccess, "market admin should not reopen a migration-locked matching engine");

        assertTrue(pool.saleClosed(), "primary sale should remain closed");
        assertTrue(secondaryVenue.marketClosed(), "secondary venue should remain closed");
        assertTrue(marketMatchingEngine.marketClosed(), "matching engine should remain closed");
    }

    function _grantRole(bytes32 role, address account, bool enabled) internal {
        _timelockExecute(address(centralRoleManager), abi.encodeWithSelector(centralRoleManager.setRole.selector, role, account, enabled));
    }

    function _policy(address module) internal view returns (OperationPolicyView memory policy) {
        (bool success, bytes memory data) = address(coordinator).staticcall(
            abi.encodeWithSelector(coordinator.moduleOperationPolicy.selector, module)
        );
        require(success, "policy read failed");
        policy = abi.decode(data, (OperationPolicyView));
    }

    function _timelockExecute(address target, bytes memory data) internal returns (bytes memory result) {
        bytes32 salt = bytes32(++_saltNonce);
        timelock.schedule(target, 0, data, salt);
        VM.warp(block.timestamp + timelock.minDelay());
        result = timelock.execute(target, 0, data, salt);
    }
}
