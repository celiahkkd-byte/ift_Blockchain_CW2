// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {IProtocolLifecycleController} from "./interfaces/IProtocolLifecycleController.sol";
import {SteamRevenueToken} from "./SteamRevenueToken.sol";
import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {IBuybackVaultMigrationControl} from "./interfaces/IMigrationControl.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {SafeTransferLib} from "./utils/SafeTransferLib.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";
import {TimelockedGovernance} from "./utils/TimelockedGovernance.sol";
import {TimelockedRecovery} from "./utils/TimelockedRecovery.sol";

/// @title Buyback Vault
/// @notice Optional reserve-backed redemption module for SVT holders.
/// @dev Buyback liquidity is intentionally kept separate from ordinary revenue-claim liquidity.
contract BuybackVault is
    Owned,
    ReentrancyGuard,
    TimelockedGovernance,
    TimelockedRecovery,
    IBuybackVaultMigrationControl
{
    using SafeTransferLib for IERC20;

    uint256 public constant DEFAULT_MINIMUM_BUYBACK_NOTICE_PERIOD = 7 days;
    uint256 public constant DEFAULT_GOVERNANCE_DELAY = 1 days;
    bytes32 private constant BUYBACK_PRICE_UPDATE = keccak256("buybackPricePerToken");
    bytes32 private constant MINIMUM_NOTICE_PERIOD_UPDATE = keccak256("minimumBuybackNoticePeriod");
    bytes32 private constant BUYBACK_WINDOW_UPDATE = keccak256("buybackWindow");

    SteamRevenueToken private immutable TOKEN;
    IERC20 private immutable SETTLEMENT_TOKEN;

    bool public paused;
    uint256 public buybackPricePerToken;
    uint256 public buybackReserveBalance;
    bool public buybackActive;
    uint256 public buybackWindowStart;
    uint256 public buybackWindowEnd;
    uint256 public minimumBuybackNoticePeriod;
    address public buybackAdmin;
    address public reserveManager;
    address public emergencyGuardian;
    address public roleManager;
    address public lifecycleController;
    address public migrationCoordinator;
    bool public fundingFrozenForMigration;
    bool public redemptionFrozenForMigration;
    PendingUintUpdate public pendingBuybackPriceUpdate;
    PendingUintUpdate public pendingMinimumNoticePeriodUpdate;
    PendingWindowUpdate public pendingBuybackWindowUpdate;
    address public pendingReserveWithdrawalRecipient;
    uint256 public pendingReserveWithdrawalAmount;
    uint256 public pendingReserveWithdrawalExecuteAfter;
    bool public reserveWithdrawalPending;

    event Paused(address indexed account);
    event Unpaused(address indexed account);
    event BuybackAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event ReserveManagerUpdated(address indexed previousManager, address indexed newManager);
    event EmergencyGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
    event MigrationCoordinatorUpdated(address indexed previousCoordinator, address indexed newCoordinator);
    event MigrationFreezeUpdated(bool fundingFrozen, bool redemptionFrozen);
    event BuybackPriceUpdated(uint256 previousPricePerToken, uint256 newPricePerToken);
    event BuybackStatusUpdated(bool buybackActive);
    event BuybackWindowUpdated(
        uint256 previousWindowStart,
        uint256 previousWindowEnd,
        uint256 newWindowStart,
        uint256 newWindowEnd
    );
    event MinimumBuybackNoticePeriodUpdated(uint256 previousNoticePeriod, uint256 newNoticePeriod);
    event BuybackReserveFunded(address indexed caller, uint256 amount);
    event BuybackReserveWithdrawn(address indexed recipient, uint256 amount);
    event TokensRedeemed(address indexed account, uint256 tokenAmount, uint256 payoutAmount);
    event BuybackReserveWithdrawalQueued(address indexed recipient, uint256 amount, uint256 executeAfter);
    event BuybackReserveWithdrawalCancelled(address indexed recipient, uint256 amount);

    /// @notice Deploys the buyback vault for an existing product token and settlement asset pair.
    /// @param initialOwner Owner with authority over buyback policy and reserve management.
    /// @param tokenAddress Product token redeemable through the vault.
    /// @param settlementTokenAddress Settlement token paid out for redemptions.
    constructor(address initialOwner, address tokenAddress, address settlementTokenAddress) Owned(initialOwner) {
        require(tokenAddress != address(0), "token=0");
        require(settlementTokenAddress != address(0), "settlement=0");

        TOKEN = SteamRevenueToken(tokenAddress);
        SETTLEMENT_TOKEN = IERC20(settlementTokenAddress);
        minimumBuybackNoticePeriod = DEFAULT_MINIMUM_BUYBACK_NOTICE_PERIOD;
        _initializeGovernanceDelay(DEFAULT_GOVERNANCE_DELAY);
    }

    /// @notice Returns the product token redeemable through the vault.
    /// @return The SVT token instance.
    function productToken() public view returns (SteamRevenueToken) {
        return TOKEN;
    }

    /// @notice Returns the settlement token used for payouts and reserve accounting.
    /// @return The settlement token instance.
    function settlementToken() public view returns (IERC20) {
        return SETTLEMENT_TOKEN;
    }

    /// @notice Returns the actual settlement-token balance held by the vault.
    /// @return Current settlement-token balance.
    function settlementTokenBalance() public view returns (uint256) {
        return SETTLEMENT_TOKEN.balanceOf(address(this));
    }

    function setBuybackAdmin(address newAdmin) external onlyOwner {
        emit BuybackAdminUpdated(buybackAdmin, newAdmin);
        buybackAdmin = newAdmin;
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

    function setMigrationCoordinator(address newCoordinator) external onlyOwner {
        require(newCoordinator == address(0) || newCoordinator.code.length > 0, "coordinator not contract");
        emit MigrationCoordinatorUpdated(migrationCoordinator, newCoordinator);
        migrationCoordinator = newCoordinator;
    }

    function setReserveManager(address newManager) external onlyOwner {
        emit ReserveManagerUpdated(reserveManager, newManager);
        reserveManager = newManager;
    }

    function setEmergencyGuardian(address newGuardian) external onlyOwner {
        emit EmergencyGuardianUpdated(emergencyGuardian, newGuardian);
        emergencyGuardian = newGuardian;
    }

    function setGovernanceDelay(uint256 newDelay) external onlyOwner {
        _setGovernanceDelay(newDelay);
    }

    /// @notice Pauses reserve funding and redemption actions during an incident.
    function pause() external {
        require(
            msg.sender == owner || msg.sender == emergencyGuardian
                || _hasRole(SystemRoles.BUYBACK_GUARDIAN_ROLE, msg.sender),
            "owner/guardian only"
        );
        require(!paused, "already paused");
        paused = true;
        emit Paused(msg.sender);
    }

    /// @notice Restores buyback operations after a pause.
    function unpause() external onlyOwner {
        require(paused, "not paused");
        paused = false;
        emit Unpaused(msg.sender);
    }

    /// @notice Queues a new price for reserve-backed redemption.
    /// @param newPricePerToken Settlement-token price per whole SVT unit.
    function setBuybackPricePerToken(uint256 newPricePerToken) external {
        require(
            msg.sender == owner || msg.sender == buybackAdmin || _hasRole(SystemRoles.BUYBACK_ADMIN_ROLE, msg.sender),
            "owner/buyback admin only"
        );
        require(newPricePerToken > 0, "price=0");
        _queueUintUpdate(pendingBuybackPriceUpdate, BUYBACK_PRICE_UPDATE, newPricePerToken);
    }

    function cancelBuybackPricePerTokenUpdate() external {
        require(
            msg.sender == owner || msg.sender == buybackAdmin || _hasRole(SystemRoles.BUYBACK_ADMIN_ROLE, msg.sender),
            "owner/buyback admin only"
        );
        _cancelUintUpdate(pendingBuybackPriceUpdate, BUYBACK_PRICE_UPDATE);
    }

    function executeBuybackPricePerTokenUpdate() external {
        uint256 previousPricePerToken = buybackPricePerToken;
        uint256 newPricePerToken = _consumeUintUpdate(pendingBuybackPriceUpdate, BUYBACK_PRICE_UPDATE);
        buybackPricePerToken = newPricePerToken;
        emit BuybackPriceUpdated(previousPricePerToken, newPricePerToken);
    }

    /// @notice Enables or disables reserve-backed redemption.
    /// @param active True when holders should be allowed to redeem subject to window and reserve checks.
    function setBuybackActive(bool active) external {
        require(
            msg.sender == owner || msg.sender == buybackAdmin || _hasRole(SystemRoles.BUYBACK_ADMIN_ROLE, msg.sender),
            "owner/buyback admin only"
        );
        buybackActive = active;
        emit BuybackStatusUpdated(active);
    }

    /// @notice Queues a new buyback window behind the governance delay.
    /// @param newWindowStart Opening timestamp of the redemption window.
    /// @param newWindowEnd Closing timestamp of the redemption window.
    function setBuybackWindow(uint256 newWindowStart, uint256 newWindowEnd) external {
        require(
            msg.sender == owner || msg.sender == buybackAdmin || _hasRole(SystemRoles.BUYBACK_ADMIN_ROLE, msg.sender),
            "owner/buyback admin only"
        );
        _requireProposedBuybackWindow(newWindowStart, newWindowEnd);
        _queueWindowUpdate(pendingBuybackWindowUpdate, BUYBACK_WINDOW_UPDATE, newWindowStart, newWindowEnd);
    }

    function cancelBuybackWindowUpdate() external {
        require(
            msg.sender == owner || msg.sender == buybackAdmin || _hasRole(SystemRoles.BUYBACK_ADMIN_ROLE, msg.sender),
            "owner/buyback admin only"
        );
        _cancelWindowUpdate(pendingBuybackWindowUpdate, BUYBACK_WINDOW_UPDATE);
    }

    function executeBuybackWindowUpdate() external {
        uint256 previousWindowStart = buybackWindowStart;
        uint256 previousWindowEnd = buybackWindowEnd;
        (uint256 newWindowStart, uint256 newWindowEnd) =
            _consumeWindowUpdate(pendingBuybackWindowUpdate, BUYBACK_WINDOW_UPDATE);
        require((newWindowStart == 0 && newWindowEnd == 0) || block.timestamp < newWindowStart, "window stale");
        buybackWindowStart = newWindowStart;
        buybackWindowEnd = newWindowEnd;
        emit BuybackWindowUpdated(previousWindowStart, previousWindowEnd, newWindowStart, newWindowEnd);
    }

    /// @notice Queues a new minimum notice period required before a buyback window can open.
    /// @param newNoticePeriod Minimum notice period in seconds.
    function setMinimumBuybackNoticePeriod(uint256 newNoticePeriod) external {
        require(
            msg.sender == owner || msg.sender == buybackAdmin || _hasRole(SystemRoles.BUYBACK_ADMIN_ROLE, msg.sender),
            "owner/buyback admin only"
        );
        _queueUintUpdate(pendingMinimumNoticePeriodUpdate, MINIMUM_NOTICE_PERIOD_UPDATE, newNoticePeriod);
    }

    function cancelMinimumBuybackNoticePeriodUpdate() external {
        require(
            msg.sender == owner || msg.sender == buybackAdmin || _hasRole(SystemRoles.BUYBACK_ADMIN_ROLE, msg.sender),
            "owner/buyback admin only"
        );
        _cancelUintUpdate(pendingMinimumNoticePeriodUpdate, MINIMUM_NOTICE_PERIOD_UPDATE);
    }

    function executeMinimumBuybackNoticePeriodUpdate() external {
        uint256 previousNoticePeriod = minimumBuybackNoticePeriod;
        uint256 newNoticePeriod = _consumeUintUpdate(pendingMinimumNoticePeriodUpdate, MINIMUM_NOTICE_PERIOD_UPDATE);
        minimumBuybackNoticePeriod = newNoticePeriod;
        emit MinimumBuybackNoticePeriodUpdated(previousNoticePeriod, newNoticePeriod);
    }

    /// @notice Funds the buyback reserve with settlement tokens.
    /// @param amount Settlement-token amount to add to the reserve ledger.
    function fundBuybackReserve(uint256 amount) external nonReentrant {
        require(_protocolState() < 2, "protocol restricted");
        require(
            msg.sender == owner || msg.sender == reserveManager || _hasRole(SystemRoles.RESERVE_MANAGER_ROLE, msg.sender),
            "owner/reserve manager only"
        );
        require(!paused, "vault paused");
        require(!fundingFrozenForMigration, "funding frozen");
        require(amount > 0, "amount=0");
        uint256 balanceBefore = settlementTokenBalance();
        SETTLEMENT_TOKEN.safeTransferFrom(msg.sender, address(this), amount);
        uint256 balanceAfter = settlementTokenBalance();
        require(balanceAfter - balanceBefore == amount, "unsupported settlement token");
        buybackReserveBalance += amount;
        emit BuybackReserveFunded(msg.sender, amount);
    }

    /// @notice Queues a reserve withdrawal behind the governance delay.
    /// @param recipient Recipient of the reserve withdrawal.
    /// @param amount Reserve amount to withdraw.
    function withdrawBuybackReserve(address recipient, uint256 amount) external nonReentrant {
        require(_protocolState() == 0, "protocol restricted");
        require(
            msg.sender == owner || msg.sender == reserveManager || _hasRole(SystemRoles.RESERVE_MANAGER_ROLE, msg.sender),
            "owner/reserve manager only"
        );
        require(!paused, "vault paused");
        require(recipient != address(0), "recipient=0");
        require(amount > 0, "amount=0");
        require(buybackReserveBalance >= amount, "reserve");
        require(!reserveWithdrawalPending, "withdrawal pending");

        pendingReserveWithdrawalRecipient = recipient;
        pendingReserveWithdrawalAmount = amount;
        pendingReserveWithdrawalExecuteAfter = block.timestamp + governanceDelay;
        reserveWithdrawalPending = true;
        emit BuybackReserveWithdrawalQueued(recipient, amount, pendingReserveWithdrawalExecuteAfter);
    }

    function cancelBuybackReserveWithdrawal() external {
        require(
            msg.sender == owner || msg.sender == reserveManager || _hasRole(SystemRoles.RESERVE_MANAGER_ROLE, msg.sender),
            "owner/reserve manager only"
        );
        require(reserveWithdrawalPending, "no withdrawal pending");
        address recipient = pendingReserveWithdrawalRecipient;
        uint256 amount = pendingReserveWithdrawalAmount;
        _clearPendingReserveWithdrawal();
        emit BuybackReserveWithdrawalCancelled(recipient, amount);
    }

    /// @notice Executes a queued reserve withdrawal once the governance delay has elapsed.
    function executeBuybackReserveWithdrawal() external nonReentrant {
        require(_protocolState() == 0, "protocol restricted");
        require(
            msg.sender == owner || msg.sender == reserveManager || _hasRole(SystemRoles.RESERVE_MANAGER_ROLE, msg.sender),
            "owner/reserve manager only"
        );
        require(!paused, "vault paused");
        require(reserveWithdrawalPending, "no withdrawal pending");
        require(block.timestamp >= pendingReserveWithdrawalExecuteAfter, "governance delay");

        address recipient = pendingReserveWithdrawalRecipient;
        uint256 amount = pendingReserveWithdrawalAmount;
        require(buybackReserveBalance >= amount, "reserve");

        _clearPendingReserveWithdrawal();
        buybackReserveBalance -= amount;
        SETTLEMENT_TOKEN.safeTransfer(recipient, amount);
        emit BuybackReserveWithdrawn(recipient, amount);
    }

    /// @notice Quotes the settlement-token payout for redeeming a token amount.
    /// @param tokenAmount Token amount to redeem.
    /// @return payoutAmount Settlement-token payout at the current buyback price.
    function quoteBuyback(uint256 tokenAmount) public view returns (uint256 payoutAmount) {
        require(buybackPricePerToken > 0, "price=0");
        return (tokenAmount * buybackPricePerToken) / _tokenUnit();
    }

    /// @notice Reports whether the current block timestamp is inside the active buyback window.
    /// @return True when redemption is currently allowed by window timing.
    function isBuybackWindowOpen() public view returns (bool) {
        if (buybackWindowStart == 0 && buybackWindowEnd == 0) {
            return true;
        }

        return block.timestamp >= buybackWindowStart && block.timestamp <= buybackWindowEnd;
    }

    /// @notice Burns SVT from the caller and pays settlement tokens from the reserve.
    /// @param tokenAmount Token amount to redeem into settlement-token payout.
    /// @return payoutAmount Settlement-token amount transferred to the caller.
    function redeemToBuyback(uint256 tokenAmount) external nonReentrant returns (uint256 payoutAmount) {
        require(_protocolState() == 0, "protocol restricted");
        require(!paused, "vault paused");
        require(!redemptionFrozenForMigration, "redemption frozen");
        require(buybackActive, "buyback inactive");
        require(isBuybackWindowOpen(), "window closed");
        require(tokenAmount > 0, "amount=0");

        payoutAmount = quoteBuyback(tokenAmount);
        require(payoutAmount > 0, "payout=0");
        require(buybackReserveBalance >= payoutAmount, "reserve");
        // The ledger check and the physical-balance check are kept separate on purpose:
        // the reserve ledger expresses authorized buyback capacity, while the token
        // balance confirms that the vault still holds the corresponding settlement liquidity.
        require(settlementTokenBalance() >= payoutAmount, "vault liquidity");

        buybackReserveBalance -= payoutAmount;
        TOKEN.burnFrom(msg.sender, tokenAmount);
        SETTLEMENT_TOKEN.safeTransfer(msg.sender, payoutAmount);

        emit TokensRedeemed(msg.sender, tokenAmount, payoutAmount);
    }

    function setRecoveryDelay(uint256 newDelay) external onlyOwner {
        _setRecoveryDelay(newDelay);
    }

    function setMigrationFreeze(bool fundingFrozen, bool redemptionFrozen) external override {
        require(msg.sender == owner || msg.sender == migrationCoordinator, "owner/coordinator only");
        fundingFrozenForMigration = fundingFrozen;
        redemptionFrozenForMigration = redemptionFrozen;
        emit MigrationFreezeUpdated(fundingFrozen, redemptionFrozen);
    }

    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external onlyOwner {
        require(tokenAddress != address(SETTLEMENT_TOKEN), "protected token");
        _queueRecovery(tokenAddress, recipient, amount);
    }

    function cancelUnsupportedTokenRecovery() external onlyOwner {
        _cancelRecovery();
    }

    function executeUnsupportedTokenRecovery() external onlyOwner {
        (address tokenAddress, address recipient, uint256 amount) = _consumeRecovery();
        IERC20(tokenAddress).safeTransfer(recipient, amount);
    }

    function _tokenUnit() internal view returns (uint256) {
        return 10 ** TOKEN.decimals();
    }

    function _requireProposedBuybackWindow(uint256 newWindowStart, uint256 newWindowEnd) internal view {
        require((newWindowStart == 0 && newWindowEnd == 0) || (newWindowStart < newWindowEnd), "invalid window");
        if (newWindowStart != 0 || newWindowEnd != 0) {
            require(newWindowStart >= block.timestamp + minimumBuybackNoticePeriod, "notice too short");
        }
    }

    function _clearPendingReserveWithdrawal() internal {
        pendingReserveWithdrawalRecipient = address(0);
        pendingReserveWithdrawalAmount = 0;
        pendingReserveWithdrawalExecuteAfter = 0;
        reserveWithdrawalPending = false;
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
}
