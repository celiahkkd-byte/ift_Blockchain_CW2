// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IRevenueDistributorHook {
    function handleTokenTransfer(address from, address to, uint256 amount) external;
}
