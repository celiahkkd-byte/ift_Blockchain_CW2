// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {SafeTransferLib} from "./utils/SafeTransferLib.sol";

/// @title Settlement Router
/// @notice Non-custodial settlement router for matched signed-order trades.
/// @dev The router only moves tokens during matching-engine execution and rejects balance-delta mismatches.
contract SettlementRouter is Owned, ReentrancyGuard {
    using SafeTransferLib for IERC20;

    struct SettlementInstruction {
        address productTokenAddress;
        address settlementTokenAddress;
        address seller;
        address buyer;
        address productRecipient;
        address settlementRecipient;
        address feeRecipient;
        uint256 tokenAmount;
        uint256 grossSettlementAmount;
        uint256 sellerFeeAmount;
        uint256 buyerFeeAmount;
    }

    address public matchingEngine;

    event MatchingEngineUpdated(address indexed previousEngine, address indexed newEngine);
    event TradeSettled(
        address indexed seller,
        address indexed buyer,
        address indexed productRecipient,
        address settlementRecipient,
        uint256 tokenAmount,
        uint256 grossSettlementAmount,
        uint256 sellerFeeAmount,
        uint256 buyerFeeAmount
    );

    modifier onlyMatchingEngine() {
        _onlyMatchingEngine();
        _;
    }

    /// @notice Deploys the settlement router.
    /// @param initialOwner Owner with authority over the matching-engine binding.
    constructor(address initialOwner) Owned(initialOwner) {}

    /// @notice Sets the matching engine allowed to route settlements through this contract.
    /// @param newMatchingEngine Matching engine contract, or zero address to clear it.
    function setMatchingEngine(address newMatchingEngine) external onlyOwner {
        require(newMatchingEngine == address(0) || newMatchingEngine.code.length > 0, "engine not contract");
        emit MatchingEngineUpdated(matchingEngine, newMatchingEngine);
        matchingEngine = newMatchingEngine;
    }

    /// @notice Settles a matched trade by moving product tokens, seller proceeds, and fees.
    /// @param instruction Full settlement instruction prepared by the matching engine.
    /// @return sellerNetProceeds Settlement-token amount delivered to the seller side.
    /// @return buyerTotalOutflow Total settlement-token amount charged to the buyer side.
    function settleMatchedOrder(SettlementInstruction calldata instruction)
        external
        onlyMatchingEngine
        nonReentrant
        returns (uint256 sellerNetProceeds, uint256 buyerTotalOutflow)
    {
        require(instruction.productTokenAddress != address(0), "product token=0");
        require(instruction.settlementTokenAddress != address(0), "settlement token=0");
        require(instruction.seller != address(0), "seller=0");
        require(instruction.buyer != address(0), "buyer=0");
        require(instruction.productRecipient != address(0), "product recipient=0");
        require(instruction.settlementRecipient != address(0), "settlement recipient=0");
        require(instruction.tokenAmount > 0, "tokenAmount=0");
        require(instruction.grossSettlementAmount >= instruction.sellerFeeAmount, "seller fee exceeds gross");

        uint256 totalFeeAmount = instruction.sellerFeeAmount + instruction.buyerFeeAmount;
        sellerNetProceeds = instruction.grossSettlementAmount - instruction.sellerFeeAmount;
        buyerTotalOutflow = instruction.grossSettlementAmount + instruction.buyerFeeAmount;

        _transferExactFrom(
            IERC20(instruction.productTokenAddress),
            instruction.seller,
            instruction.productRecipient,
            instruction.tokenAmount,
            "unsupported product token"
        );

        if (sellerNetProceeds > 0) {
            _transferExactFrom(
                IERC20(instruction.settlementTokenAddress),
                instruction.buyer,
                instruction.settlementRecipient,
                sellerNetProceeds,
                "unsupported settlement token"
            );
        }

        if (totalFeeAmount > 0) {
            require(instruction.feeRecipient != address(0), "fee recipient=0");
            _transferExactFrom(
                IERC20(instruction.settlementTokenAddress),
                instruction.buyer,
                instruction.feeRecipient,
                totalFeeAmount,
                "unsupported settlement token"
            );
        }

        emit TradeSettled(
            instruction.seller,
            instruction.buyer,
            instruction.productRecipient,
            instruction.settlementRecipient,
            instruction.tokenAmount,
            instruction.grossSettlementAmount,
            instruction.sellerFeeAmount,
            instruction.buyerFeeAmount
        );
    }

    function _transferExactFrom(
        IERC20 token,
        address sender,
        address recipient,
        uint256 amount,
        string memory errorMessage
    ) internal {
        uint256 balanceBefore = token.balanceOf(recipient);
        token.safeTransferFrom(sender, recipient, amount);
        uint256 balanceAfter = token.balanceOf(recipient);
        require(balanceAfter - balanceBefore == amount, errorMessage);
    }

    function _onlyMatchingEngine() internal view {
        require(msg.sender == matchingEngine, "matching engine only");
    }
}
