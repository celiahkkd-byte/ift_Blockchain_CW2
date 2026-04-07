// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned, IRemixTimelockedRecovery} from "./IRemixCommon.sol";

interface IPrimaryIssuancePoolFull is IRemixOwned, IRemixTimelockedRecovery {
    function proceedsRecipient() external view returns (address);
    function pricePerToken() external view returns (uint256);
    function saleClosed() external view returns (bool);
    function migrationSaleCloseLocked() external view returns (bool);
    function totalPaymentsCollected() external view returns (uint256);
    function totalTokensSold() external view returns (uint256);
    function saleAdmin() external view returns (address);
    function emergencyGuardian() external view returns (address);
    function roleManager() external view returns (address);
    function lifecycleController() external view returns (address);
    function migrationCoordinator() external view returns (address);
    function investorEligibilityEnforced() external view returns (bool);

    function saleToken() external view returns (address);
    function paymentToken() external view returns (address);
    function saleTokenUnit() external view returns (uint256);
    function quoteTokens(uint256 paymentAmount) external view returns (uint256);
    function quotePayment(uint256 tokenAmount) external view returns (uint256);
    function setSaleAdmin(address newAdmin) external;
    function setRoleManager(address newRoleManager) external;
    function setLifecycleController(address newController) external;
    function setMigrationCoordinator(address newCoordinator) external;
    function setInvestorEligibilityEnforced(bool enabled) external;
    function setEmergencyGuardian(address newGuardian) external;
    function remainingInventory() external view returns (uint256);
    function purchase(uint256 paymentAmount, address recipient) external returns (uint256 tokenAmount);
    function purchaseExactTokens(uint256 tokenAmount, address recipient) external returns (uint256 paymentAmount);
    function setProceedsRecipient(address newRecipient) external;
    function setPricePerToken(uint256 newPricePerToken) external;
    function setSaleClosed(bool closed) external;
    function setMigrationSaleClosed(bool closed) external;
    function withdrawUnsoldInventory(address recipient, uint256 amount) external;
    function setRecoveryDelay(uint256 newDelay) external;
    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external;
    function cancelUnsupportedTokenRecovery() external;
    function executeUnsupportedTokenRecovery() external;
}
