// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface IMatchingEngineFull is IRemixOwned {
    function BPS_SCALE() external view returns (uint256);
    function ORDER_BOOK() external view returns (address);
    function SETTLEMENT_ROUTER() external view returns (address);
    function RISK_CONTROLS() external view returns (address);
    function marketAdmin() external view returns (address);
    function emergencyGuardian() external view returns (address);
    function roleManager() external view returns (address);
    function lifecycleController() external view returns (address);
    function migrationCoordinator() external view returns (address);
    function feeRecipient() external view returns (address);
    function marketClosed() external view returns (bool);
    function migrationMarketCloseLocked() external view returns (bool);
    function makerFeeBps() external view returns (uint256);
    function takerFeeBps() external view returns (uint256);
    function totalMatchedTokenVolume() external view returns (uint256);
    function totalMatchedSettlementVolume() external view returns (uint256);

    function setMarketAdmin(address newAdmin) external;
    function setEmergencyGuardian(address newGuardian) external;
    function setRoleManager(address newRoleManager) external;
    function setLifecycleController(address newController) external;
    function setMigrationCoordinator(address newCoordinator) external;
    function setFeeRecipient(address newFeeRecipient) external;
    function setFeeModel(uint256 newMakerFeeBps, uint256 newTakerFeeBps) external;
    function setMarketClosed(bool closed) external;
    function setMigrationMarketClosed(bool closed) external;
    function quoteExecution(IRemixSharedTypes.MakerOrder calldata order, uint256 tokenAmount)
        external
        view
        returns (uint256 grossSettlementAmount, uint256 makerFeeAmount, uint256 takerFeeAmount);
    function executeOrder(
        IRemixSharedTypes.MakerOrder calldata order,
        bytes calldata signature,
        uint256 tokenAmount,
        uint256 takerLimitPrice,
        address productRecipient,
        address settlementRecipient
    ) external returns (bytes32 orderHash, uint256 grossSettlementAmount, uint256 buyerTotalOutflow);
}
