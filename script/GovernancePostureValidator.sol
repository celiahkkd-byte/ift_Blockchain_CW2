// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {GovernedBootstrapPlanner} from "./GovernedBootstrapPlanner.sol";

interface IOwnedModule {
    function owner() external view returns (address);
}

library GovernancePostureValidator {
    struct Expectations {
        address timelockOwner;
        uint256 minDelay;
        address proposer;
        address executor;
        address canceller;
        bool requireOwnerBypassDisabled;
    }

    function validate(
        GovernedBootstrapPlanner.SystemAddresses memory addresses,
        Expectations memory expectations
    ) internal view {
        require(addresses.timelock != address(0), "timelock=0");
        require(expectations.timelockOwner != address(0), "expected timelock owner=0");
        require(expectations.minDelay != 0, "expected min delay=0");
        require(expectations.proposer != address(0), "expected proposer=0");
        require(expectations.executor != address(0), "expected executor=0");
        require(expectations.canceller != address(0), "expected canceller=0");

        CoreTimelock timelock = CoreTimelock(payable(addresses.timelock));
        address timelockOwner = timelock.owner();

        require(timelockOwner == expectations.timelockOwner, "timelock owner mismatch");
        require(timelock.minDelay() == expectations.minDelay, "timelock delay mismatch");
        require(timelockOwner.code.length > 0, "timelock owner must be contract");
        require(timelock.proposers(expectations.proposer), "proposer role mismatch");
        require(timelock.executors(expectations.executor), "executor role mismatch");
        require(timelock.cancellers(expectations.canceller), "canceller role mismatch");

        if (expectations.requireOwnerBypassDisabled) {
            require(timelock.ownerBypassDisabled(), "owner bypass still enabled");
        }

        _requireOwnedByTimelock(addresses.roleManager, addresses.timelock, "role manager owner mismatch");
        _requireOwnedByTimelock(addresses.migrationCoordinator, addresses.timelock, "migration coordinator owner mismatch");
        _requireOwnedByTimelock(addresses.token, addresses.timelock, "token owner mismatch");
        _requireOwnedByTimelock(addresses.pool, addresses.timelock, "pool owner mismatch");
        _requireOwnedByTimelock(addresses.distributor, addresses.timelock, "distributor owner mismatch");
        _requireOwnedByTimelock(addresses.vault, addresses.timelock, "vault owner mismatch");
        _requireOwnedByTimelock(addresses.venueRegistry, addresses.timelock, "venue registry owner mismatch");
        _requireOwnedByTimelock(addresses.secondaryVenue, addresses.timelock, "secondary venue owner mismatch");
        _requireOwnedByTimelock(addresses.emergencyController, addresses.timelock, "emergency controller owner mismatch");
        _requireOwnedByTimelock(addresses.signedOrderBook, addresses.timelock, "order book owner mismatch");
        _requireOwnedByTimelock(addresses.marketRiskControls, addresses.timelock, "risk controls owner mismatch");
        _requireOwnedByTimelock(addresses.settlementRouter, addresses.timelock, "settlement router owner mismatch");
        _requireOwnedByTimelock(addresses.matchingEngine, addresses.timelock, "matching engine owner mismatch");
    }

    function _requireOwnedByTimelock(address module, address timelock, string memory errorMessage) private view {
        require(module != address(0), "module=0");
        require(IOwnedModule(module).owner() == timelock, errorMessage);
    }
}
