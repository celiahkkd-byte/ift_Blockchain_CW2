// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../interfaces/IERC20.sol";

library SafeTransferLib {
    function safeTransfer(IERC20 token, address recipient, uint256 amount) internal {
        (bool success, bytes memory returnData) =
            address(token).call(abi.encodeWithSelector(IERC20.transfer.selector, recipient, amount));
        require(_didSucceed(success, returnData), "transfer failed");
    }

    function safeTransferFrom(IERC20 token, address sender, address recipient, uint256 amount) internal {
        (bool success, bytes memory returnData) =
            address(token).call(abi.encodeWithSelector(IERC20.transferFrom.selector, sender, recipient, amount));
        require(_didSucceed(success, returnData), "transferFrom failed");
    }

    function _didSucceed(bool success, bytes memory returnData) private pure returns (bool) {
        if (!success) {
            return false;
        }

        if (returnData.length == 0) {
            return true;
        }

        if (returnData.length == 32) {
            return abi.decode(returnData, (bool));
        }

        return false;
    }
}
