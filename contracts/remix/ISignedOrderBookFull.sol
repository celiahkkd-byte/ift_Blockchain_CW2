// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface ISignedOrderBookFull is IRemixOwned {
    function ORDER_TYPEHASH() external view returns (bytes32);
    function BPS_SCALE() external view returns (uint256);
    function matchingEngine() external view returns (address);
    function filledTokenAmount(bytes32 orderHash) external view returns (uint256);
    function cancelledOrders(bytes32 orderHash) external view returns (bool);
    function cancelledNonces(address maker, uint256 nonce) external view returns (bool);
    function minimumValidNonce(address maker) external view returns (uint256);

    function setMatchingEngine(address newMatchingEngine) external;
    function domainSeparator() external view returns (bytes32);
    function hashOrderStruct(IRemixSharedTypes.MakerOrder memory order) external pure returns (bytes32);
    function hashOrder(IRemixSharedTypes.MakerOrder memory order) external view returns (bytes32);
    function validateOrder(IRemixSharedTypes.MakerOrder calldata order, bytes calldata signature)
        external
        view
        returns (bytes32 orderHash, uint256 currentFilledAmount, uint256 remainingTokenAmount);
    function consumeOrderFill(IRemixSharedTypes.MakerOrder calldata order, bytes calldata signature, uint256 fillAmount)
        external
        returns (bytes32 orderHash, uint256 totalFilledAmount, uint256 remainingAfterFill);
    function cancelNonce(uint256 nonce) external;
    function invalidateUpTo(uint256 newMinimumNonce) external;
    function cancelOrder(IRemixSharedTypes.MakerOrder calldata order) external;
}
