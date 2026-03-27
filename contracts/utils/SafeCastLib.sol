// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library SafeCastLib {
    function toUint8(uint256 value) internal pure returns (uint8 result) {
        require(value <= type(uint8).max, "uint8 overflow");
        // forge-lint: disable-next-line(unsafe-typecast)
        result = uint8(value);
    }

    function toInt256(uint256 value) internal pure returns (int256 result) {
        require(value <= uint256(type(int256).max), "int256 overflow");
        // forge-lint: disable-next-line(unsafe-typecast)
        result = int256(value);
    }

    function toUint256(int256 value) internal pure returns (uint256 result) {
        require(value >= 0, "uint256 underflow");
        // forge-lint: disable-next-line(unsafe-typecast)
        result = uint256(value);
    }
}
