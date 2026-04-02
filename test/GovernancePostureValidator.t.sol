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
import {GovernancePostureValidator} from "../script/GovernancePostureValidator.sol";
import {GovernedBootstrapPlanner} from "../script/GovernedBootstrapPlanner.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract GovernancePostureValidatorTest is SystemTestBase {
    address internal constant EOA_TIMELOCK_OWNER = address(0xE0A1);

    MockStablecoin internal stablecoin;

    function testValidatorAcceptsGovernedContractOwnerAndModuleOwnership() public {
        GovernedBootstrapPlanner.SystemAddresses memory addresses;
        GovernancePostureValidator.Expectations memory expectations;

        _deployGovernedSystem(address(this), addresses, expectations);
        CoreTimelock(payable(addresses.timelock)).disableOwnerBypass();
        expectations.requireOwnerBypassDisabled = true;

        GovernancePostureValidator.validate(addresses, expectations);
    }

    function testValidatorRejectsEOATimelockOwner() public {
        GovernedBootstrapPlanner.SystemAddresses memory addresses;
        GovernancePostureValidator.Expectations memory expectations;

        _deployGovernedSystem(EOA_TIMELOCK_OWNER, addresses, expectations);

        (bool success,) = address(this).call(
            abi.encodeWithSelector(this._validateExternal.selector, addresses, expectations)
        );
        assertTrue(!success, "validator should reject EOA timelock owner");
    }

    function testValidatorRejectsTimelockDelayMismatch() public {
        GovernedBootstrapPlanner.SystemAddresses memory addresses;
        GovernancePostureValidator.Expectations memory expectations;

        _deployGovernedSystem(address(this), addresses, expectations);
        expectations.minDelay = MIN_TEST_GOVERNANCE_DELAY + 1;

        (bool success,) = address(this).call(
            abi.encodeWithSelector(this._validateExternal.selector, addresses, expectations)
        );
        assertTrue(!success, "validator should reject timelock delay mismatch");
    }

    function _validateExternal(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        GovernancePostureValidator.Expectations memory expectations
    ) external view {
        GovernancePostureValidator.validate(addresses, expectations);
    }

    function _deployGovernedSystem(
        address timelockOwner,
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        GovernancePostureValidator.Expectations memory expectations
    ) internal {
        stablecoin = new MockStablecoin("Mock USD", "mUSD", 6, address(this), STABLE_INITIAL_SUPPLY);

        addresses.timelock =
            address(new CoreTimelock(timelockOwner, MIN_TEST_GOVERNANCE_DELAY, address(this), address(this), address(this)));
        addresses.roleManager = address(new RoleManager(addresses.timelock));
        addresses.migrationCoordinator = address(new MigrationCoordinator(addresses.timelock));
        addresses.token = address(new SteamRevenueToken(
            addresses.timelock,
            TREASURY,
            INITIAL_SUPPLY,
            ASSET_REFERENCE,
            CONTRACT_URI,
            ASSET_DOCUMENT_URI,
            POLICY_URI
        ));
        addresses.pool =
            address(new PrimaryIssuancePool(addresses.timelock, addresses.token, address(stablecoin), address(this), TOKEN_PRICE));
        addresses.distributor = address(
            new RevenueDistributor(addresses.timelock, addresses.token, addresses.pool, address(stablecoin), OPERATOR, TREASURY)
        );
        addresses.vault = address(new BuybackVault(addresses.timelock, addresses.token, address(stablecoin)));
        addresses.venueRegistry = address(new TransferVenueRegistry(
            addresses.timelock,
            addresses.token,
            addresses.distributor,
            addresses.vault,
            address(stablecoin),
            TRANSFER_VENUE_POLICY_URI
        ));
        addresses.secondaryVenue = address(new SecondaryTradingVenue(addresses.timelock, addresses.token, address(stablecoin)));
        addresses.emergencyController = address(new SystemEmergencyController(
            addresses.timelock,
            addresses.token,
            addresses.pool,
            addresses.distributor,
            addresses.vault,
            addresses.secondaryVenue
        ));
        addresses.signedOrderBook = address(new SignedOrderBook(addresses.timelock));
        addresses.marketRiskControls = address(new MarketRiskControls(addresses.timelock, address(stablecoin), MARKET_POLICY_URI));
        addresses.settlementRouter = address(new SettlementRouter(addresses.timelock));
        addresses.matchingEngine = address(new MatchingEngine(
            addresses.timelock,
            addresses.signedOrderBook,
            addresses.settlementRouter,
            addresses.marketRiskControls,
            TREASURY
        ));

        expectations.timelockOwner = timelockOwner;
        expectations.minDelay = MIN_TEST_GOVERNANCE_DELAY;
        expectations.proposer = address(this);
        expectations.executor = address(this);
        expectations.canceller = address(this);
        expectations.requireOwnerBypassDisabled = false;
    }
}
