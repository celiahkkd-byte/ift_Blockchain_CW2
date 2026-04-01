// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

abstract contract TimelockedRecovery {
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
        require(newDelay >= MINIMUM_RECOVERY_DELAY, "delay too short");
        emit RecoveryDelayUpdated(recoveryDelay, newDelay);
        recoveryDelay = newDelay;
    }

    function _queueRecovery(address tokenAddress, address recipient, uint256 amount) internal {
        require(!_recoveryPending, "recovery pending");
        require(tokenAddress != address(0), "token=0");
        require(recipient != address(0), "recipient=0");
        require(amount > 0, "amount=0");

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
        require(_recoveryPending, "no recovery pending");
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
        require(_recoveryPending, "no recovery pending");
        RecoveryRequest memory request = _pendingRecovery;
        require(block.timestamp >= request.executeAfter, "recovery timelocked");

        delete _pendingRecovery;
        _recoveryPending = false;

        emit UnsupportedTokenRecovered(request.tokenAddress, request.recipient, request.amount);
        return (request.tokenAddress, request.recipient, request.amount);
    }
}
