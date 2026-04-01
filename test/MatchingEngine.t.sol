// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MarketRiskControls} from "../contracts/MarketRiskControls.sol";
import {MatchingEngine} from "../contracts/MatchingEngine.sol";
import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {RoleManager} from "../contracts/RoleManager.sol";
import {SettlementRouter} from "../contracts/SettlementRouter.sol";
import {SignedOrderBook} from "../contracts/SignedOrderBook.sol";
import {MarketTypes} from "../contracts/utils/MarketTypes.sol";
import {SystemRoles} from "../contracts/utils/SystemRoles.sol";
import {SystemTestBase} from "./utils/SystemTestBase.sol";

contract MatchingEngineTest is SystemTestBase {
    uint256 private constant SELLER_PK = 0xA11CE11;
    uint256 private constant BUYER_MAKER_PK = 0xB0B11;
    bytes32 private constant STANDARD_ORDER_CLASS = keccak256("STANDARD_ORDER");
    bytes32 private constant BLOCKED_ORDER_CLASS = keccak256("BLOCKED_ORDER");
    address private constant ROLE_MARKET_ADMIN = address(0xAA31);
    address private constant ROLE_MARKET_GUARDIAN = address(0xAA32);

    SignedOrderBook internal orderBook;
    MarketRiskControls internal riskControls;
    SettlementRouter internal settlementRouter;
    MatchingEngine internal matchingEngine;

    address internal seller;
    address internal buyerMaker;

    function setUp() public override {
        super.setUp();

        seller = VM.addr(SELLER_PK);
        buyerMaker = VM.addr(BUYER_MAKER_PK);

        VM.label(seller, "signed-order-seller");
        VM.label(buyerMaker, "signed-order-buyer-maker");

        stable.mint(seller, 250_000 * 1e6);
        stable.mint(buyerMaker, 500_000 * 1e6);

        _purchase(seller, 50_000 * 1e6);

        orderBook = new SignedOrderBook(address(this));
        riskControls = new MarketRiskControls(address(this), address(stable), "ipfs://steam/market/policy-v2.json");
        settlementRouter = new SettlementRouter(address(this));
        matchingEngine = new MatchingEngine(
            address(this),
            address(orderBook),
            address(settlementRouter),
            address(riskControls),
            TREASURY
        );

        orderBook.setMatchingEngine(address(matchingEngine));
        settlementRouter.setMatchingEngine(address(matchingEngine));
        matchingEngine.setFeeModel(100, 50);

        VM.prank(seller);
        token.approve(address(settlementRouter), type(uint256).max);

        VM.prank(buyerMaker);
        stable.approve(address(settlementRouter), type(uint256).max);

        VM.prank(INVESTOR_TWO);
        stable.approve(address(settlementRouter), type(uint256).max);
    }

    function testSellOrderSupportsPartialFillAndFeeAccounting() public {
        MarketTypes.MakerOrder memory order = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            10_000 * 1e18,
            2_000_000,
            2_000 * 1e18,
            block.timestamp + 1 days,
            1,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory signature = _signOrder(order, SELLER_PK);
        bytes32 orderHash = orderBook.hashOrder(order);

        uint256 sellerTokenBefore = token.balanceOf(seller);
        uint256 buyerTokenBefore = token.balanceOf(buyerMaker);
        uint256 sellerStableBefore = stable.balanceOf(seller);
        uint256 buyerStableBefore = stable.balanceOf(buyerMaker);
        uint256 treasuryStableBefore = stable.balanceOf(TREASURY);

        VM.prank(buyerMaker);
        (bytes32 matchedOrderHash, uint256 grossSettlementAmount, uint256 buyerTotalOutflow) =
            matchingEngine.executeOrder(order, signature, 4_000 * 1e18, 2_000_000, buyerMaker, address(0));

        assertEq(matchedOrderHash, orderHash, "order hash mismatch");
        assertEq(grossSettlementAmount, 8_000 * 1e6, "gross settlement mismatch");
        assertEq(buyerTotalOutflow, 8_040 * 1e6, "buyer outflow mismatch");
        assertEq(token.balanceOf(seller), sellerTokenBefore - (4_000 * 1e18), "seller token balance mismatch");
        assertEq(token.balanceOf(buyerMaker), buyerTokenBefore + (4_000 * 1e18), "buyer token balance mismatch");
        assertEq(stable.balanceOf(seller), sellerStableBefore + (7_920 * 1e6), "seller proceeds mismatch");
        assertEq(stable.balanceOf(buyerMaker), buyerStableBefore - (8_040 * 1e6), "buyer stable balance mismatch");
        assertEq(stable.balanceOf(TREASURY), treasuryStableBefore + (120 * 1e6), "fee recipient mismatch");
        assertEq(orderBook.filledTokenAmount(orderHash), 4_000 * 1e18, "filled amount mismatch");
        assertEq(matchingEngine.totalMatchedTokenVolume(), 4_000 * 1e18, "matched token volume mismatch");
        assertEq(matchingEngine.totalMatchedSettlementVolume(), 8_000 * 1e6, "matched settlement volume mismatch");
    }

    function testBuyOrderCanBeFilledBySellerAndRouteCustomSettlementRecipient() public {
        MarketTypes.MakerOrder memory order = _buildOrder(
            buyerMaker,
            address(0),
            address(token),
            address(stable),
            5_000 * 1e18,
            1_800_000,
            1_000 * 1e18,
            block.timestamp + 1 days,
            2,
            200,
            MarketTypes.Side.BUY,
            STANDARD_ORDER_CLASS
        );
        bytes memory signature = _signOrder(order, BUYER_MAKER_PK);

        uint256 sellerTokenBefore = token.balanceOf(seller);
        uint256 productRecipientBefore = token.balanceOf(buyerMaker);
        uint256 sellerStableRecipientBefore = stable.balanceOf(RECOVERY_RECIPIENT);
        uint256 buyerStableBefore = stable.balanceOf(buyerMaker);
        uint256 treasuryStableBefore = stable.balanceOf(TREASURY);

        VM.prank(seller);
        (bytes32 orderHash, uint256 grossSettlementAmount, uint256 buyerTotalOutflow) =
            matchingEngine.executeOrder(order, signature, 2_000 * 1e18, 1_750_000, address(0), RECOVERY_RECIPIENT);

        assertEq(orderHash, orderBook.hashOrder(order), "order hash mismatch");
        assertEq(grossSettlementAmount, 3_600 * 1e6, "gross settlement mismatch");
        assertEq(buyerTotalOutflow, 3_636 * 1e6, "buyer outflow mismatch");
        assertEq(token.balanceOf(seller), sellerTokenBefore - (2_000 * 1e18), "seller token balance mismatch");
        assertEq(token.balanceOf(buyerMaker), productRecipientBefore + (2_000 * 1e18), "product recipient mismatch");
        assertEq(
            stable.balanceOf(RECOVERY_RECIPIENT),
            sellerStableRecipientBefore + (3_582 * 1e6),
            "seller settlement recipient mismatch"
        );
        assertEq(stable.balanceOf(buyerMaker), buyerStableBefore - (3_636 * 1e6), "buyer stable balance mismatch");
        assertEq(stable.balanceOf(TREASURY), treasuryStableBefore + (54 * 1e6), "fee recipient mismatch");
    }

    function testCancelledNonceAndMinimumNonceBlockExecution() public {
        MarketTypes.MakerOrder memory cancelledOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            1_000 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            3,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory cancelledSignature = _signOrder(cancelledOrder, SELLER_PK);

        VM.prank(seller);
        orderBook.cancelNonce(3);

        VM.prank(buyerMaker);
        (bool cancelledSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                cancelledOrder,
                cancelledSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!cancelledSuccess, "cancelled nonce should block execution");

        MarketTypes.MakerOrder memory staleOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            1_000 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            4,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory staleSignature = _signOrder(staleOrder, SELLER_PK);

        VM.prank(seller);
        orderBook.invalidateUpTo(5);

        VM.prank(buyerMaker);
        (bool staleSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                staleOrder,
                staleSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!staleSuccess, "minimum nonce should block stale order");
    }

    function testRiskControlsCanHaltTradingAndRejectUnsupportedOrBlockedOrders() public {
        MarketTypes.MakerOrder memory sellOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            1_000 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            5,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory sellSignature = _signOrder(sellOrder, SELLER_PK);

        riskControls.setTradingHalted(true);

        VM.prank(buyerMaker);
        (bool haltedSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                sellOrder,
                sellSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!haltedSuccess, "trading halt should block execution");

        riskControls.setTradingHalted(false);

        MarketTypes.MakerOrder memory unsupportedSettlementOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(auxiliaryToken),
            1_000 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            6,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory unsupportedSignature = _signOrder(unsupportedSettlementOrder, SELLER_PK);

        VM.prank(buyerMaker);
        (bool unsupportedSettlementSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                unsupportedSettlementOrder,
                unsupportedSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!unsupportedSettlementSuccess, "unsupported settlement asset should fail");

        riskControls.setInvalidOrderClass(BLOCKED_ORDER_CLASS, true);

        MarketTypes.MakerOrder memory blockedOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            1_000 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            7,
            200,
            MarketTypes.Side.SELL,
            BLOCKED_ORDER_CLASS
        );
        bytes memory blockedSignature = _signOrder(blockedOrder, SELLER_PK);

        VM.prank(buyerMaker);
        (bool blockedOrderSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                blockedOrder,
                blockedSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!blockedOrderSuccess, "invalid order class should fail");
    }

    function testMakerFeeCapAndMinimumPartialFillAreEnforced() public {
        matchingEngine.setFeeModel(150, 50);

        MarketTypes.MakerOrder memory lowFeeCapOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            3_000 * 1e18,
            2_000_000,
            1_000 * 1e18,
            block.timestamp + 1 days,
            8,
            100,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory lowFeeCapSignature = _signOrder(lowFeeCapOrder, SELLER_PK);

        VM.prank(buyerMaker);
        (bool lowFeeCapSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                lowFeeCapOrder,
                lowFeeCapSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!lowFeeCapSuccess, "maker fee cap should be enforced");

        matchingEngine.setFeeModel(100, 50);

        MarketTypes.MakerOrder memory minFillOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            3_000 * 1e18,
            2_000_000,
            2_000 * 1e18,
            block.timestamp + 1 days,
            9,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory minFillSignature = _signOrder(minFillOrder, SELLER_PK);

        VM.prank(buyerMaker);
        (bool minFillSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                minFillOrder,
                minFillSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!minFillSuccess, "minimum partial fill should be enforced");
    }

    function testSignedOrdersBecomeUnexecutableWhenPolicyChangesAfterSigning() public {
        MarketTypes.MakerOrder memory classSensitiveOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            1_500 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            11,
            200,
            MarketTypes.Side.SELL,
            BLOCKED_ORDER_CLASS
        );
        bytes memory classSensitiveSignature = _signOrder(classSensitiveOrder, SELLER_PK);
        bytes32 classSensitiveHash = orderBook.hashOrder(classSensitiveOrder);

        riskControls.setInvalidOrderClass(BLOCKED_ORDER_CLASS, true);

        VM.prank(buyerMaker);
        (bool blockedClassSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                classSensitiveOrder,
                classSensitiveSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!blockedClassSuccess, "blocked order class should stop pre-signed order");
        assertEq(orderBook.filledTokenAmount(classSensitiveHash), 0, "blocked order class should not consume fill");

        MarketTypes.MakerOrder memory settlementSensitiveOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            1_500 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            12,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory settlementSensitiveSignature = _signOrder(settlementSensitiveOrder, SELLER_PK);
        bytes32 settlementSensitiveHash = orderBook.hashOrder(settlementSensitiveOrder);

        riskControls.setSettlementAssetAllowed(address(stable), false);

        VM.prank(buyerMaker);
        (bool blockedSettlementSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                settlementSensitiveOrder,
                settlementSensitiveSignature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!blockedSettlementSuccess, "removed settlement asset should stop pre-signed order");
        assertEq(orderBook.filledTokenAmount(settlementSensitiveHash), 0, "blocked settlement should not consume fill");
    }

    function testSettlementFailureRollsBackFillStateAndCancelStopsRemainingExecution() public {
        MarketTypes.MakerOrder memory order = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            4_000 * 1e18,
            2_000_000,
            1_000 * 1e18,
            block.timestamp + 1 days,
            13,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory signature = _signOrder(order, SELLER_PK);
        bytes32 orderHash = orderBook.hashOrder(order);

        VM.prank(buyerMaker);
        stable.approve(address(settlementRouter), 0);

        VM.prank(buyerMaker);
        (bool failedSettlementSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector, order, signature, 1_000 * 1e18, 2_000_000, buyerMaker, address(0)
            )
        );
        assertTrue(!failedSettlementSuccess, "failed settlement should revert execution");
        assertEq(orderBook.filledTokenAmount(orderHash), 0, "failed settlement should not consume fill");

        VM.prank(buyerMaker);
        stable.approve(address(settlementRouter), type(uint256).max);

        VM.prank(buyerMaker);
        matchingEngine.executeOrder(order, signature, 1_500 * 1e18, 2_000_000, buyerMaker, address(0));
        assertEq(orderBook.filledTokenAmount(orderHash), 1_500 * 1e18, "partial fill mismatch");

        VM.prank(seller);
        orderBook.cancelOrder(order);

        VM.prank(buyerMaker);
        (bool cancelledRemainderSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector, order, signature, 500 * 1e18, 2_000_000, buyerMaker, address(0)
            )
        );
        assertTrue(!cancelledRemainderSuccess, "cancelled order should not execute remaining quantity");
        assertEq(orderBook.filledTokenAmount(orderHash), 1_500 * 1e18, "cancelled order should preserve prior fill only");
    }

    function testInvalidateUpToBlocksResidualOldOrderButAllowsFreshHigherNonceOrder() public {
        MarketTypes.MakerOrder memory staleOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            4_000 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            20,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory staleSignature = _signOrder(staleOrder, SELLER_PK);
        bytes32 staleOrderHash = orderBook.hashOrder(staleOrder);

        VM.prank(buyerMaker);
        matchingEngine.executeOrder(staleOrder, staleSignature, 1_250 * 1e18, 2_000_000, buyerMaker, address(0));
        assertEq(orderBook.filledTokenAmount(staleOrderHash), 1_250 * 1e18, "stale order partial fill mismatch");

        VM.prank(seller);
        orderBook.invalidateUpTo(21);

        VM.prank(buyerMaker);
        (bool staleResidualSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                staleOrder,
                staleSignature,
                250 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!staleResidualSuccess, "invalidateUpTo should block old residual order");
        assertEq(orderBook.filledTokenAmount(staleOrderHash), 1_250 * 1e18, "stale fill state should remain unchanged");

        MarketTypes.MakerOrder memory freshOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            750 * 1e18,
            2_000_000,
            250 * 1e18,
            block.timestamp + 1 days,
            21,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory freshSignature = _signOrder(freshOrder, SELLER_PK);
        bytes32 freshOrderHash = orderBook.hashOrder(freshOrder);

        VM.prank(buyerMaker);
        matchingEngine.executeOrder(freshOrder, freshSignature, 500 * 1e18, 2_000_000, buyerMaker, address(0));

        assertEq(orderBook.filledTokenAmount(freshOrderHash), 500 * 1e18, "fresh higher-nonce order should still execute");
    }

    function testHaltedMarketBlocksExecutionButMakersCanStillRevokeResidualOrders() public {
        MarketTypes.MakerOrder memory order = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            2_500 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            30,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory signature = _signOrder(order, SELLER_PK);
        bytes32 orderHash = orderBook.hashOrder(order);

        riskControls.setTradingHalted(true);

        VM.prank(buyerMaker);
        (bool haltedExecuteSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                order,
                signature,
                500 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!haltedExecuteSuccess, "halted market should reject execution");

        VM.prank(seller);
        orderBook.cancelOrder(order);
        assertTrue(orderBook.cancelledOrders(orderHash), "maker should still be able to cancel while halted");

        MarketTypes.MakerOrder memory secondOrder = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            2_500 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            31,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory secondSignature = _signOrder(secondOrder, SELLER_PK);

        VM.prank(seller);
        orderBook.invalidateUpTo(32);
        assertEq(orderBook.minimumValidNonce(seller), 32, "maker should still be able to invalidate while halted");

        riskControls.setTradingHalted(false);

        VM.prank(buyerMaker);
        (bool invalidatedExecuteSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                secondOrder,
                secondSignature,
                500 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!invalidatedExecuteSuccess, "invalidated order should remain blocked after trading resumes");
    }

    function testSettlementAssetRemovalStillAllowsMakerRevocationBeforeReallow() public {
        MarketTypes.MakerOrder memory order = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            2_500 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            33,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory signature = _signOrder(order, SELLER_PK);
        bytes32 orderHash = orderBook.hashOrder(order);

        riskControls.setSettlementAssetAllowed(address(stable), false);

        VM.prank(buyerMaker);
        (bool blockedExecuteSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                order,
                signature,
                500 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!blockedExecuteSuccess, "removed settlement asset should block execution");
        assertEq(orderBook.filledTokenAmount(orderHash), 0, "blocked execution should not consume fill");

        VM.prank(seller);
        orderBook.cancelOrder(order);
        assertTrue(orderBook.cancelledOrders(orderHash), "maker should still be able to cancel while policy blocks execution");

        riskControls.setSettlementAssetAllowed(address(stable), true);

        VM.prank(buyerMaker);
        (bool cancelledExecuteSuccess,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                order,
                signature,
                500 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!cancelledExecuteSuccess, "cancelled order should remain blocked after settlement asset is reallowed");
        assertEq(orderBook.filledTokenAmount(orderHash), 0, "cancelled blocked order should preserve zero fill");
    }

    function testRoleManagedGuardianAndAdminRequireRoleManagerWiring() public {
        RoleManager detachedRoleManager = new RoleManager(address(this));
        MatchingEngine unwiredMatchingEngine =
            new MatchingEngine(address(this), address(orderBook), address(settlementRouter), address(riskControls), TREASURY);

        detachedRoleManager.setRole(SystemRoles.MARKET_GUARDIAN_ROLE, ROLE_MARKET_GUARDIAN, true);
        detachedRoleManager.setRole(SystemRoles.MARKET_ADMIN_ROLE, ROLE_MARKET_ADMIN, true);

        VM.prank(ROLE_MARKET_GUARDIAN);
        (bool unwiredCloseSuccess,) = address(unwiredMatchingEngine).call(
            abi.encodeWithSelector(unwiredMatchingEngine.setMarketClosed.selector, true)
        );
        assertTrue(!unwiredCloseSuccess, "guardian role should not work before role manager wiring");

        unwiredMatchingEngine.setRoleManager(address(detachedRoleManager));

        VM.prank(ROLE_MARKET_GUARDIAN);
        unwiredMatchingEngine.setMarketClosed(true);
        assertTrue(unwiredMatchingEngine.marketClosed(), "guardian role should close market once role manager is wired");

        VM.prank(ROLE_MARKET_GUARDIAN);
        (bool guardianReopenSuccess,) = address(unwiredMatchingEngine).call(
            abi.encodeWithSelector(unwiredMatchingEngine.setMarketClosed.selector, false)
        );
        assertTrue(!guardianReopenSuccess, "guardian role should not reopen the market");

        VM.prank(ROLE_MARKET_ADMIN);
        unwiredMatchingEngine.setMarketClosed(false);
        assertTrue(!unwiredMatchingEngine.marketClosed(), "market admin role should reopen the market");
    }

    function testMigrationCoordinatorCanCloseMatchingEngine() public {
        MigrationCoordinator coordinator = new MigrationCoordinator(address(this));
        matchingEngine.setMigrationCoordinator(address(coordinator));

        coordinator.registerModule(coordinator.MODULE_MATCHING_ENGINE(), address(matchingEngine), true);
        coordinator.deprecateModule(
            address(matchingEngine), address(0), block.timestamp + 7 days, "ipfs://steam/migration/matching-engine-v2.json"
        );
        coordinator.setMatchingEngineMigrationStatus(address(matchingEngine), true);

        assertTrue(matchingEngine.marketClosed(), "matching engine should close under migration");

        MarketTypes.MakerOrder memory order = _buildOrder(
            seller,
            address(0),
            address(token),
            address(stable),
            1_000 * 1e18,
            2_000_000,
            500 * 1e18,
            block.timestamp + 1 days,
            10,
            200,
            MarketTypes.Side.SELL,
            STANDARD_ORDER_CLASS
        );
        bytes memory signature = _signOrder(order, SELLER_PK);

        VM.prank(buyerMaker);
        (bool success,) = address(matchingEngine).call(
            abi.encodeWithSelector(
                matchingEngine.executeOrder.selector,
                order,
                signature,
                1_000 * 1e18,
                2_000_000,
                buyerMaker,
                address(0)
            )
        );
        assertTrue(!success, "closed matching engine should reject execution");
    }

    function _signOrder(MarketTypes.MakerOrder memory order, uint256 privateKey) internal returns (bytes memory signature) {
        bytes32 digest = orderBook.hashOrder(order);
        (uint8 v, bytes32 r, bytes32 s) = VM.sign(privateKey, digest);
        signature = abi.encodePacked(r, s, v);
    }

    function _buildOrder(
        address maker,
        address authorizedTaker,
        address productToken,
        address settlementToken,
        uint256 totalTokenAmount,
        uint256 limitPrice,
        uint256 minFillAmount,
        uint256 expiry,
        uint256 nonce,
        uint256 maxFeeBps,
        MarketTypes.Side side,
        bytes32 orderClass
    ) internal pure returns (MarketTypes.MakerOrder memory order) {
        order = MarketTypes.MakerOrder({
            maker: maker,
            authorizedTaker: authorizedTaker,
            productToken: productToken,
            settlementToken: settlementToken,
            totalTokenAmount: totalTokenAmount,
            limitPrice: limitPrice,
            minFillAmount: minFillAmount,
            expiry: expiry,
            nonce: nonce,
            maxFeeBps: maxFeeBps,
            side: side,
            orderClass: orderClass
        });
    }

    function testFuzzSettlementFeeAndBalanceConsistencyAcrossPriceAmountBoundaries(
        uint96 tokenAmountRaw,
        uint32 limitPriceRaw
    ) public {
        uint256 tokenAmount = (uint256(tokenAmountRaw) % (50_000 * 1e18)) + 1;
        uint256 limitPrice = (uint256(limitPriceRaw) % (100_000_000)) + 1;

        if (tokenAmount > token.balanceOf(seller)) { tokenAmount = token.balanceOf(seller); }
        if (tokenAmount == 0) { return; }

        MarketTypes.MakerOrder memory order = _buildOrder(
            seller, address(0), address(token), address(stable),
            tokenAmount, limitPrice, 1, block.timestamp + 1 days, 500, 200,
            MarketTypes.Side.SELL, STANDARD_ORDER_CLASS
        );

        (uint256 expectedGross, uint256 expectedMakerFee, uint256 expectedTakerFee) =
            matchingEngine.quoteExecution(order, tokenAmount);
        if (expectedGross == 0 || expectedGross + expectedTakerFee > stable.balanceOf(buyerMaker)) { return; }

        bytes memory signature = _signOrder(order, SELLER_PK);

        // Snapshot as array: [sellerToken, sellerStable, buyerToken, buyerStable, treasuryStable]
        uint256[5] memory before = [
            token.balanceOf(seller),
            stable.balanceOf(seller),
            token.balanceOf(buyerMaker),
            stable.balanceOf(buyerMaker),
            stable.balanceOf(TREASURY)
        ];

        VM.prank(buyerMaker);
        (, uint256 actualGross,) =
            matchingEngine.executeOrder(order, signature, tokenAmount, limitPrice, buyerMaker, address(0));

        assertEq(actualGross, expectedGross, "gross settlement diverged from quote");
        assertEq(token.balanceOf(seller), before[0] - tokenAmount, "seller token balance mismatch");
        assertEq(token.balanceOf(buyerMaker), before[2] + tokenAmount, "buyer token balance mismatch");

        uint256 sellerNet = stable.balanceOf(seller) - before[1];
        uint256 buyerSpent = before[3] - stable.balanceOf(buyerMaker);
        uint256 treasuryNet = stable.balanceOf(TREASURY) - before[4];

        assertEq(sellerNet, expectedGross - expectedMakerFee, "seller net proceeds mismatch");
        assertEq(buyerSpent, expectedGross + expectedTakerFee, "buyer outflow mismatch");
        assertEq(treasuryNet, expectedMakerFee + expectedTakerFee, "treasury fee mismatch");
        assertEq(buyerSpent, sellerNet + treasuryNet, "settlement token conservation violated");
    }
}
