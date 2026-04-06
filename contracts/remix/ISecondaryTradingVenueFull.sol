// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned, IRemixTimelockedRecovery} from "./IRemixCommon.sol";

interface ISecondaryTradingVenueFull is IRemixOwned, IRemixTimelockedRecovery {
    function marketAdmin() external view returns (address);
    function emergencyGuardian() external view returns (address);
    function roleManager() external view returns (address);
    function lifecycleController() external view returns (address);
    function migrationCoordinator() external view returns (address);
    function marketClosed() external view returns (bool);
    function migrationMarketCloseLocked() external view returns (bool);
    function nextListingId() external view returns (uint256);
    function activeListingInventory() external view returns (uint256);
    function totalTokenVolume() external view returns (uint256);
    function totalSettlementVolume() external view returns (uint256);

    function productToken() external view returns (address);
    function settlementToken() external view returns (address);
    function productTokenUnit() external view returns (uint256);
    function listingState(uint256 listingId)
        external
        view
        returns (
            address seller,
            address proceedsRecipient,
            uint256 unitPrice,
            uint256 amountRemaining,
            uint256 expiry,
            bool active
        );
    function productTokenBalance() external view returns (uint256);
    function settlementTokenBalance() external view returns (uint256);
    function isListingExpired(uint256 listingId) external view returns (bool);
    function quotePurchase(uint256 listingId, uint256 tokenAmount) external view returns (uint256);
    function setMarketAdmin(address newAdmin) external;
    function setRoleManager(address newRoleManager) external;
    function setLifecycleController(address newController) external;
    function setMigrationCoordinator(address newCoordinator) external;
    function setEmergencyGuardian(address newGuardian) external;
    function setMarketClosed(bool closed) external;
    function setMigrationMarketClosed(bool closed) external;
    function createListing(uint256 tokenAmount, uint256 unitPrice, uint256 expiry, address proceedsRecipient)
        external
        returns (uint256 listingId);
    function updateListingPrice(uint256 listingId, uint256 newUnitPrice) external;
    function updateListingExpiry(uint256 listingId, uint256 newExpiry) external;
    function cancelListing(uint256 listingId) external;
    function closeExpiredListing(uint256 listingId) external;
    function purchase(uint256 listingId, uint256 tokenAmount, address recipient)
        external
        returns (uint256 settlementAmount);
    function setRecoveryDelay(uint256 newDelay) external;
    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external;
    function cancelUnsupportedTokenRecovery() external;
    function executeUnsupportedTokenRecovery() external;
    function recoverUntrackedProductInventory(address recipient, uint256 amount) external;
}
