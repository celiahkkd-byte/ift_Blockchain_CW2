// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";

interface IRoleManagerFull is IRemixOwned {
    function hasRole(bytes32 role, address account) external view returns (bool);
    function setRole(bytes32 role, address account, bool enabled) external;
    function setRoleBatch(bytes32 role, address[] calldata accounts, bool enabled) external;
}
