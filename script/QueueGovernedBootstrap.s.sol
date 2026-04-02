// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {GovernedBootstrapPlanner} from "./GovernedBootstrapPlanner.sol";
import {GovernedBootstrapScriptBase} from "./GovernedBootstrapScriptBase.sol";

contract QueueGovernedBootstrap is GovernedBootstrapScriptBase {
    event GovernedBootstrapQueued(bytes32 indexed operationId, bytes32 indexed salt, uint256 operationCount, address timelock);

    function run() external {
        uint256 privateKey = VM.envUint("PRIVATE_KEY");
        GovernedBootstrapPlanner.SystemAddresses memory addresses = _loadAddresses();
        GovernedBootstrapPlanner.BootstrapConfig memory config = _loadConfig();
        bytes32 salt = _bootstrapSalt();

        (address[] memory targets, uint256[] memory values, bytes[] memory data) =
            GovernedBootstrapPlanner.buildBatch(addresses, config);

        VM.startBroadcast(privateKey);
        bytes32 operationId = CoreTimelock(payable(addresses.timelock)).scheduleBatch(targets, values, data, salt);
        VM.stopBroadcast();

        emit GovernedBootstrapQueued(operationId, salt, targets.length, addresses.timelock);
    }
}
