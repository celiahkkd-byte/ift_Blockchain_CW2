// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IRemixOwned} from "./IRemixCommon.sol";
import {IRemixSharedTypes} from "./IRemixSharedTypes.sol";

interface ISettlementRouterFull is IRemixOwned {
    function matchingEngine() external view returns (address);
    function setMatchingEngine(address newMatchingEngine) external;
    function settleMatchedOrder(IRemixSharedTypes.SettlementInstruction calldata instruction)
        external
        returns (uint256 sellerNetProceeds, uint256 buyerTotalOutflow);
}
