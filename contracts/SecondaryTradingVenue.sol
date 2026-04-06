// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {IProtocolLifecycleController} from "./interfaces/IProtocolLifecycleController.sol";
import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {ISecondaryTradingVenueMigrationControl} from "./interfaces/IMigrationControl.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {SafeTransferLib} from "./utils/SafeTransferLib.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";
import {TimelockedRecovery} from "./utils/TimelockedRecovery.sol";

/// @title Secondary Trading Venue
/// @notice Escrow-based listing venue for secondary SVT transfers settled in an ERC-20 asset.
/// @dev Listed venue inventory remains explicit on-chain so it can be excluded from holder claims when configured.
contract SecondaryTradingVenue is Owned, ReentrancyGuard, TimelockedRecovery, ISecondaryTradingVenueMigrationControl {
    using SafeTransferLib for IERC20;

    struct Listing {
        address seller;
        address proceedsRecipient;
        uint256 unitPrice;
        uint256 amountRemaining;
        uint256 expiry;
        bool active;
    }

    IERC20 private immutable PRODUCT_TOKEN;
    IERC20 private immutable SETTLEMENT_TOKEN;
    uint256 private immutable PRODUCT_TOKEN_UNIT;

    address public marketAdmin;
    address public emergencyGuardian;
    address public roleManager;
    address public lifecycleController;
    address public migrationCoordinator;
    bool public marketClosed;
    bool public migrationMarketCloseLocked;
    uint256 public nextListingId;
    uint256 public activeListingInventory;
    uint256 public totalTokenVolume;
    uint256 public totalSettlementVolume;

    mapping(uint256 => Listing) private _listings;

    event MarketAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event EmergencyGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
    event MigrationCoordinatorUpdated(address indexed previousCoordinator, address indexed newCoordinator);
    event MigrationMarketCloseLockUpdated(bool locked);
    event MarketStatusUpdated(bool marketClosed);
    event ListingCreated(
        uint256 indexed listingId,
        address indexed seller,
        address indexed proceedsRecipient,
        uint256 tokenAmount,
        uint256 unitPrice,
        uint256 expiry
    );
    event ListingPriceUpdated(uint256 indexed listingId, uint256 previousUnitPrice, uint256 newUnitPrice);
    event ListingExpiryUpdated(uint256 indexed listingId, uint256 previousExpiry, uint256 newExpiry);
    event ListingCancelled(uint256 indexed listingId, address indexed seller, uint256 unsoldAmount);
    event ListingExpired(uint256 indexed listingId, address indexed caller, address indexed seller, uint256 unsoldAmount);
    event ListingPurchased(
        uint256 indexed listingId,
        address indexed buyer,
        address indexed recipient,
        uint256 tokenAmount,
        uint256 settlementAmount
    );
    event UntrackedProductInventoryRecovered(address indexed recipient, uint256 amount);

    /// @notice Deploys the custodial secondary-market venue for a product and settlement token pair.
    /// @param initialOwner Owner with authority over market controls and recovery actions.
    /// @param productTokenAddress Product token listed on the venue.
    /// @param settlementTokenAddress Settlement token used to pay sellers.
    constructor(address initialOwner, address productTokenAddress, address settlementTokenAddress) Owned(initialOwner) {
        require(productTokenAddress != address(0), "product token=0");
        require(settlementTokenAddress != address(0), "settlement token=0");

        PRODUCT_TOKEN = IERC20(productTokenAddress);
        SETTLEMENT_TOKEN = IERC20(settlementTokenAddress);
        uint8 tokenDecimals = PRODUCT_TOKEN.decimals();
        require(tokenDecimals <= 77, "decimals too large");
        PRODUCT_TOKEN_UNIT = 10 ** tokenDecimals;
    }

    /// @notice Returns the product token listed on the venue.
    /// @return The ERC-20 product token instance.
    function productToken() public view returns (IERC20) {
        return PRODUCT_TOKEN;
    }

    /// @notice Returns the settlement token used to pay sellers.
    /// @return The ERC-20 settlement token instance.
    function settlementToken() public view returns (IERC20) {
        return SETTLEMENT_TOKEN;
    }

    /// @notice Returns the base unit used to convert between whole-token prices and token amounts.
    /// @return Product token unit derived from token decimals.
    function productTokenUnit() public view returns (uint256) {
        return PRODUCT_TOKEN_UNIT;
    }

    /// @notice Returns the stored state for a listing.
    /// @param listingId Listing identifier to inspect.
    /// @return seller Listing seller.
    /// @return proceedsRecipient Recipient of settlement-token proceeds.
    /// @return unitPrice Price per whole token unit.
    /// @return amountRemaining Unsold token amount still in escrow.
    /// @return expiry Optional listing expiry timestamp.
    /// @return active True when the listing is still active.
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
        )
    {
        Listing storage listing = _listings[listingId];
        return (
            listing.seller,
            listing.proceedsRecipient,
            listing.unitPrice,
            listing.amountRemaining,
            listing.expiry,
            listing.active
        );
    }

    function productTokenBalance() public view returns (uint256) {
        return PRODUCT_TOKEN.balanceOf(address(this));
    }

    function settlementTokenBalance() public view returns (uint256) {
        return SETTLEMENT_TOKEN.balanceOf(address(this));
    }

    function isListingExpired(uint256 listingId) public view returns (bool) {
        Listing storage listing = _listings[listingId];
        return listing.active && listing.expiry != 0 && block.timestamp > listing.expiry;
    }

    /// @notice Quotes the settlement-token payment required for a listing purchase.
    /// @param listingId Listing identifier being purchased from.
    /// @param tokenAmount Token amount to purchase.
    /// @return Settlement-token amount owed for the purchase.
    function quotePurchase(uint256 listingId, uint256 tokenAmount) public view returns (uint256) {
        Listing storage listing = _listings[listingId];
        require(listing.active, "listing inactive");
        require(tokenAmount > 0, "tokenAmount=0");
        require(tokenAmount <= listing.amountRemaining, "insufficient listed amount");
        return _ceilDiv(tokenAmount * listing.unitPrice, PRODUCT_TOKEN_UNIT);
    }

    function setMarketAdmin(address newAdmin) external onlyOwner {
        emit MarketAdminUpdated(marketAdmin, newAdmin);
        marketAdmin = newAdmin;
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

    function setEmergencyGuardian(address newGuardian) external onlyOwner {
        emit EmergencyGuardianUpdated(emergencyGuardian, newGuardian);
        emergencyGuardian = newGuardian;
    }

    /// @notice Opens or closes the venue in response to operational or lifecycle needs.
    /// @param closed True to close the venue, false to reopen it when permitted.
    function setMarketClosed(bool closed) external {
        if (closed) {
            require(
                msg.sender == owner || msg.sender == marketAdmin || msg.sender == emergencyGuardian
                    || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender)
                    || _hasRole(SystemRoles.MARKET_GUARDIAN_ROLE, msg.sender),
                "owner/admin/guardian only"
            );
        } else {
            require(
                msg.sender == owner || msg.sender == marketAdmin || msg.sender == lifecycleController
                    || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender),
                "owner/market admin only"
            );
            require(!migrationMarketCloseLocked, "migration close locked");
        }

        marketClosed = closed;
        emit MarketStatusUpdated(closed);
    }

    function setMigrationMarketClosed(bool closed) external override {
        require(msg.sender == owner || msg.sender == migrationCoordinator, "owner/coordinator only");
        if (msg.sender == migrationCoordinator) {
            require(closed, "coordinator close only");
        }
        migrationMarketCloseLocked = closed;
        marketClosed = closed;
        emit MigrationMarketCloseLockUpdated(closed);
        emit MarketStatusUpdated(closed);
    }

    /// @notice Creates a secondary listing by escrowing already issued SVT inventory.
    /// @param tokenAmount Token amount to list for sale.
    /// @param unitPrice Settlement-token price per whole token unit.
    /// @param expiry Optional listing expiry timestamp, or zero for no expiry.
    /// @param proceedsRecipient Recipient of settlement-token proceeds.
    /// @return listingId Newly created listing identifier.
    function createListing(uint256 tokenAmount, uint256 unitPrice, uint256 expiry, address proceedsRecipient)
        external
        nonReentrant
        returns (uint256 listingId)
    {
        require(_protocolState() == 0, "protocol restricted");
        require(!marketClosed, "market closed");
        require(tokenAmount > 0, "tokenAmount=0");
        require(unitPrice > 0, "unitPrice=0");
        require(proceedsRecipient != address(0), "recipient=0");
        require(expiry == 0 || expiry > block.timestamp, "invalid expiry");

        uint256 tokenBalanceBefore = PRODUCT_TOKEN.balanceOf(address(this));
        PRODUCT_TOKEN.safeTransferFrom(msg.sender, address(this), tokenAmount);
        uint256 tokenBalanceAfter = PRODUCT_TOKEN.balanceOf(address(this));
        require(tokenBalanceAfter - tokenBalanceBefore == tokenAmount, "unsupported product token");

        listingId = ++nextListingId;
        _listings[listingId] = Listing({
            seller: msg.sender,
            proceedsRecipient: proceedsRecipient,
            unitPrice: unitPrice,
            amountRemaining: tokenAmount,
            expiry: expiry,
            active: true
        });

        activeListingInventory += tokenAmount;

        emit ListingCreated(listingId, msg.sender, proceedsRecipient, tokenAmount, unitPrice, expiry);
    }

    /// @notice Updates the unit price of an active listing.
    /// @param listingId Listing identifier to update.
    /// @param newUnitPrice Replacement price per whole token unit.
    function updateListingPrice(uint256 listingId, uint256 newUnitPrice) external {
        require(_protocolState() == 0, "protocol restricted");
        Listing storage listing = _listings[listingId];
        require(msg.sender == listing.seller, "seller only");
        require(listing.active, "listing inactive");
        require(newUnitPrice > 0, "unitPrice=0");

        emit ListingPriceUpdated(listingId, listing.unitPrice, newUnitPrice);
        listing.unitPrice = newUnitPrice;
    }

    /// @notice Updates the expiry of an active listing.
    /// @param listingId Listing identifier to update.
    /// @param newExpiry New expiry timestamp, or zero for no expiry.
    function updateListingExpiry(uint256 listingId, uint256 newExpiry) external {
        require(_protocolState() == 0, "protocol restricted");
        Listing storage listing = _listings[listingId];
        require(msg.sender == listing.seller, "seller only");
        require(listing.active, "listing inactive");
        require(newExpiry == 0 || newExpiry > block.timestamp, "invalid expiry");

        emit ListingExpiryUpdated(listingId, listing.expiry, newExpiry);
        listing.expiry = newExpiry;
    }

    /// @notice Cancels an active listing and returns any unsold inventory to the seller.
    /// @param listingId Listing identifier to cancel.
    function cancelListing(uint256 listingId) external nonReentrant {
        Listing storage listing = _listings[listingId];
        require(listing.active, "listing inactive");
        require(
            msg.sender == listing.seller || ((msg.sender == owner || msg.sender == marketAdmin) && marketClosed),
            "seller or closed-market admin only"
        );

        uint256 unsoldAmount = _closeListing(listing);
        PRODUCT_TOKEN.safeTransfer(listing.seller, unsoldAmount);

        emit ListingCancelled(listingId, listing.seller, unsoldAmount);
    }

    /// @notice Closes an expired listing and returns unsold inventory to the seller.
    /// @param listingId Listing identifier to close.
    function closeExpiredListing(uint256 listingId) external nonReentrant {
        Listing storage listing = _listings[listingId];
        require(listing.active, "listing inactive");
        require(listing.expiry != 0 && block.timestamp > listing.expiry, "listing not expired");

        uint256 unsoldAmount = _closeListing(listing);
        PRODUCT_TOKEN.safeTransfer(listing.seller, unsoldAmount);

        emit ListingExpired(listingId, msg.sender, listing.seller, unsoldAmount);
    }

    /// @notice Purchases listed inventory and routes settlement directly to the seller's proceeds recipient.
    /// @param listingId Listing identifier to purchase from.
    /// @param tokenAmount Token amount to purchase.
    /// @param recipient Recipient of the purchased product tokens.
    /// @return settlementAmount Settlement-token amount paid to the seller's proceeds recipient.
    function purchase(uint256 listingId, uint256 tokenAmount, address recipient)
        external
        nonReentrant
        returns (uint256 settlementAmount)
    {
        require(_protocolState() == 0, "protocol restricted");
        require(!marketClosed, "market closed");
        require(recipient != address(0), "recipient=0");

        Listing storage listing = _listings[listingId];
        require(listing.active, "listing inactive");
        require(listing.expiry == 0 || block.timestamp <= listing.expiry, "listing expired");

        settlementAmount = quotePurchase(listingId, tokenAmount);

        uint256 settlementBalanceBefore = SETTLEMENT_TOKEN.balanceOf(listing.proceedsRecipient);
        SETTLEMENT_TOKEN.safeTransferFrom(msg.sender, listing.proceedsRecipient, settlementAmount);
        uint256 settlementBalanceAfter = SETTLEMENT_TOKEN.balanceOf(listing.proceedsRecipient);
        require(settlementBalanceAfter - settlementBalanceBefore == settlementAmount, "unsupported settlement token");

        PRODUCT_TOKEN.safeTransfer(recipient, tokenAmount);

        listing.amountRemaining -= tokenAmount;
        activeListingInventory -= tokenAmount;
        if (listing.amountRemaining == 0) {
            listing.active = false;
        }

        totalTokenVolume += tokenAmount;
        totalSettlementVolume += settlementAmount;

        emit ListingPurchased(listingId, msg.sender, recipient, tokenAmount, settlementAmount);
    }

    function setRecoveryDelay(uint256 newDelay) external onlyOwner {
        _setRecoveryDelay(newDelay);
    }

    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external onlyOwner {
        require(tokenAddress != address(PRODUCT_TOKEN), "protected token");
        _queueRecovery(tokenAddress, recipient, amount);
    }

    function cancelUnsupportedTokenRecovery() external onlyOwner {
        _cancelRecovery();
    }

    function executeUnsupportedTokenRecovery() external onlyOwner {
        (address tokenAddress, address recipient, uint256 amount) = _consumeRecovery();
        IERC20(tokenAddress).safeTransfer(recipient, amount);
    }

    /// @notice Recovers product inventory held by the venue that is not tied to active listings.
    /// @param recipient Recipient of the recovered inventory.
    /// @param amount Untracked inventory amount to recover.
    function recoverUntrackedProductInventory(address recipient, uint256 amount) external onlyOwner nonReentrant {
        require(recipient != address(0), "recipient=0");
        uint256 productBalance = PRODUCT_TOKEN.balanceOf(address(this));
        require(productBalance >= activeListingInventory, "inventory accounting");
        uint256 untrackedInventory = productBalance - activeListingInventory;
        require(amount > 0 && amount <= untrackedInventory, "untracked inventory");

        PRODUCT_TOKEN.safeTransfer(recipient, amount);
        emit UntrackedProductInventoryRecovered(recipient, amount);
    }

    function _ceilDiv(uint256 left, uint256 right) internal pure returns (uint256) {
        return left == 0 ? 0 : ((left - 1) / right) + 1;
    }

    function _closeListing(Listing storage listing) internal returns (uint256 unsoldAmount) {
        unsoldAmount = listing.amountRemaining;
        listing.amountRemaining = 0;
        listing.active = false;
        activeListingInventory -= unsoldAmount;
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
