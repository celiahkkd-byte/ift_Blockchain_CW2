// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Owned} from "./utils/Owned.sol";
import {ECDSA} from "./utils/ECDSA.sol";
import {MarketTypes} from "./utils/MarketTypes.sol";

/// @title Signed Order Book
/// @notice EIP-712 order registry for the non-custodial SVT market stack.
/// @dev Signature validation, nonce invalidation, and cumulative fill tracking are kept separate from settlement execution.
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

    /// @notice Deploys the signed-order registry.
    /// @param initialOwner Owner with authority over the matching-engine binding.
    constructor(address initialOwner) Owned(initialOwner) {}

    /// @notice Sets the matching engine allowed to consume fills.
    /// @param newMatchingEngine Matching engine contract, or zero address to clear it.
    function setMatchingEngine(address newMatchingEngine) external onlyOwner {
        require(newMatchingEngine == address(0) || newMatchingEngine.code.length > 0, "engine not contract");
        emit MatchingEngineUpdated(matchingEngine, newMatchingEngine);
        matchingEngine = newMatchingEngine;
    }

    /// @notice Returns the current EIP-712 domain separator for order signing.
    /// @return Current domain separator.
    function domainSeparator() public view returns (bytes32) {
        return _domainSeparator();
    }

    /// @notice Hashes the EIP-712 struct payload for a maker order.
    /// @param order Maker order to hash.
    /// @return Struct hash used inside the EIP-712 digest.
    function hashOrderStruct(MarketTypes.MakerOrder memory order) public pure returns (bytes32) {
        return _hashOrderStruct(order);
    }

    /// @notice Computes the full EIP-712 digest for a maker order.
    /// @param order Maker order to hash.
    /// @return digest Final EIP-712 digest for signature verification.
    function hashOrder(MarketTypes.MakerOrder memory order) public view returns (bytes32 digest) {
        bytes32 separator = _domainSeparator();
        bytes32 structHash = _hashOrderStruct(order);

        assembly ("memory-safe") {
            let ptr := mload(0x40)
            mstore(ptr, shl(240, 0x1901))
            mstore(add(ptr, 0x02), separator)
            mstore(add(ptr, 0x22), structHash)
            digest := keccak256(ptr, 0x42)
            mstore(0x40, add(ptr, 0x60))
        }
    }

    /// @notice Validates an order's fields, signature, nonce state, expiry, and remaining fill amount.
    /// @param order Maker order being inspected.
    /// @param signature Maker signature over the EIP-712 order digest.
    /// @return orderHash Hash of the validated order.
    /// @return currentFilledAmount Amount already consumed from the order.
    /// @return remainingTokenAmount Amount still available to fill.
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

    /// @notice Consumes a fill amount from a validated order.
    /// @param order Maker order being filled.
    /// @param signature Maker signature over the order digest.
    /// @param fillAmount Token amount to consume from the order.
    /// @return orderHash Hash of the filled order.
    /// @return totalFilledAmount Total filled amount after this execution.
    /// @return remainingAfterFill Remaining token amount after this execution.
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

    /// @notice Cancels a specific nonce for the caller.
    /// @param nonce Nonce to cancel.
    function cancelNonce(uint256 nonce) external {
        require(!cancelledNonces[msg.sender][nonce], "nonce already cancelled");
        cancelledNonces[msg.sender][nonce] = true;
        emit NonceCancelled(msg.sender, nonce);
    }

    /// @notice Invalidates all caller nonces below a new minimum.
    /// @param newMinimumNonce New floor below which all nonces are invalid.
    function invalidateUpTo(uint256 newMinimumNonce) external {
        uint256 currentMinimumNonce = minimumValidNonce[msg.sender];
        require(newMinimumNonce > currentMinimumNonce, "nonce not increased");
        minimumValidNonce[msg.sender] = newMinimumNonce;
        emit MinimumValidNonceUpdated(msg.sender, currentMinimumNonce, newMinimumNonce);
    }

    /// @notice Cancels a specific order by its canonical order contents.
    /// @param order Maker order to cancel.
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

    function _domainSeparator() internal view returns (bytes32 separator) {
        bytes32 domainTypeHash = _DOMAIN_TYPEHASH;
        bytes32 nameHash = _NAME_HASH;
        bytes32 versionHash = _VERSION_HASH;

        assembly ("memory-safe") {
            let ptr := mload(0x40)
            mstore(ptr, domainTypeHash)
            mstore(add(ptr, 0x20), nameHash)
            mstore(add(ptr, 0x40), versionHash)
            mstore(add(ptr, 0x60), chainid())
            mstore(add(ptr, 0x80), address())
            separator := keccak256(ptr, 0xa0)
            mstore(0x40, add(ptr, 0xa0))
        }
    }

    function _hashOrderStruct(MarketTypes.MakerOrder memory order) internal pure returns (bytes32 structHash) {
        bytes32 orderTypehash = ORDER_TYPEHASH;

        assembly ("memory-safe") {
            let ptr := mload(0x40)
            mstore(ptr, orderTypehash)
            mstore(add(ptr, 0x20), mload(order))
            mstore(add(ptr, 0x40), mload(add(order, 0x20)))
            mstore(add(ptr, 0x60), mload(add(order, 0x40)))
            mstore(add(ptr, 0x80), mload(add(order, 0x60)))
            mstore(add(ptr, 0xa0), mload(add(order, 0x80)))
            mstore(add(ptr, 0xc0), mload(add(order, 0xa0)))
            mstore(add(ptr, 0xe0), mload(add(order, 0xc0)))
            mstore(add(ptr, 0x100), mload(add(order, 0xe0)))
            mstore(add(ptr, 0x120), mload(add(order, 0x100)))
            mstore(add(ptr, 0x140), mload(add(order, 0x120)))
            mstore(add(ptr, 0x160), mload(add(order, 0x140)))
            mstore(add(ptr, 0x180), mload(add(order, 0x160)))
            structHash := keccak256(ptr, 0x1a0)
            mstore(0x40, add(ptr, 0x1a0))
        }
    }
}
