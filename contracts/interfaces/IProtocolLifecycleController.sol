// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IProtocolLifecycleController {
    function protocolState() external view returns (uint8 state);
}
