// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IRevenueDistributorState {
    function isLiveOperationStarted() external view returns (bool);
}
