// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {IProtocolLifecycleController} from "./interfaces/IProtocolLifecycleController.sol";
import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {IPrimaryIssuancePoolMigrationControl} from "./interfaces/IMigrationControl.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {SafeTransferLib} from "./utils/SafeTransferLib.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";
import {TimelockedRecovery} from "./utils/TimelockedRecovery.sol";

contract PrimaryIssuancePool is Owned, ReentrancyGuard, TimelockedRecovery, IPrimaryIssuancePoolMigrationControl {
    using SafeTransferLib for IERC20;

    IERC20 private immutable SALE_TOKEN;
    IERC20 private immutable PAYMENT_TOKEN;
    uint256 private immutable SALE_TOKEN_UNIT;

    address public proceedsRecipient;
    uint256 public pricePerToken;
    bool public saleClosed;
    bool public migrationSaleCloseLocked;
    uint256 public totalPaymentsCollected;
    uint256 public totalTokensSold;
    address public saleAdmin;
    address public emergencyGuardian;
    address public roleManager;
    address public lifecycleController;
    address public migrationCoordinator;
    bool public investorEligibilityEnforced;

    event ProceedsRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
    event PriceUpdated(uint256 previousPrice, uint256 newPrice);
    event SaleStatusUpdated(bool saleClosed);
    event SaleAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event EmergencyGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
    event MigrationCoordinatorUpdated(address indexed previousCoordinator, address indexed newCoordinator);
    event MigrationSaleCloseLockUpdated(bool locked);
    event InvestorEligibilityEnforcementUpdated(bool enabled);
    event TokensPurchased(address indexed buyer, address indexed recipient, uint256 paymentAmount, uint256 tokenAmount);
    event UnsoldInventoryWithdrawn(address indexed recipient, uint256 amount);
    constructor(
        address initialOwner,
        address saleTokenAddress,
        address paymentTokenAddress,
        address initialProceedsRecipient,
        uint256 initialPricePerToken
    ) Owned(initialOwner) {
        require(saleTokenAddress != address(0), "saleToken=0");
        require(paymentTokenAddress != address(0), "paymentToken=0");
        require(initialProceedsRecipient != address(0), "recipient=0");
        require(initialPricePerToken > 0, "price=0");

        SALE_TOKEN = IERC20(saleTokenAddress);
        PAYMENT_TOKEN = IERC20(paymentTokenAddress);
        uint8 tokenDecimals = SALE_TOKEN.decimals();
        require(tokenDecimals <= 77, "decimals too large");
        SALE_TOKEN_UNIT = 10 ** tokenDecimals;
        proceedsRecipient = initialProceedsRecipient;
        pricePerToken = initialPricePerToken;
    }

    function saleToken() public view returns (IERC20) {
        return SALE_TOKEN;
    }

    function paymentToken() public view returns (IERC20) {
        return PAYMENT_TOKEN;
    }

    function saleTokenUnit() public view returns (uint256) {
        return SALE_TOKEN_UNIT;
    }

    function quoteTokens(uint256 paymentAmount) public view returns (uint256) {
        require(pricePerToken > 0, "price=0");
        return (paymentAmount * SALE_TOKEN_UNIT) / pricePerToken;
    }

    function quotePayment(uint256 tokenAmount) public view returns (uint256) {
        require(pricePerToken > 0, "price=0");
        return _ceilDiv(tokenAmount * pricePerToken, SALE_TOKEN_UNIT);
    }

    function setSaleAdmin(address newAdmin) external onlyOwner {
        emit SaleAdminUpdated(saleAdmin, newAdmin);
        saleAdmin = newAdmin;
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

    function setInvestorEligibilityEnforced(bool enabled) external {
        require(
            msg.sender == owner || _hasRole(SystemRoles.ALLOWLIST_ADMIN_ROLE, msg.sender),
            "owner/allowlist admin only"
        );
        if (enabled) {
            require(roleManager != address(0), "role manager not set");
        }
        investorEligibilityEnforced = enabled;
        emit InvestorEligibilityEnforcementUpdated(enabled);
    }

    function setEmergencyGuardian(address newGuardian) external onlyOwner {
        emit EmergencyGuardianUpdated(emergencyGuardian, newGuardian);
        emergencyGuardian = newGuardian;
    }

    function remainingInventory() external view returns (uint256) {
        return SALE_TOKEN.balanceOf(address(this));
    }

    function purchase(uint256 paymentAmount, address recipient) external nonReentrant returns (uint256 tokenAmount) {
        require(paymentAmount > 0, "amount=0");

        tokenAmount = quoteTokens(paymentAmount);
        require(tokenAmount > 0, "tokenAmount=0");

        _processPurchase(msg.sender, recipient, paymentAmount, tokenAmount);
    }

    function purchaseExactTokens(uint256 tokenAmount, address recipient)
        external
        nonReentrant
        returns (uint256 paymentAmount)
    {
        require(tokenAmount > 0, "tokenAmount=0");
        paymentAmount = quotePayment(tokenAmount);

        _processPurchase(msg.sender, recipient, paymentAmount, tokenAmount);
    }

    function setProceedsRecipient(address newRecipient) external {
        require(
            msg.sender == owner || msg.sender == saleAdmin || _hasRole(SystemRoles.SALE_ADMIN_ROLE, msg.sender),
            "owner/sale admin only"
        );
        require(newRecipient != address(0), "recipient=0");
        emit ProceedsRecipientUpdated(proceedsRecipient, newRecipient);
        proceedsRecipient = newRecipient;
    }

    function setPricePerToken(uint256 newPricePerToken) external {
        require(
            msg.sender == owner || msg.sender == saleAdmin || _hasRole(SystemRoles.SALE_ADMIN_ROLE, msg.sender),
            "owner/sale admin only"
        );
        require(newPricePerToken > 0, "price=0");
        emit PriceUpdated(pricePerToken, newPricePerToken);
        pricePerToken = newPricePerToken;
    }

    function setSaleClosed(bool closed) external {
        if (closed) {
            require(
                msg.sender == owner || msg.sender == saleAdmin || msg.sender == emergencyGuardian
                    || _hasRole(SystemRoles.SALE_ADMIN_ROLE, msg.sender)
                    || _hasRole(SystemRoles.SALE_GUARDIAN_ROLE, msg.sender),
                "owner/admin/guardian only"
            );
        } else {
            require(
                msg.sender == owner || msg.sender == saleAdmin || msg.sender == lifecycleController
                    || _hasRole(SystemRoles.SALE_ADMIN_ROLE, msg.sender),
                "owner/sale admin only"
            );
            require(!migrationSaleCloseLocked, "migration close locked");
        }

        saleClosed = closed;
        emit SaleStatusUpdated(closed);
    }

    function setMigrationSaleClosed(bool closed) external override {
        require(msg.sender == owner || msg.sender == migrationCoordinator, "owner/coordinator only");
        if (msg.sender == migrationCoordinator) {
            require(closed, "coordinator close only");
        }
        migrationSaleCloseLocked = closed;
        saleClosed = closed;
        emit MigrationSaleCloseLockUpdated(closed);
        emit SaleStatusUpdated(closed);
    }

    function withdrawUnsoldInventory(address recipient, uint256 amount) external onlyOwner {
        require(recipient != address(0), "recipient=0");
        require(amount > 0, "amount=0");
        SALE_TOKEN.safeTransfer(recipient, amount);

        emit UnsoldInventoryWithdrawn(recipient, amount);
    }

    function setRecoveryDelay(uint256 newDelay) external onlyOwner {
        _setRecoveryDelay(newDelay);
    }

    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external onlyOwner {
        require(tokenAddress != address(SALE_TOKEN), "protected token");
        require(tokenAddress != address(PAYMENT_TOKEN), "protected token");
        _queueRecovery(tokenAddress, recipient, amount);
    }

    function cancelUnsupportedTokenRecovery() external onlyOwner {
        _cancelRecovery();
    }

    function executeUnsupportedTokenRecovery() external onlyOwner {
        (address tokenAddress, address recipient, uint256 amount) = _consumeRecovery();
        IERC20(tokenAddress).safeTransfer(recipient, amount);
    }

    function _processPurchase(address buyer, address recipient, uint256 paymentAmount, uint256 tokenAmount) internal {
        require(_protocolState() == 0, "protocol restricted");
        require(!saleClosed, "sale closed");
        require(recipient != address(0), "recipient=0");
        if (investorEligibilityEnforced) {
            require(_isEligibleInvestor(buyer), "buyer not eligible");
            require(_isEligibleInvestor(recipient), "recipient not eligible");
        }
        require(SALE_TOKEN.balanceOf(address(this)) >= tokenAmount, "insufficient inventory");
        uint256 paymentBalanceBefore = PAYMENT_TOKEN.balanceOf(address(this));
        PAYMENT_TOKEN.safeTransferFrom(buyer, address(this), paymentAmount);
        uint256 paymentBalanceAfter = PAYMENT_TOKEN.balanceOf(address(this));
        require(paymentBalanceAfter - paymentBalanceBefore == paymentAmount, "unsupported payment token");
        PAYMENT_TOKEN.safeTransfer(proceedsRecipient, paymentAmount);
        SALE_TOKEN.safeTransfer(recipient, tokenAmount);

        totalPaymentsCollected += paymentAmount;
        totalTokensSold += tokenAmount;

        emit TokensPurchased(buyer, recipient, paymentAmount, tokenAmount);
    }

    function _ceilDiv(uint256 left, uint256 right) internal pure returns (uint256) {
        return left == 0 ? 0 : ((left - 1) / right) + 1;
    }

    function _hasRole(bytes32 role, address account) internal view returns (bool) {
        return roleManager != address(0) && IRoleManager(roleManager).hasRole(role, account);
    }

    function _isEligibleInvestor(address account) internal view returns (bool) {
        return _hasRole(SystemRoles.ALLOWLIST_BYPASS_ROLE, account)
            || _hasRole(SystemRoles.ELIGIBLE_INVESTOR_ROLE, account);
    }

    function _protocolState() internal view returns (uint8 state) {
        if (lifecycleController == address(0)) {
            return 0;
        }

        return IProtocolLifecycleController(lifecycleController).protocolState();
    }
}
