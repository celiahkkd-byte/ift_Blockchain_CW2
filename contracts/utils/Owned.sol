// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

abstract contract Owned {
    error OwnerZeroAddress();
    error PendingOwnerOnly();
    error OwnerOnly();

    address public owner;
    address public pendingOwner;

    event OwnershipTransferStarted(address indexed previousOwner, address indexed newOwner);
    event OwnershipTransferCancelled(address indexed owner, address indexed cancelledOwner);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    modifier onlyOwner() {
        _onlyOwner();
        _;
    }

    constructor(address initialOwner) {
        if (initialOwner == address(0)) revert OwnerZeroAddress();
        owner = initialOwner;
        emit OwnershipTransferred(address(0), initialOwner);
    }

    function transferOwnership(address newOwner) public onlyOwner {
        if (newOwner == address(0)) revert OwnerZeroAddress();
        pendingOwner = newOwner;
        emit OwnershipTransferStarted(owner, newOwner);
    }

    function cancelOwnershipTransfer() public onlyOwner {
        address cancelledOwner = pendingOwner;
        pendingOwner = address(0);
        emit OwnershipTransferCancelled(owner, cancelledOwner);
    }

    function acceptOwnership() public {
        if (msg.sender != pendingOwner) revert PendingOwnerOnly();

        address previousOwner = owner;
        owner = pendingOwner;
        pendingOwner = address(0);

        emit OwnershipTransferred(previousOwner, owner);
    }

    function _onlyOwner() internal view {
        if (msg.sender != owner) revert OwnerOnly();
    }
}
