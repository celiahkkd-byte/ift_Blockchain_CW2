// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

abstract contract TimelockedGovernance {
    error GovernanceDelayTooShort();
    error UpdateAlreadyPending();
    error NoPendingUpdate();
    error GovernanceDelayActive();

    uint256 public constant MINIMUM_GOVERNANCE_DELAY = 1 hours;

    struct PendingUintUpdate {
        uint256 value;
        uint256 executeAfter;
        bool pending;
    }

    struct PendingAddressUpdate {
        address value;
        uint256 executeAfter;
        bool pending;
    }

    struct PendingWindowUpdate {
        uint256 startValue;
        uint256 endValue;
        uint256 executeAfter;
        bool pending;
    }

    uint256 public governanceDelay;

    event GovernanceDelayUpdated(uint256 previousDelay, uint256 newDelay);
    event UintUpdateQueued(bytes32 indexed updateType, uint256 value, uint256 executeAfter);
    event UintUpdateCancelled(bytes32 indexed updateType);
    event UintUpdateExecuted(bytes32 indexed updateType, uint256 value);
    event AddressUpdateQueued(bytes32 indexed updateType, address indexed value, uint256 executeAfter);
    event AddressUpdateCancelled(bytes32 indexed updateType);
    event AddressUpdateExecuted(bytes32 indexed updateType, address indexed value);
    event WindowUpdateQueued(bytes32 indexed updateType, uint256 startValue, uint256 endValue, uint256 executeAfter);
    event WindowUpdateCancelled(bytes32 indexed updateType);
    event WindowUpdateExecuted(bytes32 indexed updateType, uint256 startValue, uint256 endValue);

    function _initializeGovernanceDelay(uint256 initialDelay) internal {
        governanceDelay = initialDelay;
    }

    function _setGovernanceDelay(uint256 newDelay) internal {
        if (newDelay < MINIMUM_GOVERNANCE_DELAY) revert GovernanceDelayTooShort();
        emit GovernanceDelayUpdated(governanceDelay, newDelay);
        governanceDelay = newDelay;
    }

    function _queueUintUpdate(PendingUintUpdate storage pendingUpdate, bytes32 updateType, uint256 newValue)
        internal
        returns (uint256 executeAfter)
    {
        if (pendingUpdate.pending) revert UpdateAlreadyPending();
        executeAfter = block.timestamp + governanceDelay;
        pendingUpdate.value = newValue;
        pendingUpdate.executeAfter = executeAfter;
        pendingUpdate.pending = true;
        emit UintUpdateQueued(updateType, newValue, executeAfter);
    }

    function _cancelUintUpdate(PendingUintUpdate storage pendingUpdate, bytes32 updateType) internal {
        if (!pendingUpdate.pending) revert NoPendingUpdate();
        pendingUpdate.value = 0;
        pendingUpdate.executeAfter = 0;
        pendingUpdate.pending = false;
        emit UintUpdateCancelled(updateType);
    }

    function _consumeUintUpdate(PendingUintUpdate storage pendingUpdate, bytes32 updateType)
        internal
        returns (uint256 value)
    {
        if (!pendingUpdate.pending) revert NoPendingUpdate();
        if (block.timestamp < pendingUpdate.executeAfter) revert GovernanceDelayActive();
        value = pendingUpdate.value;
        pendingUpdate.value = 0;
        pendingUpdate.executeAfter = 0;
        pendingUpdate.pending = false;
        emit UintUpdateExecuted(updateType, value);
    }

    function _queueAddressUpdate(PendingAddressUpdate storage pendingUpdate, bytes32 updateType, address newValue)
        internal
        returns (uint256 executeAfter)
    {
        if (pendingUpdate.pending) revert UpdateAlreadyPending();
        executeAfter = block.timestamp + governanceDelay;
        pendingUpdate.value = newValue;
        pendingUpdate.executeAfter = executeAfter;
        pendingUpdate.pending = true;
        emit AddressUpdateQueued(updateType, newValue, executeAfter);
    }

    function _cancelAddressUpdate(PendingAddressUpdate storage pendingUpdate, bytes32 updateType) internal {
        if (!pendingUpdate.pending) revert NoPendingUpdate();
        pendingUpdate.value = address(0);
        pendingUpdate.executeAfter = 0;
        pendingUpdate.pending = false;
        emit AddressUpdateCancelled(updateType);
    }

    function _consumeAddressUpdate(PendingAddressUpdate storage pendingUpdate, bytes32 updateType)
        internal
        returns (address value)
    {
        if (!pendingUpdate.pending) revert NoPendingUpdate();
        if (block.timestamp < pendingUpdate.executeAfter) revert GovernanceDelayActive();
        value = pendingUpdate.value;
        pendingUpdate.value = address(0);
        pendingUpdate.executeAfter = 0;
        pendingUpdate.pending = false;
        emit AddressUpdateExecuted(updateType, value);
    }

    function _queueWindowUpdate(
        PendingWindowUpdate storage pendingUpdate,
        bytes32 updateType,
        uint256 newStartValue,
        uint256 newEndValue
    ) internal returns (uint256 executeAfter) {
        if (pendingUpdate.pending) revert UpdateAlreadyPending();
        executeAfter = block.timestamp + governanceDelay;
        pendingUpdate.startValue = newStartValue;
        pendingUpdate.endValue = newEndValue;
        pendingUpdate.executeAfter = executeAfter;
        pendingUpdate.pending = true;
        emit WindowUpdateQueued(updateType, newStartValue, newEndValue, executeAfter);
    }

    function _cancelWindowUpdate(PendingWindowUpdate storage pendingUpdate, bytes32 updateType) internal {
        if (!pendingUpdate.pending) revert NoPendingUpdate();
        pendingUpdate.startValue = 0;
        pendingUpdate.endValue = 0;
        pendingUpdate.executeAfter = 0;
        pendingUpdate.pending = false;
        emit WindowUpdateCancelled(updateType);
    }

    function _consumeWindowUpdate(PendingWindowUpdate storage pendingUpdate, bytes32 updateType)
        internal
        returns (uint256 startValue, uint256 endValue)
    {
        if (!pendingUpdate.pending) revert NoPendingUpdate();
        if (block.timestamp < pendingUpdate.executeAfter) revert GovernanceDelayActive();
        startValue = pendingUpdate.startValue;
        endValue = pendingUpdate.endValue;
        pendingUpdate.startValue = 0;
        pendingUpdate.endValue = 0;
        pendingUpdate.executeAfter = 0;
        pendingUpdate.pending = false;
        emit WindowUpdateExecuted(updateType, startValue, endValue);
    }
}
