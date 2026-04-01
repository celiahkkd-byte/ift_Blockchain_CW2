// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library SystemRoles {
    bytes32 internal constant METADATA_ADMIN_ROLE = keccak256("METADATA_ADMIN_ROLE");
    bytes32 internal constant TREASURY_ADMIN_ROLE = keccak256("TREASURY_ADMIN_ROLE");
    bytes32 internal constant PAUSE_GUARDIAN_ROLE = keccak256("PAUSE_GUARDIAN_ROLE");
    bytes32 internal constant ALLOWLIST_ADMIN_ROLE = keccak256("ALLOWLIST_ADMIN_ROLE");
    bytes32 internal constant ELIGIBLE_INVESTOR_ROLE = keccak256("ELIGIBLE_INVESTOR_ROLE");
    bytes32 internal constant ALLOWLIST_BYPASS_ROLE = keccak256("ALLOWLIST_BYPASS_ROLE");
    bytes32 internal constant SALE_ADMIN_ROLE = keccak256("SALE_ADMIN_ROLE");
    bytes32 internal constant SALE_GUARDIAN_ROLE = keccak256("SALE_GUARDIAN_ROLE");
    bytes32 internal constant DISTRIBUTION_ADMIN_ROLE = keccak256("DISTRIBUTION_ADMIN_ROLE");
    bytes32 internal constant REVENUE_OPERATOR_ROLE = keccak256("REVENUE_OPERATOR_ROLE");
    bytes32 internal constant VENUE_REGISTRY_ADMIN_ROLE = keccak256("VENUE_REGISTRY_ADMIN_ROLE");
    bytes32 internal constant DISTRIBUTOR_GUARDIAN_ROLE = keccak256("DISTRIBUTOR_GUARDIAN_ROLE");
    bytes32 internal constant BUYBACK_ADMIN_ROLE = keccak256("BUYBACK_ADMIN_ROLE");
    bytes32 internal constant RESERVE_MANAGER_ROLE = keccak256("RESERVE_MANAGER_ROLE");
    bytes32 internal constant BUYBACK_GUARDIAN_ROLE = keccak256("BUYBACK_GUARDIAN_ROLE");
    bytes32 internal constant MARKET_ADMIN_ROLE = keccak256("MARKET_ADMIN_ROLE");
    bytes32 internal constant MARKET_GUARDIAN_ROLE = keccak256("MARKET_GUARDIAN_ROLE");
    bytes32 internal constant EMERGENCY_OPERATOR_ROLE = keccak256("EMERGENCY_OPERATOR_ROLE");
}
