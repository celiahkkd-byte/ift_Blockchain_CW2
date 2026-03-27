// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";

contract PrimaryIssuancePool is Owned, ReentrancyGuard {
    IERC20 private immutable SALE_TOKEN;
    IERC20 private immutable PAYMENT_TOKEN;
    uint256 private immutable SALE_TOKEN_UNIT;

    address public proceedsRecipient;
    uint256 public pricePerToken;
    bool public saleClosed;
    uint256 public totalPaymentsCollected;
    uint256 public totalTokensSold;

    event ProceedsRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
    event PriceUpdated(uint256 previousPrice, uint256 newPrice);
    event SaleStatusUpdated(bool saleClosed);
    event TokensPurchased(address indexed buyer, address indexed recipient, uint256 paymentAmount, uint256 tokenAmount);
    event UnsoldInventoryWithdrawn(address indexed recipient, uint256 amount);
    event UnsupportedTokenRecovered(address indexed token, address indexed recipient, uint256 amount);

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

    function setProceedsRecipient(address newRecipient) external onlyOwner {
        require(newRecipient != address(0), "recipient=0");
        emit ProceedsRecipientUpdated(proceedsRecipient, newRecipient);
        proceedsRecipient = newRecipient;
    }

    function setPricePerToken(uint256 newPricePerToken) external onlyOwner {
        require(newPricePerToken > 0, "price=0");
        emit PriceUpdated(pricePerToken, newPricePerToken);
        pricePerToken = newPricePerToken;
    }

    function setSaleClosed(bool closed) external onlyOwner {
        saleClosed = closed;
        emit SaleStatusUpdated(closed);
    }

    function withdrawUnsoldInventory(address recipient, uint256 amount) external onlyOwner {
        require(recipient != address(0), "recipient=0");
        require(amount > 0, "amount=0");
        require(SALE_TOKEN.transfer(recipient, amount), "transfer failed");

        emit UnsoldInventoryWithdrawn(recipient, amount);
    }

    function recoverUnsupportedToken(address tokenAddress, address recipient, uint256 amount) external onlyOwner {
        require(tokenAddress != address(0), "token=0");
        require(tokenAddress != address(SALE_TOKEN), "protected token");
        require(tokenAddress != address(PAYMENT_TOKEN), "protected token");
        require(recipient != address(0), "recipient=0");
        require(IERC20(tokenAddress).transfer(recipient, amount), "transfer failed");

        emit UnsupportedTokenRecovered(tokenAddress, recipient, amount);
    }

    function _processPurchase(address buyer, address recipient, uint256 paymentAmount, uint256 tokenAmount) internal {
        require(!saleClosed, "sale closed");
        require(recipient != address(0), "recipient=0");
        require(SALE_TOKEN.balanceOf(address(this)) >= tokenAmount, "insufficient inventory");
        require(PAYMENT_TOKEN.transferFrom(buyer, proceedsRecipient, paymentAmount), "payment failed");
        require(SALE_TOKEN.transfer(recipient, tokenAmount), "token transfer failed");

        totalPaymentsCollected += paymentAmount;
        totalTokensSold += tokenAmount;

        emit TokensPurchased(buyer, recipient, paymentAmount, tokenAmount);
    }

    function _ceilDiv(uint256 left, uint256 right) internal pure returns (uint256) {
        return left == 0 ? 0 : ((left - 1) / right) + 1;
    }
}
