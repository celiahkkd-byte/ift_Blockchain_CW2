// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixERC20Full, IRemixOwned, IRemixTimelockedGovernance, IRemixTimelockedRecovery} from "./IRemixCommon.sol";

interface ISteamRevenueTokenFull is IRemixOwned, IRemixERC20Full, IRemixTimelockedGovernance, IRemixTimelockedRecovery {
    function DEFAULT_GOVERNANCE_DELAY() external view returns (uint256);
    function assetReference() external view returns (string memory);
    function contractURI() external view returns (string memory);
    function assetDocumentURI() external view returns (string memory);
    function policyURI() external view returns (string memory);
    function paused() external view returns (bool);
    function treasury() external view returns (address);
    function revenueDistributor() external view returns (address);
    function pendingRevenueDistributor() external view returns (address);
    function revenueDistributorLocked() external view returns (bool);
    function metadataAdmin() external view returns (address);
    function treasuryAdmin() external view returns (address);
    function pauseGuardian() external view returns (address);
    function roleManager() external view returns (address);
    function lifecycleController() external view returns (address);
    function transferRestrictionsEnabled() external view returns (bool);
    function pendingTreasuryUpdate()
        external
        view
        returns (address value, uint256 executeAfter, bool pending);

    function maxSupply() external view returns (uint256);
    function setMetadataAdmin(address newAdmin) external;
    function setRoleManager(address newRoleManager) external;
    function setTransferRestrictionsEnabled(bool enabled) external;
    function setTreasuryAdmin(address newAdmin) external;
    function setPauseGuardian(address newGuardian) external;
    function setLifecycleController(address newController) external;
    function setGovernanceDelay(uint256 newDelay) external;
    function proposeRevenueDistributor(address newDistributor) external;
    function acceptRevenueDistributor() external;
    function lockRevenueDistributor() external;
    function notifyRevenueDistributorActivated() external;
    function pause() external;
    function unpause() external;
    function setContractURI(string calldata newContractURI) external;
    function setAssetDocumentURI(string calldata newAssetDocumentURI) external;
    function setPolicyURI(string calldata newPolicyURI) external;
    function setTreasury(address newTreasury) external;
    function cancelTreasuryUpdate() external;
    function executeTreasuryUpdate() external;
    function releaseTreasuryInventory(address recipient, uint256 amount, string calldata trancheLabel)
        external
        returns (bool);
    function burn(uint256 amount) external;
    function burnFrom(address account, uint256 amount) external;
    function setRecoveryDelay(uint256 newDelay) external;
    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external;
    function cancelUnsupportedTokenRecovery() external;
    function executeUnsupportedTokenRecovery() external;
}
