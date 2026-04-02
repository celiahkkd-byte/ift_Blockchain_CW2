// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library MarketTypes {
    enum Side {
        SELL,
        BUY
    }

    struct MakerOrder {
        address maker;
        address authorizedTaker;
        address productToken;
        address settlementToken;
        uint256 totalTokenAmount;
        uint256 limitPrice;
        uint256 minFillAmount;
        uint256 expiry;
        uint256 nonce;
        uint256 maxFeeBps;
        Side side;
        bytes32 orderClass;
    }
}
