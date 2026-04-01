// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {GovernedBootstrapPlanner} from "./GovernedBootstrapPlanner.sol";
import {GovernedBootstrapScriptBase} from "./GovernedBootstrapScriptBase.sol";
import {GovernancePostureValidator} from "./GovernancePostureValidator.sol";

contract VerifyGovernancePosture is GovernedBootstrapScriptBase {
    event GovernancePostureVerified(
        address indexed timelock,
        address indexed timelockOwner,
        uint256 minDelay,
        address indexed proposer,
        address executor,
        address canceller,
        bool ownerBypassRequired
    );

    function run() external {
        GovernedBootstrapPlanner.SystemAddresses memory addresses = _loadAddresses();
        GovernancePostureValidator.Expectations memory expectations;
        expectations.timelockOwner = VM.envAddress("TIMELOCK_OWNER");
        expectations.minDelay = VM.envUint("TIMELOCK_DELAY");
        expectations.proposer = VM.envAddress("TIMELOCK_PROPOSER");
        expectations.executor = VM.envAddress("TIMELOCK_EXECUTOR");
        expectations.canceller = VM.envAddress("TIMELOCK_CANCELLER");
        expectations.requireOwnerBypassDisabled = VM.envOr("EXPECT_OWNER_BYPASS_DISABLED", true);

        GovernancePostureValidator.validate(addresses, expectations);

        emit GovernancePostureVerified(
            addresses.timelock,
            expectations.timelockOwner,
            expectations.minDelay,
            expectations.proposer,
            expectations.executor,
            expectations.canceller,
            expectations.requireOwnerBypassDisabled
        );
    }
}
