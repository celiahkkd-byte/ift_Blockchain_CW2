// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";

interface IMarketRiskControlsFull is IRemixOwned {
    function BPS_SCALE() external view returns (uint256);
    function riskAdmin() external view returns (address);
    function emergencyGuardian() external view returns (address);
    function roleManager() external view returns (address);
    function lifecycleController() external view returns (address);
    function tradingHalted() external view returns (bool);
    function maxProtocolFeeBps() external view returns (uint256);
    function marketPolicyURI() external view returns (string memory);
    function settlementAssetAllowed(address settlementAsset) external view returns (bool);
    function invalidOrderClass(bytes32 orderClass) external view returns (bool);

    function setRiskAdmin(address newAdmin) external;
    function setEmergencyGuardian(address newGuardian) external;
    function setRoleManager(address newRoleManager) external;
    function setLifecycleController(address newController) external;
    function setTradingHalted(bool halted) external;
    function setSettlementAssetAllowed(address settlementAsset, bool allowed) external;
    function setInvalidOrderClass(bytes32 orderClass, bool invalidated) external;
    function setMaxProtocolFeeBps(uint256 newMaxFeeBps) external;
    function setMarketPolicyURI(string calldata newMarketPolicyURI) external;
}
