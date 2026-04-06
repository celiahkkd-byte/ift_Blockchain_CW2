// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

abstract contract TimelockedRecovery {
    error RecoveryDelayTooShort();
    error RecoveryAlreadyPending();
    error RecoveryNotPending();
    error RecoveryStillTimelocked();
    error RecoveryTokenZeroAddress();
    error RecoveryRecipientZeroAddress();
    error RecoveryAmountZero();

    uint256 public constant MINIMUM_RECOVERY_DELAY = 1 days;
    uint256 public constant DEFAULT_RECOVERY_DELAY = 3 days;

    struct RecoveryRequest {
        address tokenAddress;
        address recipient;
        uint256 amount;
        uint256 executeAfter;
    }

    uint256 public recoveryDelay = DEFAULT_RECOVERY_DELAY;

    RecoveryRequest private _pendingRecovery;
    bool private _recoveryPending;

    event RecoveryDelayUpdated(uint256 previousDelay, uint256 newDelay);
    event UnsupportedTokenRecoveryQueued(
        address indexed token,
        address indexed recipient,
        uint256 amount,
        uint256 executeAfter
    );
    event UnsupportedTokenRecoveryCancelled(
        address indexed token,
        address indexed recipient,
        uint256 amount,
        uint256 executeAfter
    );
    event UnsupportedTokenRecovered(address indexed token, address indexed recipient, uint256 amount);

    function recoveryRequest()
        public
        view
        returns (address tokenAddress, address recipient, uint256 amount, uint256 executeAfter, bool pending)
    {
        RecoveryRequest memory request = _pendingRecovery;
        return (
            request.tokenAddress,
            request.recipient,
            request.amount,
            request.executeAfter,
            _recoveryPending
        );
    }

    function _setRecoveryDelay(uint256 newDelay) internal {
        if (newDelay < MINIMUM_RECOVERY_DELAY) revert RecoveryDelayTooShort();
        emit RecoveryDelayUpdated(recoveryDelay, newDelay);
        recoveryDelay = newDelay;
    }

    function _queueRecovery(address tokenAddress, address recipient, uint256 amount) internal {
        if (_recoveryPending) revert RecoveryAlreadyPending();
        if (tokenAddress == address(0)) revert RecoveryTokenZeroAddress();
        if (recipient == address(0)) revert RecoveryRecipientZeroAddress();
        if (amount == 0) revert RecoveryAmountZero();

        uint256 executeAfter = block.timestamp + recoveryDelay;
        _pendingRecovery = RecoveryRequest({
            tokenAddress: tokenAddress,
            recipient: recipient,
            amount: amount,
            executeAfter: executeAfter
        });
        _recoveryPending = true;

        emit UnsupportedTokenRecoveryQueued(tokenAddress, recipient, amount, executeAfter);
    }

    function _cancelRecovery() internal {
        if (!_recoveryPending) revert RecoveryNotPending();
        RecoveryRequest memory request = _pendingRecovery;
        delete _pendingRecovery;
        _recoveryPending = false;

        emit UnsupportedTokenRecoveryCancelled(
            request.tokenAddress,
            request.recipient,
            request.amount,
            request.executeAfter
        );
    }

    function _consumeRecovery() internal returns (address tokenAddress, address recipient, uint256 amount) {
        if (!_recoveryPending) revert RecoveryNotPending();
        RecoveryRequest memory request = _pendingRecovery;
        if (block.timestamp < request.executeAfter) revert RecoveryStillTimelocked();

        delete _pendingRecovery;
        _recoveryPending = false;

        emit UnsupportedTokenRecovered(request.tokenAddress, request.recipient, request.amount);
        return (request.tokenAddress, request.recipient, request.amount);
    }
}
