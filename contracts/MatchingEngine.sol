// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {IProtocolLifecycleController} from "./interfaces/IProtocolLifecycleController.sol";
import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {IMatchingEngineMigrationControl} from "./interfaces/IMigrationControl.sol";
import {MarketRiskControls} from "./MarketRiskControls.sol";
import {SettlementRouter} from "./SettlementRouter.sol";
import {SignedOrderBook} from "./SignedOrderBook.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";
import {MarketTypes} from "./utils/MarketTypes.sol";

/// @title Matching Engine
/// @notice Executes signed maker-taker trades for the non-custodial SVT market stack.
/// @dev Order validation lives in `SignedOrderBook` and settlement transfer logic lives in `SettlementRouter`.
contract MatchingEngine is Owned, ReentrancyGuard, IMatchingEngineMigrationControl {
    uint256 public constant BPS_SCALE = 10_000;

    struct ExecutionContext {
        address seller;
        address buyer;
        address productRecipient;
        address settlementRecipient;
        uint256 sellerFeeAmount;
        uint256 buyerFeeAmount;
        uint256 makerFeeAmountForEvent;
        uint256 takerFeeAmountForEvent;
    }

    SignedOrderBook public immutable ORDER_BOOK;
    SettlementRouter public immutable SETTLEMENT_ROUTER;
    MarketRiskControls public immutable RISK_CONTROLS;

    address public marketAdmin;
    address public emergencyGuardian;
    address public roleManager;
    address public lifecycleController;
    address public migrationCoordinator;
    address public feeRecipient;
    bool public marketClosed;
    bool public migrationMarketCloseLocked;
    uint256 public makerFeeBps;
    uint256 public takerFeeBps;
    uint256 public totalMatchedTokenVolume;
    uint256 public totalMatchedSettlementVolume;

    event MarketAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event EmergencyGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
    event MigrationCoordinatorUpdated(address indexed previousCoordinator, address indexed newCoordinator);
    event MigrationMarketCloseLockUpdated(bool locked);
    event FeeRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
    event FeeModelUpdated(uint256 previousMakerFeeBps, uint256 newMakerFeeBps, uint256 previousTakerFeeBps, uint256 newTakerFeeBps);
    event MarketStatusUpdated(bool marketClosed);
    event OrderMatched(
        bytes32 indexed orderHash,
        address indexed maker,
        address indexed taker,
        MarketTypes.Side side,
        uint256 tokenAmount,
        uint256 grossSettlementAmount,
        uint256 makerFeeAmount,
        uint256 takerFeeAmount,
        address productRecipient,
        address settlementRecipient
    );

    /// @notice Deploys the matching engine for a specific signed-order market stack.
    /// @param initialOwner Owner with authority over market policy and lifecycle wiring.
    /// @param orderBookAddress Signed-order registry used for order validation and fill tracking.
    /// @param settlementRouterAddress Settlement router used to move product and settlement tokens.
    /// @param riskControlsAddress Market-risk policy module used at execution time.
    /// @param initialFeeRecipient Recipient of maker and taker fees.
    constructor(
        address initialOwner,
        address orderBookAddress,
        address settlementRouterAddress,
        address riskControlsAddress,
        address initialFeeRecipient
    ) Owned(initialOwner) {
        require(orderBookAddress != address(0), "order book=0");
        require(settlementRouterAddress != address(0), "router=0");
        require(riskControlsAddress != address(0), "risk controls=0");

        ORDER_BOOK = SignedOrderBook(orderBookAddress);
        SETTLEMENT_ROUTER = SettlementRouter(settlementRouterAddress);
        RISK_CONTROLS = MarketRiskControls(riskControlsAddress);
        feeRecipient = initialFeeRecipient;
    }

    function setMarketAdmin(address newAdmin) external onlyOwner {
        emit MarketAdminUpdated(marketAdmin, newAdmin);
        marketAdmin = newAdmin;
    }

    function setEmergencyGuardian(address newGuardian) external onlyOwner {
        emit EmergencyGuardianUpdated(emergencyGuardian, newGuardian);
        emergencyGuardian = newGuardian;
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

    function setFeeRecipient(address newFeeRecipient) external onlyOwner {
        emit FeeRecipientUpdated(feeRecipient, newFeeRecipient);
        feeRecipient = newFeeRecipient;
    }

    /// @notice Updates the maker and taker fee model within the risk-control ceiling.
    /// @param newMakerFeeBps Maker fee in basis points.
    /// @param newTakerFeeBps Taker fee in basis points.
    function setFeeModel(uint256 newMakerFeeBps, uint256 newTakerFeeBps) external {
        require(
            msg.sender == owner || msg.sender == marketAdmin || _hasRole(SystemRoles.MARKET_ADMIN_ROLE, msg.sender),
            "owner/admin only"
        );
        require(newMakerFeeBps <= RISK_CONTROLS.maxProtocolFeeBps(), "maker fee above max");
        require(newTakerFeeBps <= RISK_CONTROLS.maxProtocolFeeBps(), "taker fee above max");

        emit FeeModelUpdated(makerFeeBps, newMakerFeeBps, takerFeeBps, newTakerFeeBps);
        makerFeeBps = newMakerFeeBps;
        takerFeeBps = newTakerFeeBps;
    }

    /// @notice Opens or closes the signed-order market in response to operational or lifecycle needs.
    /// @param closed True to close the market, false to reopen it when permitted.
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
                "owner/admin only"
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

    /// @notice Quotes settlement notional and fee amounts for a prospective execution.
    /// @param order Maker order to quote against.
    /// @param tokenAmount Token amount to execute.
    /// @return grossSettlementAmount Settlement notional before fees.
    /// @return makerFeeAmount Fee charged to the maker side.
    /// @return takerFeeAmount Fee charged to the taker side.
    function quoteExecution(MarketTypes.MakerOrder calldata order, uint256 tokenAmount)
        external
        view
        returns (uint256 grossSettlementAmount, uint256 makerFeeAmount, uint256 takerFeeAmount)
    {
        grossSettlementAmount = _quoteSettlementAmount(order.productToken, tokenAmount, order.limitPrice);
        makerFeeAmount = (grossSettlementAmount * makerFeeBps) / BPS_SCALE;
        takerFeeAmount = (grossSettlementAmount * takerFeeBps) / BPS_SCALE;
    }

    /// @notice Executes a maker-taker trade through the order book and settlement router.
    /// @param order Maker order being executed.
    /// @param signature Maker signature over the order.
    /// @param tokenAmount Token amount to trade.
    /// @param takerLimitPrice Taker-side protection price.
    /// @param productRecipient Recipient of the purchased product tokens.
    /// @param settlementRecipient Recipient of settlement proceeds when the taker is selling.
    /// @return orderHash Hash of the matched order.
    /// @return grossSettlementAmount Settlement notional before fees.
    /// @return buyerTotalOutflow Total settlement-token outflow charged to the buyer.
    function executeOrder(
        MarketTypes.MakerOrder calldata order,
        bytes calldata signature,
        uint256 tokenAmount,
        uint256 takerLimitPrice,
        address productRecipient,
        address settlementRecipient
    ) external nonReentrant returns (bytes32 orderHash, uint256 grossSettlementAmount, uint256 buyerTotalOutflow) {
        address taker = msg.sender;
        _validateExecution(order, tokenAmount, takerLimitPrice, taker);
        (orderHash,,) = ORDER_BOOK.consumeOrderFill(order, signature, tokenAmount);
        grossSettlementAmount = _quoteSettlementAmount(order.productToken, tokenAmount, order.limitPrice);

        ExecutionContext memory context =
            _buildExecutionContext(order, grossSettlementAmount, takerLimitPrice, productRecipient, settlementRecipient, taker);

        buyerTotalOutflow = _settleExecution(order, context, tokenAmount, grossSettlementAmount);

        totalMatchedTokenVolume += tokenAmount;
        totalMatchedSettlementVolume += grossSettlementAmount;

        _emitOrderMatched(orderHash, order, taker, tokenAmount, grossSettlementAmount, context);
    }

    function _quoteSettlementAmount(address productTokenAddress, uint256 tokenAmount, uint256 unitPrice)
        internal
        view
        returns (uint256)
    {
        uint8 productDecimals = IERC20(productTokenAddress).decimals();
        require(productDecimals <= 77, "decimals too large");
        return _ceilDiv(tokenAmount * unitPrice, 10 ** productDecimals);
    }

    function _ceilDiv(uint256 numerator, uint256 denominator) internal pure returns (uint256) {
        require(denominator != 0, "division by zero");
        if (numerator == 0) {
            return 0;
        }

        return ((numerator - 1) / denominator) + 1;
    }

    function _hasRole(bytes32 role, address account) internal view returns (bool) {
        return roleManager != address(0) && IRoleManager(roleManager).hasRole(role, account);
    }

    function _settleExecution(
        MarketTypes.MakerOrder calldata order,
        ExecutionContext memory context,
        uint256 tokenAmount,
        uint256 grossSettlementAmount
    ) internal returns (uint256 buyerTotalOutflow) {
        (, buyerTotalOutflow) = SETTLEMENT_ROUTER.settleMatchedOrder(
            SettlementRouter.SettlementInstruction({
                productTokenAddress: order.productToken,
                settlementTokenAddress: order.settlementToken,
                seller: context.seller,
                buyer: context.buyer,
                productRecipient: context.productRecipient,
                settlementRecipient: context.settlementRecipient,
                feeRecipient: feeRecipient,
                tokenAmount: tokenAmount,
                grossSettlementAmount: grossSettlementAmount,
                sellerFeeAmount: context.sellerFeeAmount,
                buyerFeeAmount: context.buyerFeeAmount
            })
        );
    }

    function _emitOrderMatched(
        bytes32 orderHash,
        MarketTypes.MakerOrder calldata order,
        address taker,
        uint256 tokenAmount,
        uint256 grossSettlementAmount,
        ExecutionContext memory context
    ) internal {
        emit OrderMatched(
            orderHash,
            order.maker,
            taker,
            order.side,
            tokenAmount,
            grossSettlementAmount,
            context.makerFeeAmountForEvent,
            context.takerFeeAmountForEvent,
            context.productRecipient,
            context.settlementRecipient
        );
    }

    function _validateExecution(
        MarketTypes.MakerOrder calldata order,
        uint256 tokenAmount,
        uint256 takerLimitPrice,
        address taker
    ) internal view {
        require(_protocolState() == 0, "protocol restricted");
        require(!marketClosed, "market closed");
        require(!RISK_CONTROLS.tradingHalted(), "trading halted");
        require(tokenAmount > 0, "tokenAmount=0");
        require(takerLimitPrice > 0, "taker limit=0");
        require(RISK_CONTROLS.settlementAssetAllowed(order.settlementToken), "unsupported settlement asset");
        require(!RISK_CONTROLS.invalidOrderClass(order.orderClass), "invalid order class");
        require(makerFeeBps <= order.maxFeeBps, "maker fee above order max");
        require(
            makerFeeBps <= RISK_CONTROLS.maxProtocolFeeBps() && takerFeeBps <= RISK_CONTROLS.maxProtocolFeeBps(),
            "fee above risk max"
        );
        if (order.authorizedTaker != address(0)) {
            require(order.authorizedTaker == taker, "unauthorised taker");
        }
    }

    function _buildExecutionContext(
        MarketTypes.MakerOrder calldata order,
        uint256 grossSettlementAmount,
        uint256 takerLimitPrice,
        address productRecipient,
        address settlementRecipient,
        address taker
    ) internal view returns (ExecutionContext memory context) {
        uint256 makerFeeAmount = (grossSettlementAmount * makerFeeBps) / BPS_SCALE;
        uint256 takerFeeAmount = (grossSettlementAmount * takerFeeBps) / BPS_SCALE;

        if (order.side == MarketTypes.Side.SELL) {
            require(order.limitPrice <= takerLimitPrice, "price above taker max");

            context.seller = order.maker;
            context.buyer = taker;
            context.productRecipient = productRecipient == address(0) ? taker : productRecipient;
            context.settlementRecipient = order.maker;
            context.sellerFeeAmount = makerFeeAmount;
            context.buyerFeeAmount = takerFeeAmount;
            context.makerFeeAmountForEvent = makerFeeAmount;
            context.takerFeeAmountForEvent = takerFeeAmount;
            return context;
        }

        require(order.limitPrice >= takerLimitPrice, "price below taker min");

        context.seller = taker;
        context.buyer = order.maker;
        context.productRecipient = order.maker;
        context.settlementRecipient = settlementRecipient == address(0) ? taker : settlementRecipient;
        context.sellerFeeAmount = takerFeeAmount;
        context.buyerFeeAmount = makerFeeAmount;
        context.makerFeeAmountForEvent = makerFeeAmount;
        context.takerFeeAmountForEvent = takerFeeAmount;
    }

    function _protocolState() internal view returns (uint8 state) {
        if (lifecycleController == address(0)) {
            return 0;
        }

        return IProtocolLifecycleController(lifecycleController).protocolState();
    }
}
