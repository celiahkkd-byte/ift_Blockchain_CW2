// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BootstrapConsistencyValidator} from "./BootstrapConsistencyValidator.sol";
import {GovernedBootstrapPlanner} from "./GovernedBootstrapPlanner.sol";
import {GovernedBootstrapScriptBase} from "./GovernedBootstrapScriptBase.sol";
import {GovernancePostureValidator} from "./GovernancePostureValidator.sol";

contract ValidateGovernedBootstrap is GovernedBootstrapScriptBase {
    event GovernedBootstrapValidated(
        address indexed timelock,
        address indexed token,
        address indexed distributor,
        address matchingEngine,
        address roleManager,
        address migrationCoordinator
    );

    function run() external {
        GovernedBootstrapPlanner.SystemAddresses memory addresses = _loadAddresses();
        GovernedBootstrapPlanner.BootstrapConfig memory bootstrapConfig = _loadConfig();

        GovernancePostureValidator.Expectations memory governanceExpectations;
        governanceExpectations.timelockOwner = VM.envAddress("TIMELOCK_OWNER");
        governanceExpectations.minDelay = VM.envUint("TIMELOCK_DELAY");
        governanceExpectations.proposer = VM.envAddress("TIMELOCK_PROPOSER");
        governanceExpectations.executor = VM.envAddress("TIMELOCK_EXECUTOR");
        governanceExpectations.canceller = VM.envAddress("TIMELOCK_CANCELLER");
        governanceExpectations.requireOwnerBypassDisabled = VM.envOr("EXPECT_OWNER_BYPASS_DISABLED", true);

        BootstrapConsistencyValidator.RuntimeExpectations memory runtimeExpectations;
        runtimeExpectations.tokenPolicyUri = VM.envString("POLICY_URI");
        runtimeExpectations.transferVenuePolicyUri = VM.envString("TRANSFER_VENUE_POLICY_URI");
        runtimeExpectations.transferRestrictionsEnabled = VM.envOr("EXPECT_TRANSFER_RESTRICTIONS_ENABLED", false);
        runtimeExpectations.investorEligibilityEnforced = VM.envOr("EXPECT_INVESTOR_ELIGIBILITY_ENFORCED", false);
        runtimeExpectations.maxProtocolFeeBps = VM.envOr("EXPECT_MAX_PROTOCOL_FEE_BPS", uint256(1_000));
        runtimeExpectations.feeRecipient = VM.envAddress("MATCHING_ENGINE_FEE_RECIPIENT");
        runtimeExpectations.requiredClaimReserveFloor = VM.envUint("REQUIRED_CLAIM_RESERVE_FLOOR");
        runtimeExpectations.requiredBuybackReserveFloor = VM.envUint("REQUIRED_BUYBACK_RESERVE_FLOOR");
        runtimeExpectations.minimumClaimReserveCoverageBps = VM.envUint("MIN_CLAIM_RESERVE_COVERAGE_BPS");
        runtimeExpectations.minimumBuybackReserveCoverageBps = VM.envUint("MIN_BUYBACK_RESERVE_COVERAGE_BPS");
        runtimeExpectations.maxReportingDefaults = VM.envUint("MAX_REPORTING_DEFAULTS");
        runtimeExpectations.distressCurePeriod = VM.envUint("DISTRESS_CURE_PERIOD");

        GovernancePostureValidator.validate(addresses, governanceExpectations);
        BootstrapConsistencyValidator.validate(addresses, bootstrapConfig, runtimeExpectations);

        emit GovernedBootstrapValidated(
            addresses.timelock,
            addresses.token,
            addresses.distributor,
            addresses.matchingEngine,
            addresses.roleManager,
            addresses.migrationCoordinator
        );
    }
}
