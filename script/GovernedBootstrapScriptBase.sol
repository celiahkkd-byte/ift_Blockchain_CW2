// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {GovernedBootstrapPlanner} from "./GovernedBootstrapPlanner.sol";

interface Vm {
    function envAddress(string calldata name) external returns (address);
    function envUint(string calldata name) external returns (uint256);
    function envString(string calldata name) external returns (string memory);
    function envOr(string calldata name, address defaultValue) external returns (address);
    function envOr(string calldata name, string calldata defaultValue) external returns (string memory);
    function envOr(string calldata name, bool defaultValue) external returns (bool);
    function envOr(string calldata name, uint256 defaultValue) external returns (uint256);
    function addr(uint256 privateKey) external returns (address keyAddr);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

abstract contract GovernedBootstrapScriptBase {
    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function _loadAddresses() internal returns (GovernedBootstrapPlanner.SystemAddresses memory addresses) {
        addresses.timelock = VM.envAddress("TIMELOCK_ADDRESS");
        addresses.treasury = VM.envAddress("TREASURY_ADDRESS");
        addresses.roleManager = VM.envAddress("ROLE_MANAGER_ADDRESS");
        addresses.migrationCoordinator = VM.envAddress("MIGRATION_COORDINATOR_ADDRESS");
        addresses.token = VM.envAddress("STEAM_REVENUE_TOKEN_ADDRESS");
        addresses.pool = VM.envAddress("PRIMARY_ISSUANCE_POOL_ADDRESS");
        addresses.distributor = VM.envAddress("REVENUE_DISTRIBUTOR_ADDRESS");
        addresses.vault = VM.envAddress("BUYBACK_VAULT_ADDRESS");
        addresses.venueRegistry = VM.envAddress("TRANSFER_VENUE_REGISTRY_ADDRESS");
        addresses.secondaryVenue = VM.envAddress("SECONDARY_TRADING_VENUE_ADDRESS");
        addresses.emergencyController = VM.envAddress("SYSTEM_EMERGENCY_CONTROLLER_ADDRESS");
        addresses.signedOrderBook = VM.envAddress("SIGNED_ORDER_BOOK_ADDRESS");
        addresses.marketRiskControls = VM.envAddress("MARKET_RISK_CONTROLS_ADDRESS");
        addresses.settlementRouter = VM.envAddress("SETTLEMENT_ROUTER_ADDRESS");
        addresses.matchingEngine = VM.envAddress("MATCHING_ENGINE_ADDRESS");

        require(addresses.timelock != address(0), "timelock=0");
        require(addresses.treasury != address(0), "treasury=0");
        require(addresses.roleManager != address(0), "role manager=0");
        require(addresses.migrationCoordinator != address(0), "migration coordinator=0");
        require(addresses.token != address(0), "token=0");
        require(addresses.pool != address(0), "pool=0");
        require(addresses.distributor != address(0), "distributor=0");
        require(addresses.vault != address(0), "vault=0");
        require(addresses.venueRegistry != address(0), "venue registry=0");
        require(addresses.secondaryVenue != address(0), "secondary venue=0");
        require(addresses.emergencyController != address(0), "emergency controller=0");
        require(addresses.signedOrderBook != address(0), "signed order book=0");
        require(addresses.marketRiskControls != address(0), "risk controls=0");
        require(addresses.settlementRouter != address(0), "settlement router=0");
        require(addresses.matchingEngine != address(0), "matching engine=0");
    }

    function _loadConfig() internal returns (GovernedBootstrapPlanner.BootstrapConfig memory config) {
        config.settlementToken = VM.envAddress("SETTLEMENT_TOKEN_ADDRESS");
        config.secondaryVenuePolicyUri = VM.envString("TRANSFER_VENUE_POLICY_URI");
        config.matchingEnginePolicyUri = VM.envString("MARKET_POLICY_URI");
        config.makerFeeBps = VM.envUint("MATCHING_ENGINE_MAKER_FEE_BPS");
        config.takerFeeBps = VM.envUint("MATCHING_ENGINE_TAKER_FEE_BPS");
        config.requiredClaimReserveFloor = VM.envUint("REQUIRED_CLAIM_RESERVE_FLOOR");
        config.requiredBuybackReserveFloor = VM.envUint("REQUIRED_BUYBACK_RESERVE_FLOOR");
        config.minimumClaimReserveCoverageBps = VM.envUint("MIN_CLAIM_RESERVE_COVERAGE_BPS");
        config.minimumBuybackReserveCoverageBps = VM.envUint("MIN_BUYBACK_RESERVE_COVERAGE_BPS");
        config.maxReportingDefaults = VM.envUint("MAX_REPORTING_DEFAULTS");
        config.distressCurePeriod = VM.envUint("DISTRESS_CURE_PERIOD");

        config.roles.venueRegistryAdmin = VM.envOr("VENUE_REGISTRY_ADMIN", address(0));
        config.roles.emergencyOperator = VM.envOr("EMERGENCY_OPERATOR", address(0));
        config.roles.metadataAdmin = VM.envOr("METADATA_ADMIN", address(0));
        config.roles.treasuryAdmin = VM.envOr("TREASURY_ADMIN", address(0));
        config.roles.allowlistAdmin = VM.envOr("ALLOWLIST_ADMIN", address(0));
        config.roles.saleAdmin = VM.envOr("SALE_ADMIN", address(0));
        config.roles.distributionAdmin = VM.envOr("DISTRIBUTION_ADMIN", address(0));
        config.roles.revenueOperator = VM.envOr("REVENUE_OPERATOR", address(0));
        config.roles.buybackAdmin = VM.envOr("BUYBACK_ADMIN", address(0));
        config.roles.reserveManager = VM.envOr("RESERVE_MANAGER", address(0));
        config.roles.marketAdmin = VM.envOr("MARKET_ADMIN", address(0));
        config.roles.marketGuardian = VM.envOr("MARKET_GUARDIAN", address(0));
        config.roles.grantSystemAllowlistBypass = VM.envOr("ENABLE_SYSTEM_ALLOWLIST_BYPASS", true);

        require(config.settlementToken != address(0), "settlement token=0");
        require(bytes(config.secondaryVenuePolicyUri).length != 0, "secondary venue policy uri empty");
        require(bytes(config.matchingEnginePolicyUri).length != 0, "matching engine policy uri empty");
        require(config.makerFeeBps <= 10_000, "maker fee too high");
        require(config.takerFeeBps <= 10_000, "taker fee too high");
        require(config.minimumClaimReserveCoverageBps <= 10_000, "claim coverage too high");
        require(config.minimumBuybackReserveCoverageBps <= 10_000, "buyback coverage too high");
        require(config.distressCurePeriod > 0, "cure period=0");
    }

    function _bootstrapSalt() internal returns (bytes32) {
        string memory batchLabel = VM.envOr("BOOTSTRAP_BATCH_LABEL", "governed-bootstrap-v1");
        require(bytes(batchLabel).length != 0, "bootstrap label empty");
        return GovernedBootstrapPlanner.bootstrapSalt(batchLabel);
    }
}
