// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {IProtocolLifecycleController} from "./interfaces/IProtocolLifecycleController.sol";
import {IRevenueDistributorHook} from "./interfaces/IRevenueDistributorHook.sol";
import {IRevenueDistributorState} from "./interfaces/IRevenueDistributorState.sol";
import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {ERC20Base} from "./token/ERC20Base.sol";
import {Owned} from "./utils/Owned.sol";
import {SafeTransferLib} from "./utils/SafeTransferLib.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";
import {TimelockedGovernance} from "./utils/TimelockedGovernance.sol";
import {TimelockedRecovery} from "./utils/TimelockedRecovery.sol";

contract SteamRevenueToken is ERC20Base, Owned, TimelockedGovernance, TimelockedRecovery {
    using SafeTransferLib for IERC20;

    uint256 public constant DEFAULT_GOVERNANCE_DELAY = 1 days;
    bytes32 private constant TREASURY_UPDATE = keccak256("treasury");

    string public assetReference;
    string public contractURI;
    string public assetDocumentURI;
    string public policyURI;
    bool public paused;
    address public treasury;
    address public revenueDistributor;
    address public pendingRevenueDistributor;
    bool public revenueDistributorLocked;
    address public metadataAdmin;
    address public treasuryAdmin;
    address public pauseGuardian;
    address public roleManager;
    address public lifecycleController;
    bool public transferRestrictionsEnabled;
    PendingAddressUpdate public pendingTreasuryUpdate;

    uint256 private immutable MAX_SUPPLY;

    event Paused(address indexed account);
    event Unpaused(address indexed account);
    event TreasuryUpdated(address indexed previousTreasury, address indexed newTreasury);
    event TreasuryInventoryReleased(
        address indexed treasury,
        address indexed recipient,
        uint256 amount,
        string trancheLabel
    );
    event ContractURIUpdated(string previousURI, string newURI);
    event AssetDocumentURIUpdated(string previousURI, string newURI);
    event PolicyURIUpdated(string previousURI, string newURI);
    event MetadataAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event TreasuryAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event PauseGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
    event TransferRestrictionsUpdated(bool enabled);
    event RevenueDistributorProposed(
        address indexed currentDistributor,
        address indexed previousPendingDistributor,
        address indexed newPendingDistributor
    );
    event RevenueDistributorUpdated(address indexed previousDistributor, address indexed newDistributor);
    event RevenueDistributorLocked(address indexed distributor, bool automaticLock);

    constructor(
        address initialOwner,
        address treasuryAddress,
        uint256 initialSupply,
        string memory assetReference_,
        string memory contractUri_,
        string memory assetDocumentUri_,
        string memory policyUri_
    ) ERC20Base("Steam Revenue Token", "SVT", 18) Owned(initialOwner) {
        require(treasuryAddress != address(0), "treasury=0");

        assetReference = assetReference_;
        contractURI = contractUri_;
        assetDocumentURI = assetDocumentUri_;
        policyURI = policyUri_;
        treasury = treasuryAddress;
        MAX_SUPPLY = initialSupply;
        _initializeGovernanceDelay(DEFAULT_GOVERNANCE_DELAY);

        _mint(treasuryAddress, initialSupply);
    }

    function maxSupply() public view returns (uint256) {
        return MAX_SUPPLY;
    }

    function setMetadataAdmin(address newAdmin) external onlyOwner {
        emit MetadataAdminUpdated(metadataAdmin, newAdmin);
        metadataAdmin = newAdmin;
    }

    function setRoleManager(address newRoleManager) external onlyOwner {
        require(newRoleManager == address(0) || newRoleManager.code.length > 0, "role manager not contract");
        emit RoleManagerUpdated(roleManager, newRoleManager);
        roleManager = newRoleManager;
    }

    function setTransferRestrictionsEnabled(bool enabled) external {
        require(
            msg.sender == owner || msg.sender == metadataAdmin || _hasRole(SystemRoles.ALLOWLIST_ADMIN_ROLE, msg.sender),
            "owner/allowlist admin only"
        );
        if (enabled) {
            require(roleManager != address(0), "role manager not set");
        }
        transferRestrictionsEnabled = enabled;
        emit TransferRestrictionsUpdated(enabled);
    }

    function setTreasuryAdmin(address newAdmin) external onlyOwner {
        emit TreasuryAdminUpdated(treasuryAdmin, newAdmin);
        treasuryAdmin = newAdmin;
    }

    function setPauseGuardian(address newGuardian) external onlyOwner {
        emit PauseGuardianUpdated(pauseGuardian, newGuardian);
        pauseGuardian = newGuardian;
    }

    function setLifecycleController(address newController) external onlyOwner {
        require(newController == address(0) || newController.code.length > 0, "controller not contract");
        emit LifecycleControllerUpdated(lifecycleController, newController);
        lifecycleController = newController;
    }

    function setGovernanceDelay(uint256 newDelay) external onlyOwner {
        _setGovernanceDelay(newDelay);
    }

    function proposeRevenueDistributor(address newDistributor) external onlyOwner {
        require(newDistributor != address(0), "distributor=0");
        require(newDistributor.code.length > 0, "distributor not contract");
        require(!revenueDistributorLocked, "distributor locked");
        _requireDistributorPreLive();

        emit RevenueDistributorProposed(revenueDistributor, pendingRevenueDistributor, newDistributor);
        pendingRevenueDistributor = newDistributor;
    }

    function acceptRevenueDistributor() external {
        require(!revenueDistributorLocked, "distributor locked");
        require(msg.sender == pendingRevenueDistributor, "pending distributor only");
        _requireDistributorPreLive();

        address previousDistributor = revenueDistributor;
        revenueDistributor = msg.sender;
        pendingRevenueDistributor = address(0);

        emit RevenueDistributorUpdated(previousDistributor, msg.sender);
    }

    function lockRevenueDistributor() external onlyOwner {
        _lockRevenueDistributor(false);
    }

    function notifyRevenueDistributorActivated() external {
        require(msg.sender == revenueDistributor, "distributor only");

        if (revenueDistributorLocked) {
            return;
        }

        _lockRevenueDistributor(true);
    }

    function pause() external {
        require(
            msg.sender == owner || msg.sender == pauseGuardian || _hasRole(SystemRoles.PAUSE_GUARDIAN_ROLE, msg.sender),
            "owner/guardian only"
        );
        require(!paused, "already paused");
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyOwner {
        require(paused, "not paused");
        paused = false;
        emit Unpaused(msg.sender);
    }

    function setContractURI(string calldata newContractURI) external {
        require(
            msg.sender == owner || msg.sender == metadataAdmin || _hasRole(SystemRoles.METADATA_ADMIN_ROLE, msg.sender),
            "owner/metadata admin only"
        );
        emit ContractURIUpdated(contractURI, newContractURI);
        contractURI = newContractURI;
    }

    function setAssetDocumentURI(string calldata newAssetDocumentURI) external {
        require(
            msg.sender == owner || msg.sender == metadataAdmin || _hasRole(SystemRoles.METADATA_ADMIN_ROLE, msg.sender),
            "owner/metadata admin only"
        );
        emit AssetDocumentURIUpdated(assetDocumentURI, newAssetDocumentURI);
        assetDocumentURI = newAssetDocumentURI;
    }

    function setPolicyURI(string calldata newPolicyURI) external {
        require(
            msg.sender == owner || msg.sender == metadataAdmin || _hasRole(SystemRoles.METADATA_ADMIN_ROLE, msg.sender),
            "owner/metadata admin only"
        );
        emit PolicyURIUpdated(policyURI, newPolicyURI);
        policyURI = newPolicyURI;
    }

    function setTreasury(address newTreasury) external {
        require(
            msg.sender == owner || msg.sender == treasuryAdmin || _hasRole(SystemRoles.TREASURY_ADMIN_ROLE, msg.sender),
            "owner/treasury admin only"
        );
        require(newTreasury != address(0), "treasury=0");
        require(newTreasury != treasury, "treasury unchanged");
        _queueAddressUpdate(pendingTreasuryUpdate, TREASURY_UPDATE, newTreasury);
    }

    function cancelTreasuryUpdate() external {
        require(
            msg.sender == owner || msg.sender == treasuryAdmin || _hasRole(SystemRoles.TREASURY_ADMIN_ROLE, msg.sender),
            "owner/treasury admin only"
        );
        _cancelAddressUpdate(pendingTreasuryUpdate, TREASURY_UPDATE);
    }

    function executeTreasuryUpdate() external {
        address previousTreasury = treasury;
        address newTreasury = _consumeAddressUpdate(pendingTreasuryUpdate, TREASURY_UPDATE);
        require(balanceOf(previousTreasury) == 0, "inventory not migrated");
        treasury = newTreasury;
        emit TreasuryUpdated(previousTreasury, newTreasury);
    }

    function releaseTreasuryInventory(address recipient, uint256 amount, string calldata trancheLabel)
        external
        returns (bool)
    {
        require(msg.sender == treasury, "treasury only");
        require(recipient != address(0), "recipient=0");
        require(bytes(trancheLabel).length > 0, "tranche empty");

        _transfer(msg.sender, recipient, amount);
        emit TreasuryInventoryReleased(msg.sender, recipient, amount, trancheLabel);
        return true;
    }

    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }

    function burnFrom(address account, uint256 amount) external {
        uint256 currentAllowance = allowance(account, msg.sender);

        if (currentAllowance != type(uint256).max) {
            require(currentAllowance >= amount, "allowance");

            unchecked {
                _approve(account, msg.sender, currentAllowance - amount);
            }
        }

        _burn(account, amount);
    }

    function setRecoveryDelay(uint256 newDelay) external onlyOwner {
        _setRecoveryDelay(newDelay);
    }

    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external onlyOwner {
        require(tokenAddress != address(this), "protected token");
        _queueRecovery(tokenAddress, recipient, amount);
    }

    function cancelUnsupportedTokenRecovery() external onlyOwner {
        _cancelRecovery();
    }

    function executeUnsupportedTokenRecovery() external onlyOwner {
        (address tokenAddress, address recipient, uint256 amount) = _consumeRecovery();
        IERC20(tokenAddress).safeTransfer(recipient, amount);
    }

    function _beforeTokenTransfer(address from, address to, uint256) internal view override {
        if (_protocolState() >= 2 && from != address(0)) {
            revert("protocol winding down");
        }

        if (from != address(0)) {
            require(!paused, "token paused");
        }

        if (from != address(0) && to != address(0)) {
            if (transferRestrictionsEnabled) {
                require(_isTransferParticipantAllowed(from), "from not allowed");
                require(_isTransferParticipantAllowed(to), "to not allowed");
            }
        }
    }

    function _afterTokenTransfer(address from, address to, uint256 amount) internal override {
        if (amount == 0 || revenueDistributor == address(0)) {
            return;
        }

        IRevenueDistributorHook(revenueDistributor).handleTokenTransfer(from, to, amount);
    }

    function _requireDistributorPreLive() internal view {
        if (revenueDistributor == address(0)) {
            return;
        }

        require(!IRevenueDistributorState(revenueDistributor).isLiveOperationStarted(), "distributor live");
    }

    function _lockRevenueDistributor(bool automaticLock) internal {
        require(revenueDistributor != address(0), "distributor not set");
        require(!revenueDistributorLocked, "distributor locked");

        revenueDistributorLocked = true;
        pendingRevenueDistributor = address(0);

        emit RevenueDistributorLocked(revenueDistributor, automaticLock);
    }

    function _hasRole(bytes32 role, address account) internal view returns (bool) {
        return roleManager != address(0) && IRoleManager(roleManager).hasRole(role, account);
    }

    function _protocolState() internal view returns (uint8 state) {
        if (lifecycleController == address(0)) {
            return 0;
        }

        return IProtocolLifecycleController(lifecycleController).protocolState();
    }

    function _isTransferParticipantAllowed(address account) internal view returns (bool) {
        return _hasRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, account)
            || _hasRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, account);
    }
}
