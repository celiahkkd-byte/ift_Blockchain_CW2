// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {Owned} from "./utils/Owned.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";

contract MarketRiskControls is Owned {
    uint256 public constant BPS_SCALE = 10_000;

    address public riskAdmin;
    address public emergencyGuardian;
    address public roleManager;
    address public lifecycleController;
    bool public tradingHalted;
    uint256 public maxProtocolFeeBps;
    string public marketPolicyURI;

    mapping(address => bool) public settlementAssetAllowed;
    mapping(bytes32 => bool) public invalidOrderClass;

    event RiskAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event EmergencyGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
    event TradingHaltUpdated(bool halted);
    event SettlementAssetPolicyUpdated(address indexed settlementAsset, bool allowed);
    event InvalidOrderClassUpdated(bytes32 indexed orderClass, bool invalidated);
    event MaxProtocolFeeBpsUpdated(uint256 previousMaxFeeBps, uint256 newMaxFeeBps);
    event MarketPolicyURIUpdated(string previousURI, string newURI);

    constructor(address initialOwner, address initialSettlementAsset, string memory marketPolicyUri_) Owned(initialOwner) {
        marketPolicyURI = marketPolicyUri_;
        maxProtocolFeeBps = 1_000;

        if (initialSettlementAsset != address(0)) {
            settlementAssetAllowed[initialSettlementAsset] = true;
            emit SettlementAssetPolicyUpdated(initialSettlementAsset, true);
        }
    }

    function setRiskAdmin(address newAdmin) external onlyOwner {
        emit RiskAdminUpdated(riskAdmin, newAdmin);
        riskAdmin = newAdmin;
    }

    function setEmergencyGuardian(address newGuardian) external onlyOwner {
        emit EmergencyGuardianUpdated(emergencyGuardian, newGuardian);
        emergencyGuardian = newGuardian;
    }

    function setRoleManager(address newRoleManager) external onlyOwner {
        require(newRoleManager == address(0) || newRoleManager.code.length > 0, "role manager not contract");
        emit RoleManagerUpdated(roleManager, newRoleManager);
        roleManager = newRoleManager;
    }

    function setLifecycleController(address newController) external onlyOwner {
        require(newController == address(0) || newController.code.length > 0, "controller not contract");
        emit LifecycleControllerUpdated(lifecycleController, newController);
        lifecycleController = newController;
    }

    function setTradingHalted(bool halted) external {
        if (halted) {
            require(
                msg.sender == owner || msg.sender == riskAdmin || msg.sender == emergencyGuardian
                    || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender)
                    || _hasRole(SystemRoles.MARKET_GUARDIAN_ROLE, msg.sender),
                "owner/admin/guardian only"
            );
        } else {
            require(
                msg.sender == owner || msg.sender == riskAdmin || msg.sender == lifecycleController
                    || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender),
                "owner/admin only"
            );
        }

        tradingHalted = halted;
        emit TradingHaltUpdated(halted);
    }

    function setSettlementAssetAllowed(address settlementAsset, bool allowed) external {
        require(
            msg.sender == owner || msg.sender == riskAdmin || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender),
            "owner/admin only"
        );
        require(settlementAsset != address(0), "settlement asset=0");
        settlementAssetAllowed[settlementAsset] = allowed;
        emit SettlementAssetPolicyUpdated(settlementAsset, allowed);
    }

    function setInvalidOrderClass(bytes32 orderClass, bool invalidated) external {
        require(
            msg.sender == owner || msg.sender == riskAdmin || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender),
            "owner/admin only"
        );
        invalidOrderClass[orderClass] = invalidated;
        emit InvalidOrderClassUpdated(orderClass, invalidated);
    }

    function setMaxProtocolFeeBps(uint256 newMaxFeeBps) external {
        require(
            msg.sender == owner || msg.sender == riskAdmin || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender),
            "owner/admin only"
        );
        require(newMaxFeeBps <= BPS_SCALE, "fee too high");
        emit MaxProtocolFeeBpsUpdated(maxProtocolFeeBps, newMaxFeeBps);
        maxProtocolFeeBps = newMaxFeeBps;
    }

    function setMarketPolicyURI(string calldata newMarketPolicyURI) external {
        require(
            msg.sender == owner || msg.sender == riskAdmin || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender),
            "owner/admin only"
        );
        emit MarketPolicyURIUpdated(marketPolicyURI, newMarketPolicyURI);
        marketPolicyURI = newMarketPolicyURI;
    }

    function _hasRole(bytes32 role, address account) internal view returns (bool) {
        return roleManager != address(0) && IRoleManager(roleManager).hasRole(role, account);
    }
}
