// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned, IRemixTimelockedGovernance, IRemixTimelockedRecovery} from "./IRemixCommon.sol";

interface IBuybackVaultFull is IRemixOwned, IRemixTimelockedGovernance, IRemixTimelockedRecovery {
    function DEFAULT_MINIMUM_BUYBACK_NOTICE_PERIOD() external view returns (uint256);
    function DEFAULT_GOVERNANCE_DELAY() external view returns (uint256);
    function paused() external view returns (bool);
    function buybackPricePerToken() external view returns (uint256);
    function buybackReserveBalance() external view returns (uint256);
    function buybackActive() external view returns (bool);
    function buybackWindowStart() external view returns (uint256);
    function buybackWindowEnd() external view returns (uint256);
    function minimumBuybackNoticePeriod() external view returns (uint256);
    function buybackAdmin() external view returns (address);
    function reserveManager() external view returns (address);
    function emergencyGuardian() external view returns (address);
    function roleManager() external view returns (address);
    function lifecycleController() external view returns (address);
    function migrationCoordinator() external view returns (address);
    function fundingFrozenForMigration() external view returns (bool);
    function redemptionFrozenForMigration() external view returns (bool);
    function pendingBuybackPriceUpdate()
        external
        view
        returns (uint256 value, uint256 executeAfter, bool pending);
    function pendingMinimumNoticePeriodUpdate()
        external
        view
        returns (uint256 value, uint256 executeAfter, bool pending);
    function pendingBuybackWindowUpdate()
        external
        view
        returns (uint256 startValue, uint256 endValue, uint256 executeAfter, bool pending);
    function pendingReserveWithdrawalRecipient() external view returns (address);
    function pendingReserveWithdrawalAmount() external view returns (uint256);
    function pendingReserveWithdrawalExecuteAfter() external view returns (uint256);
    function reserveWithdrawalPending() external view returns (bool);

    function productToken() external view returns (address);
    function settlementToken() external view returns (address);
    function settlementTokenBalance() external view returns (uint256);
    function setBuybackAdmin(address newAdmin) external;
    function setRoleManager(address newRoleManager) external;
    function setLifecycleController(address newController) external;
    function setMigrationCoordinator(address newCoordinator) external;
    function setReserveManager(address newManager) external;
    function setEmergencyGuardian(address newGuardian) external;
    function setGovernanceDelay(uint256 newDelay) external;
    function pause() external;
    function unpause() external;
    function setBuybackPricePerToken(uint256 newPricePerToken) external;
    function cancelBuybackPricePerTokenUpdate() external;
    function executeBuybackPricePerTokenUpdate() external;
    function setBuybackActive(bool active) external;
    function setBuybackWindow(uint256 newWindowStart, uint256 newWindowEnd) external;
    function cancelBuybackWindowUpdate() external;
    function executeBuybackWindowUpdate() external;
    function setMinimumBuybackNoticePeriod(uint256 newNoticePeriod) external;
    function cancelMinimumBuybackNoticePeriodUpdate() external;
    function executeMinimumBuybackNoticePeriodUpdate() external;
    function fundBuybackReserve(uint256 amount) external;
    function withdrawBuybackReserve(address recipient, uint256 amount) external;
    function cancelBuybackReserveWithdrawal() external;
    function executeBuybackReserveWithdrawal() external;
    function quoteBuyback(uint256 tokenAmount) external view returns (uint256 payoutAmount);
    function isBuybackWindowOpen() external view returns (bool);
    function redeemToBuyback(uint256 tokenAmount) external returns (uint256 payoutAmount);
    function setRecoveryDelay(uint256 newDelay) external;
    function setMigrationFreeze(bool fundingFrozen, bool redemptionFrozen) external;
    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external;
    function cancelUnsupportedTokenRecovery() external;
    function executeUnsupportedTokenRecovery() external;
}
