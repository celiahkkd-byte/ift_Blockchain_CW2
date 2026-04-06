// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Owned} from "./utils/Owned.sol";

/// @title Role Manager
/// @notice Central role registry for operational, compliance, guardian, and allowlist roles across the protocol.
contract RoleManager is Owned {
    mapping(bytes32 => mapping(address => bool)) private _roles;

    event RoleUpdated(bytes32 indexed role, address indexed account, bool enabled);

    /// @notice Deploys the central role registry.
    /// @param initialOwner Owner with authority over role assignment.
    constructor(address initialOwner) Owned(initialOwner) {}

    /// @notice Returns whether an account currently holds a role.
    /// @param role Role identifier to inspect.
    /// @param account Account whose membership is being queried.
    /// @return True when `account` currently holds `role`.
    function hasRole(bytes32 role, address account) external view returns (bool) {
        return _roles[role][account];
    }

    /// @notice Grants or revokes a role for one account.
    /// @param role Role identifier to update.
    /// @param account Account whose membership is being updated.
    /// @param enabled True to grant the role, false to revoke it.
    function setRole(bytes32 role, address account, bool enabled) external onlyOwner {
        require(account != address(0), "account=0");
        _roles[role][account] = enabled;
        emit RoleUpdated(role, account, enabled);
    }

    /// @notice Grants or revokes a role for a batch of accounts.
    /// @param role Role identifier to update.
    /// @param accounts Accounts whose membership is being updated.
    /// @param enabled True to grant the role, false to revoke it.
    function setRoleBatch(bytes32 role, address[] calldata accounts, bool enabled) external onlyOwner {
        for (uint256 i = 0; i < accounts.length; ++i) {
            address account = accounts[i];
            require(account != address(0), "account=0");
            _roles[role][account] = enabled;
            emit RoleUpdated(role, account, enabled);
        }
    }
}
