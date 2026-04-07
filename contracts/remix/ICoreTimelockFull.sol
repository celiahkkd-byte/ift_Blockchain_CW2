// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface ICoreTimelockFull is IRemixOwned {
    function MINIMUM_DELAY() external view returns (uint256);
    function OPERATION_GRACE_PERIOD() external view returns (uint256);
    function minDelay() external view returns (uint256);
    function ownerBypassDisabled() external view returns (bool);
    function operationTimestamps(bytes32 operationId) external view returns (uint256);
    function operationLabels(bytes32 operationId) external view returns (string memory);
    function proposers(address account) external view returns (bool);
    function executors(address account) external view returns (bool);
    function cancellers(address account) external view returns (bool);

    function hashOperation(address target, uint256 value, bytes calldata data, bytes32 salt)
        external
        pure
        returns (bytes32 operationId);
    function hashOperationBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        external
        pure
        returns (bytes32 operationId);
    function isOperationPending(bytes32 operationId) external view returns (bool);
    function isOperationReady(bytes32 operationId) external view returns (bool);
    function isOperationExpired(bytes32 operationId) external view returns (bool);
    function isOperationExecuted(bytes32 operationId) external view returns (bool);
    function operationState(bytes32 operationId) external view returns (IRemixSharedTypes.OperationState);
    function operationScheduleInfo(bytes32 operationId)
        external
        view
        returns (
            uint256 executeAfter,
            uint256 expiresAfter,
            IRemixSharedTypes.OperationState state_
        );
    function schedule(address target, uint256 value, bytes calldata data, bytes32 salt)
        external
        returns (bytes32 operationId);
    function scheduleBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        external
        returns (bytes32 operationId);
    function scheduleWithLabel(
        address target,
        uint256 value,
        bytes calldata data,
        bytes32 salt,
        string calldata label
    ) external returns (bytes32 operationId);
    function scheduleBatchWithLabel(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata data,
        bytes32 salt,
        string calldata label
    ) external returns (bytes32 operationId);
    function cancel(address target, uint256 value, bytes calldata data, bytes32 salt)
        external
        returns (bytes32 operationId);
    function cancelBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        external
        returns (bytes32 operationId);
    function execute(address target, uint256 value, bytes calldata data, bytes32 salt)
        external
        payable
        returns (bytes memory result);
    function executeBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        external
        payable
        returns (bytes[] memory results);
    function disableOwnerBypass() external;
    function updateDelay(uint256 newDelay) external;
    function setProposer(address account, bool enabled) external;
    function setExecutor(address account, bool enabled) external;
    function setCanceller(address account, bool enabled) external;
    function govUpdateProposer(address account, bool enabled) external;
    function govUpdateExecutor(address account, bool enabled) external;
    function govUpdateCanceller(address account, bool enabled) external;
}
