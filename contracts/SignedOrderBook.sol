// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Owned} from "./utils/Owned.sol";
import {ECDSA} from "./utils/ECDSA.sol";
import {MarketTypes} from "./utils/MarketTypes.sol";

contract SignedOrderBook is Owned {
    bytes32 public constant ORDER_TYPEHASH = keccak256(
        "MakerOrder(address maker,address authorizedTaker,address productToken,address settlementToken,uint256 totalTokenAmount,uint256 limitPrice,uint256 minFillAmount,uint256 expiry,uint256 nonce,uint256 maxFeeBps,uint8 side,bytes32 orderClass)"
    );
    bytes32 private constant _DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");
    bytes32 private constant _NAME_HASH = keccak256("Steam Revenue Signed Order Book");
    bytes32 private constant _VERSION_HASH = keccak256("1");
    uint256 public constant BPS_SCALE = 10_000;

    address public matchingEngine;

    mapping(bytes32 => uint256) public filledTokenAmount;
    mapping(bytes32 => bool) public cancelledOrders;
    mapping(address => mapping(uint256 => bool)) public cancelledNonces;
    mapping(address => uint256) public minimumValidNonce;

    event MatchingEngineUpdated(address indexed previousEngine, address indexed newEngine);
    event MinimumValidNonceUpdated(address indexed maker, uint256 previousMinimumNonce, uint256 newMinimumNonce);
    event NonceCancelled(address indexed maker, uint256 indexed nonce);
    event OrderCancelled(bytes32 indexed orderHash, address indexed maker);
    event OrderFilled(bytes32 indexed orderHash, address indexed maker, uint256 fillAmount, uint256 totalFilledAmount);

    modifier onlyMatchingEngine() {
        _onlyMatchingEngine();
        _;
    }

    constructor(address initialOwner) Owned(initialOwner) {}

    function setMatchingEngine(address newMatchingEngine) external onlyOwner {
        require(newMatchingEngine == address(0) || newMatchingEngine.code.length > 0, "engine not contract");
        emit MatchingEngineUpdated(matchingEngine, newMatchingEngine);
        matchingEngine = newMatchingEngine;
    }

    function domainSeparator() public view returns (bytes32) {
        return keccak256(abi.encode(_DOMAIN_TYPEHASH, _NAME_HASH, _VERSION_HASH, block.chainid, address(this)));
    }

    function hashOrderStruct(MarketTypes.MakerOrder memory order) public pure returns (bytes32) {
        return keccak256(
            abi.encode(
                ORDER_TYPEHASH,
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
    }

    function hashOrder(MarketTypes.MakerOrder memory order) public view returns (bytes32) {
        return keccak256(abi.encodePacked("\x19\x01", domainSeparator(), hashOrderStruct(order)));
    }

    function validateOrder(MarketTypes.MakerOrder calldata order, bytes calldata signature)
        public
        view
        returns (bytes32 orderHash, uint256 currentFilledAmount, uint256 remainingTokenAmount)
    {
        _validateStaticFields(order);
        require(order.nonce >= minimumValidNonce[order.maker], "nonce below minimum");
        require(!cancelledNonces[order.maker][order.nonce], "nonce cancelled");
        require(order.expiry == 0 || block.timestamp <= order.expiry, "order expired");

        orderHash = hashOrder(order);
        require(!cancelledOrders[orderHash], "order cancelled");
        require(ECDSA.recover(orderHash, signature) == order.maker, "invalid maker signature");

        currentFilledAmount = filledTokenAmount[orderHash];
        require(currentFilledAmount < order.totalTokenAmount, "order fully filled");
        remainingTokenAmount = order.totalTokenAmount - currentFilledAmount;
    }

    function consumeOrderFill(MarketTypes.MakerOrder calldata order, bytes calldata signature, uint256 fillAmount)
        external
        onlyMatchingEngine
        returns (bytes32 orderHash, uint256 totalFilledAmount, uint256 remainingAfterFill)
    {
        uint256 currentFilledAmount;
        uint256 remainingTokenAmount;
        (orderHash, currentFilledAmount, remainingTokenAmount) = validateOrder(order, signature);

        require(fillAmount > 0, "fillAmount=0");
        require(fillAmount <= remainingTokenAmount, "fill exceeds remaining");
        if (fillAmount != remainingTokenAmount) {
            require(fillAmount >= order.minFillAmount, "fill below minimum");
        }

        totalFilledAmount = currentFilledAmount + fillAmount;
        filledTokenAmount[orderHash] = totalFilledAmount;
        remainingAfterFill = order.totalTokenAmount - totalFilledAmount;

        emit OrderFilled(orderHash, order.maker, fillAmount, totalFilledAmount);
    }

    function cancelNonce(uint256 nonce) external {
        require(!cancelledNonces[msg.sender][nonce], "nonce already cancelled");
        cancelledNonces[msg.sender][nonce] = true;
        emit NonceCancelled(msg.sender, nonce);
    }

    function invalidateUpTo(uint256 newMinimumNonce) external {
        uint256 currentMinimumNonce = minimumValidNonce[msg.sender];
        require(newMinimumNonce > currentMinimumNonce, "nonce not increased");
        minimumValidNonce[msg.sender] = newMinimumNonce;
        emit MinimumValidNonceUpdated(msg.sender, currentMinimumNonce, newMinimumNonce);
    }

    function cancelOrder(MarketTypes.MakerOrder calldata order) external {
        require(msg.sender == order.maker, "maker only");
        bytes32 orderHash = hashOrder(order);
        require(!cancelledOrders[orderHash], "order already cancelled");
        cancelledOrders[orderHash] = true;
        emit OrderCancelled(orderHash, msg.sender);
    }

    function _validateStaticFields(MarketTypes.MakerOrder calldata order) internal pure {
        require(order.maker != address(0), "maker=0");
        require(order.productToken != address(0), "product token=0");
        require(order.settlementToken != address(0), "settlement token=0");
        require(order.totalTokenAmount > 0, "tokenAmount=0");
        require(order.limitPrice > 0, "limitPrice=0");
        require(order.maxFeeBps <= BPS_SCALE, "fee too high");
    }

    function _onlyMatchingEngine() internal view {
        require(msg.sender == matchingEngine, "matching engine only");
    }
}
