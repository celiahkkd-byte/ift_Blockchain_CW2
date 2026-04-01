// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {SignedOrderBook} from "../contracts/SignedOrderBook.sol";
import {MarketTypes} from "../contracts/utils/MarketTypes.sol";
import {TestBase} from "./utils/SystemTestBase.sol";

contract SignedOrderBookTest is TestBase {
    uint256 private constant MAKER_PK = 0xA11CE11;

    bytes32 private constant DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");
    bytes32 private constant NAME_HASH = keccak256("Steam Revenue Signed Order Book");
    bytes32 private constant VERSION_HASH = keccak256("1");
    bytes32 private constant STANDARD_ORDER_CLASS = keccak256("STANDARD_ORDER");

    SignedOrderBook internal orderBook;
    address internal maker;

    function setUp() public {
        orderBook = new SignedOrderBook(address(this));
        orderBook.setMatchingEngine(address(this));
        maker = VM.addr(MAKER_PK);
    }

    function testDomainSeparatorAndOrderHashesAreDeterministic() public {
        MarketTypes.MakerOrder memory order = _buildOrder(10_000 * 1e18, 2_000_000, 2_000 * 1e18, 1);

        bytes32 expectedDomainSeparator =
            keccak256(abi.encode(DOMAIN_TYPEHASH, NAME_HASH, VERSION_HASH, block.chainid, address(orderBook)));
        bytes32 expectedStructHash = keccak256(
            abi.encode(
                orderBook.ORDER_TYPEHASH(),
                order.maker,
                order.authorizedTaker,
                order.productToken,
                order.settlementToken,
                order.totalTokenAmount,
                order.limitPrice,
                order.minFillAmount,
                order.expiry,
                order.nonce,
                order.maxFeeBps,
                order.side,
                order.orderClass
            )
        );
        bytes32 expectedDigest = keccak256(abi.encodePacked("\x19\x01", expectedDomainSeparator, expectedStructHash));

        assertEq(orderBook.domainSeparator(), expectedDomainSeparator, "domain separator mismatch");
        assertEq(orderBook.hashOrderStruct(order), expectedStructHash, "order struct hash mismatch");
        assertEq(orderBook.hashOrder(order), expectedDigest, "order digest mismatch");
    }

    function testValidateSignatureCancelInvalidateAndPartialFills() public {
        MarketTypes.MakerOrder memory order = _buildOrder(10_000 * 1e18, 2_000_000, 2_000 * 1e18, 1);
        bytes memory signature = _signOrder(order);

        (bytes32 orderHash, uint256 currentFilled, uint256 remaining) = orderBook.validateOrder(order, signature);
        assertEq(orderHash, orderBook.hashOrder(order), "validated hash mismatch");
        assertEq(currentFilled, 0, "initial fill mismatch");
        assertEq(remaining, order.totalTokenAmount, "initial remaining mismatch");

        orderBook.consumeOrderFill(order, signature, 4_000 * 1e18);
        assertEq(orderBook.filledTokenAmount(orderHash), 4_000 * 1e18, "first fill mismatch");

        orderBook.consumeOrderFill(order, signature, 6_000 * 1e18);
        assertEq(orderBook.filledTokenAmount(orderHash), 10_000 * 1e18, "final fill mismatch");

        (bool overfillSuccess,) = address(orderBook).call(
            abi.encodeWithSelector(orderBook.consumeOrderFill.selector, order, signature, 1)
        );
        assertTrue(!overfillSuccess, "fully filled order should not fill again");

        MarketTypes.MakerOrder memory cancelledOrder = _buildOrder(5_000 * 1e18, 2_000_000, 1_000 * 1e18, 2);
        VM.prank(maker);
        orderBook.cancelOrder(cancelledOrder);

        (bool cancelledValidationSuccess,) = address(orderBook).call(
            abi.encodeWithSelector(orderBook.validateOrder.selector, cancelledOrder, _signOrder(cancelledOrder))
        );
        assertTrue(!cancelledValidationSuccess, "cancelled order should not validate");

        VM.prank(maker);
        orderBook.cancelNonce(3);

        MarketTypes.MakerOrder memory cancelledNonceOrder = _buildOrder(5_000 * 1e18, 2_000_000, 1_000 * 1e18, 3);
        (bool cancelledNonceSuccess,) = address(orderBook).call(
            abi.encodeWithSelector(orderBook.validateOrder.selector, cancelledNonceOrder, _signOrder(cancelledNonceOrder))
        );
        assertTrue(!cancelledNonceSuccess, "cancelled nonce should block validation");

        VM.prank(maker);
        orderBook.invalidateUpTo(5);

        MarketTypes.MakerOrder memory staleOrder = _buildOrder(5_000 * 1e18, 2_000_000, 1_000 * 1e18, 4);
        (bool staleOrderSuccess,) = address(orderBook).call(
            abi.encodeWithSelector(orderBook.validateOrder.selector, staleOrder, _signOrder(staleOrder))
        );
        assertTrue(!staleOrderSuccess, "minimum valid nonce should block stale orders");
    }

    function testFuzzPartialFillTrackingNeverExceedsMakerTotal(uint96 firstRaw, uint96 secondRaw) public {
        uint256 totalAmount = 10_000 * 1e18;
        uint256 minFillAmount = 1_000 * 1e18;
        uint256 firstFill = (uint256(firstRaw) % totalAmount) + 1;
        uint256 secondFill = uint256(secondRaw) % (totalAmount + 1);

        MarketTypes.MakerOrder memory order = _buildOrder(totalAmount, 2_000_000, minFillAmount, 8);
        bytes memory signature = _signOrder(order);
        bytes32 orderHash = orderBook.hashOrder(order);

        if (firstFill < minFillAmount && firstFill != totalAmount) {
            (bool invalidFirstFillSuccess,) = address(orderBook).call(
                abi.encodeWithSelector(orderBook.consumeOrderFill.selector, order, signature, firstFill)
            );
            assertTrue(!invalidFirstFillSuccess, "partial fill below minimum should fail");
            return;
        }

        orderBook.consumeOrderFill(order, signature, firstFill);
        uint256 filledAfterFirst = orderBook.filledTokenAmount(orderHash);
        assertTrue(filledAfterFirst <= totalAmount, "first fill exceeds total");

        if (
            secondFill == 0 || filledAfterFirst + secondFill > totalAmount
                || (filledAfterFirst + secondFill < totalAmount && secondFill < minFillAmount)
        ) {
            (bool overfillSuccess,) = address(orderBook).call(
                abi.encodeWithSelector(orderBook.consumeOrderFill.selector, order, signature, secondFill)
            );
            assertTrue(!overfillSuccess, "invalid second fill should fail");
            return;
        }

        orderBook.consumeOrderFill(order, signature, secondFill);
        assertEq(orderBook.filledTokenAmount(orderHash), filledAfterFirst + secondFill, "second fill mismatch");
        assertTrue(orderBook.filledTokenAmount(orderHash) <= totalAmount, "total filled exceeds maker total");
    }

    function _buildOrder(uint256 totalTokenAmount, uint256 limitPrice, uint256 minFillAmount, uint256 nonce)
        internal
        view
        returns (MarketTypes.MakerOrder memory order)
    {
        order = MarketTypes.MakerOrder({
            maker: maker,
            authorizedTaker: address(0),
            productToken: address(0x5001),
            settlementToken: address(0x5002),
            totalTokenAmount: totalTokenAmount,
            limitPrice: limitPrice,
            minFillAmount: minFillAmount,
            expiry: block.timestamp + 1 days,
            nonce: nonce,
            maxFeeBps: 200,
            side: MarketTypes.Side.SELL,
            orderClass: STANDARD_ORDER_CLASS
        });
    }

    function _signOrder(MarketTypes.MakerOrder memory order) internal returns (bytes memory signature) {
        bytes32 digest = orderBook.hashOrder(order);
        (uint8 v, bytes32 r, bytes32 s) = VM.sign(MAKER_PK, digest);
        signature = abi.encodePacked(r, s, v);
    }
}
