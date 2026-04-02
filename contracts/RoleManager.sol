// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Owned} from "./utils/Owned.sol";

contract RoleManager is Owned {
    mapping(bytes32 => mapping(address => bool)) private _roles;

    event RoleUpdated(bytes32 indexed role, address indexed account, bool enabled);

    constructor(address initialOwner) Owned(initialOwner) {}

    function hasRole(bytes32 role, address account) external view returns (bool) {
        return _roles[role][account];
    }

    function setRole(bytes32 role, address account, bool enabled) external onlyOwner {
        require(account != address(0), "account=0");
        _roles[role][account] = enabled;
        emit RoleUpdated(role, account, enabled);
    }

    function setRoleBatch(bytes32 role, address[] calldata accounts, bool enabled) external onlyOwner {
        for (uint256 i = 0; i < accounts.length; ++i) {
            address account = accounts[i];
            require(account != address(0), "account=0");
            _roles[role][account] = enabled;
            emit RoleUpdated(role, account, enabled);
        }
    }
}
