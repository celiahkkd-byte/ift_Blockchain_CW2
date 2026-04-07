// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Owned} from "./utils/Owned.sol";

/// @title Core Timelock
/// @notice Delayed governance executor for high-risk protocol changes.
/// @dev Proposal, execution, and cancellation roles can be separated from the owner once bootstrap is complete.
contract CoreTimelock is Owned {
    uint256 public constant MINIMUM_DELAY = 1 hours;
    uint256 public constant OPERATION_GRACE_PERIOD = 14 days;
    uint256 private constant _EXECUTED_TIMESTAMP = 1;

    uint256 public minDelay;
    bool public ownerBypassDisabled;

    enum OperationState {
        Unknown,
        Pending,
        Ready,
        Expired,
        Executed
    }

    mapping(bytes32 => uint256) public operationTimestamps;
    mapping(bytes32 => string) public operationLabels;
    mapping(address => bool) public proposers;
    mapping(address => bool) public executors;
    mapping(address => bool) public cancellers;

    event ProposerUpdated(address indexed account, bool enabled);
    event ExecutorUpdated(address indexed account, bool enabled);
    event CancellerUpdated(address indexed account, bool enabled);
    event OwnerBypassDisabled();
    event MinDelayUpdated(uint256 previousDelay, uint256 newDelay);
    event OperationScheduled(
        bytes32 indexed operationId,
        address indexed target,
        uint256 value,
        bytes data,
        bytes32 indexed salt,
        uint256 executeAfter
    );
    event OperationCancelled(bytes32 indexed operationId);
    event OperationExecuted(bytes32 indexed operationId, address indexed target, uint256 value, bytes data);
    event BatchOperationScheduled(bytes32 indexed operationId, uint256 operationCount, bytes32 indexed salt, uint256 executeAfter);
    event BatchOperationCancelled(bytes32 indexed operationId);
    event BatchOperationExecuted(bytes32 indexed operationId, uint256 operationCount);

    modifier onlyProposer() {
        _onlyProposer();
        _;
    }

    modifier onlyExecutor() {
        _onlyExecutor();
        _;
    }

    modifier onlyCanceller() {
        _onlyCanceller();
        _;
    }

    /// @notice Deploys the timelock and optionally seeds proposer, executor, and canceller roles.
    /// @param initialOwner Owner with authority over bootstrap role assignment.
    /// @param initialDelay Minimum execution delay for scheduled operations.
    /// @param initialProposer Optional proposer role to grant at deployment.
    /// @param initialExecutor Optional executor role to grant at deployment.
    /// @param initialCanceller Optional canceller role to grant at deployment.
    constructor(
        address initialOwner,
        uint256 initialDelay,
        address initialProposer,
        address initialExecutor,
        address initialCanceller
    ) Owned(initialOwner) {
        require(initialDelay >= MINIMUM_DELAY, "delay too short");
        minDelay = initialDelay;

        if (initialProposer != address(0)) {
            proposers[initialProposer] = true;
            emit ProposerUpdated(initialProposer, true);
        }

        if (initialExecutor != address(0)) {
            executors[initialExecutor] = true;
            emit ExecutorUpdated(initialExecutor, true);
        }

        if (initialCanceller != address(0)) {
            cancellers[initialCanceller] = true;
            emit CancellerUpdated(initialCanceller, true);
        }
    }

    receive() external payable {}

    /// @notice Hashes a single-call operation into its canonical identifier.
    /// @param target Target contract to call.
    /// @param value Native token value to send.
    /// @param data Calldata payload to execute.
    /// @param salt Salt that distinguishes otherwise identical operations.
    /// @return operationId Canonical identifier for the operation.
    function hashOperation(address target, uint256 value, bytes calldata data, bytes32 salt)
        public
        pure
        returns (bytes32 operationId)
    {
        operationId = keccak256(abi.encode(target, value, data, salt));
    }

    function hashOperationBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        public
        pure
        returns (bytes32 operationId)
    {
        operationId = keccak256(abi.encode(targets, values, data, salt));
    }

    function isOperationPending(bytes32 operationId) public view returns (bool) {
        uint256 executeAfter = operationTimestamps[operationId];
        return executeAfter > _EXECUTED_TIMESTAMP;
    }

    function isOperationReady(bytes32 operationId) public view returns (bool) {
        uint256 executeAfter = operationTimestamps[operationId];
        return executeAfter > _EXECUTED_TIMESTAMP && block.timestamp >= executeAfter && !isOperationExpired(operationId);
    }

    function isOperationExpired(bytes32 operationId) public view returns (bool) {
        uint256 executeAfter = operationTimestamps[operationId];
        return executeAfter > _EXECUTED_TIMESTAMP && block.timestamp > executeAfter + OPERATION_GRACE_PERIOD;
    }

    function isOperationExecuted(bytes32 operationId) public view returns (bool) {
        return operationTimestamps[operationId] == _EXECUTED_TIMESTAMP;
    }

    /// @notice Returns the interpreted lifecycle state of an operation identifier.
    /// @param operationId Operation identifier to inspect.
    /// @return Current lifecycle state of the operation.
    function operationState(bytes32 operationId) public view returns (OperationState) {
        uint256 ts = operationTimestamps[operationId];
        if (ts == 0) return OperationState.Unknown;
        if (ts == _EXECUTED_TIMESTAMP) return OperationState.Executed;
        if (block.timestamp > ts + OPERATION_GRACE_PERIOD) return OperationState.Expired;
        if (block.timestamp >= ts) return OperationState.Ready;
        return OperationState.Pending;
    }

    function operationScheduleInfo(bytes32 operationId)
        external
        view
        returns (uint256 executeAfter, uint256 expiresAfter, OperationState state_)
    {
        uint256 ts = operationTimestamps[operationId];
        executeAfter = ts > _EXECUTED_TIMESTAMP ? ts : 0;
        expiresAfter = executeAfter > 0 ? executeAfter + OPERATION_GRACE_PERIOD : 0;
        state_ = operationState(operationId);
    }

    /// @notice Schedules a single-call operation for later execution.
    /// @param target Target contract to call.
    /// @param value Native token value to send.
    /// @param data Calldata payload to execute.
    /// @param salt Salt that distinguishes otherwise identical operations.
    /// @return operationId Identifier of the scheduled operation.
    function schedule(address target, uint256 value, bytes calldata data, bytes32 salt)
        external
        onlyProposer
        returns (bytes32 operationId)
    {
        require(target != address(0), "target=0");
        operationId = hashOperation(target, value, data, salt);
        require(operationTimestamps[operationId] == 0, "operation scheduled");

        uint256 executeAfter = block.timestamp + minDelay;
        operationTimestamps[operationId] = executeAfter;

        emit OperationScheduled(operationId, target, value, data, salt, executeAfter);
    }

    function scheduleBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        external
        onlyProposer
        returns (bytes32 operationId)
    {
        _validateBatchInputs(targets, values, data);
        operationId = hashOperationBatch(targets, values, data, salt);
        require(operationTimestamps[operationId] == 0, "operation scheduled");

        uint256 executeAfter = block.timestamp + minDelay;
        operationTimestamps[operationId] = executeAfter;

        emit BatchOperationScheduled(operationId, targets.length, salt, executeAfter);
    }

    function scheduleWithLabel(
        address target,
        uint256 value,
        bytes calldata data,
        bytes32 salt,
        string calldata label
    ) external onlyProposer returns (bytes32 operationId) {
        require(target != address(0), "target=0");
        operationId = hashOperation(target, value, data, salt);
        require(operationTimestamps[operationId] == 0, "operation scheduled");

        uint256 executeAfter = block.timestamp + minDelay;
        operationTimestamps[operationId] = executeAfter;
        operationLabels[operationId] = label;

        emit OperationScheduled(operationId, target, value, data, salt, executeAfter);
    }

    function scheduleBatchWithLabel(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata data,
        bytes32 salt,
        string calldata label
    ) external onlyProposer returns (bytes32 operationId) {
        _validateBatchInputs(targets, values, data);
        operationId = hashOperationBatch(targets, values, data, salt);
        require(operationTimestamps[operationId] == 0, "operation scheduled");

        uint256 executeAfter = block.timestamp + minDelay;
        operationTimestamps[operationId] = executeAfter;
        operationLabels[operationId] = label;

        emit BatchOperationScheduled(operationId, targets.length, salt, executeAfter);
    }

    function cancel(address target, uint256 value, bytes calldata data, bytes32 salt)
        external
        onlyCanceller
        returns (bytes32 operationId)
    {
        operationId = hashOperation(target, value, data, salt);
        require(isOperationPending(operationId), "operation not pending");

        delete operationTimestamps[operationId];
        emit OperationCancelled(operationId);
    }

    function cancelBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        external
        onlyCanceller
        returns (bytes32 operationId)
    {
        _validateBatchInputs(targets, values, data);
        operationId = hashOperationBatch(targets, values, data, salt);
        require(isOperationPending(operationId), "operation not pending");

        delete operationTimestamps[operationId];
        emit BatchOperationCancelled(operationId);
    }

    /// @notice Executes a ready single-call operation.
    /// @param target Target contract to call.
    /// @param value Native token value to send.
    /// @param data Calldata payload to execute.
    /// @param salt Salt that distinguishes the operation.
    /// @return result Raw returndata from the executed call.
    function execute(address target, uint256 value, bytes calldata data, bytes32 salt)
        external
        payable
        onlyExecutor
        returns (bytes memory result)
    {
        bytes32 operationId = hashOperation(target, value, data, salt);
        require(operationTimestamps[operationId] > _EXECUTED_TIMESTAMP, "operation not ready");
        require(block.timestamp >= operationTimestamps[operationId], "operation not ready");
        require(!isOperationExpired(operationId), "operation expired");

        operationTimestamps[operationId] = _EXECUTED_TIMESTAMP;

        (bool success, bytes memory returndata) = target.call{value: value}(data);
        require(success, "operation failed");

        emit OperationExecuted(operationId, target, value, data);
        return returndata;
    }

    /// @notice Executes a ready batch operation.
    /// @param targets Target contracts to call.
    /// @param values Native token values to send with each call.
    /// @param data Calldata payloads to execute.
    /// @param salt Salt that distinguishes the batch.
    /// @return results Raw returndata for each executed call.
    function executeBatch(address[] calldata targets, uint256[] calldata values, bytes[] calldata data, bytes32 salt)
        external
        payable
        onlyExecutor
        returns (bytes[] memory results)
    {
        _validateBatchInputs(targets, values, data);

        bytes32 operationId = hashOperationBatch(targets, values, data, salt);
        require(operationTimestamps[operationId] > _EXECUTED_TIMESTAMP, "operation not ready");
        require(block.timestamp >= operationTimestamps[operationId], "operation not ready");
        require(!isOperationExpired(operationId), "operation expired");

        operationTimestamps[operationId] = _EXECUTED_TIMESTAMP;
        results = new bytes[](targets.length);

        for (uint256 i = 0; i < targets.length; ++i) {
            (bool success, bytes memory returndata) = targets[i].call{value: values[i]}(data[i]);
            require(success, "operation failed");
            results[i] = returndata;
        }

        emit BatchOperationExecuted(operationId, targets.length);
    }

    /// @notice Permanently disables the owner's direct proposer, executor, and canceller bypass.
    function disableOwnerBypass() external onlyOwner {
        require(!ownerBypassDisabled, "owner bypass disabled");
        ownerBypassDisabled = true;
        emit OwnerBypassDisabled();
    }

    /// @notice Updates the minimum governance delay through a timelocked self-call.
    /// @param newDelay New minimum delay in seconds.
    function updateDelay(uint256 newDelay) external {
        require(msg.sender == address(this), "timelock only");
        require(newDelay >= MINIMUM_DELAY, "delay too short");
        emit MinDelayUpdated(minDelay, newDelay);
        minDelay = newDelay;
    }

    function setProposer(address account, bool enabled) external onlyOwner {
        require(account != address(0), "account=0");
        proposers[account] = enabled;
        emit ProposerUpdated(account, enabled);
    }

    function setExecutor(address account, bool enabled) external onlyOwner {
        require(account != address(0), "account=0");
        executors[account] = enabled;
        emit ExecutorUpdated(account, enabled);
    }

    function setCanceller(address account, bool enabled) external onlyOwner {
        require(account != address(0), "account=0");
        cancellers[account] = enabled;
        emit CancellerUpdated(account, enabled);
    }

    function govUpdateProposer(address account, bool enabled) external {
        require(msg.sender == address(this), "timelock only");
        require(account != address(0), "account=0");
        proposers[account] = enabled;
        emit ProposerUpdated(account, enabled);
    }

    function govUpdateExecutor(address account, bool enabled) external {
        require(msg.sender == address(this), "timelock only");
        require(account != address(0), "account=0");
        executors[account] = enabled;
        emit ExecutorUpdated(account, enabled);
    }

    function govUpdateCanceller(address account, bool enabled) external {
        require(msg.sender == address(this), "timelock only");
        require(account != address(0), "account=0");
        cancellers[account] = enabled;
        emit CancellerUpdated(account, enabled);
    }

    function _onlyProposer() internal view {
        require(proposers[msg.sender] || (!_ownerBypassDisabled() && msg.sender == owner), "proposer only");
    }

    function _onlyExecutor() internal view {
        require(executors[msg.sender] || (!_ownerBypassDisabled() && msg.sender == owner), "executor only");
    }

    function _onlyCanceller() internal view {
        require(cancellers[msg.sender] || (!_ownerBypassDisabled() && msg.sender == owner), "canceller only");
    }

    function _validateBatchInputs(address[] calldata targets, uint256[] calldata values, bytes[] calldata data) internal pure {
        require(targets.length > 0, "empty batch");
        require(targets.length == values.length && targets.length == data.length, "length mismatch");

        for (uint256 i = 0; i < targets.length; ++i) {
            require(targets[i] != address(0), "target=0");
        }
    }

    function _ownerBypassDisabled() internal view returns (bool) {
        return ownerBypassDisabled;
    }
}
