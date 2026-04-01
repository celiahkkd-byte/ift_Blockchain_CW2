// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library ECDSA {
    bytes32 private constant _MALLEABILITY_THRESHOLD =
        0x7fffffffffffffffffffffffffffffff5d576e7357a4501ddfe92f46681b20a0;

    function recover(bytes32 digest, bytes memory signature) internal pure returns (address signer) {
        bytes32 r;
        bytes32 s;
        uint8 v;

        if (signature.length == 65) {
            assembly {
                r := mload(add(signature, 0x20))
                s := mload(add(signature, 0x40))
                v := byte(0, mload(add(signature, 0x60)))
            }
        } else if (signature.length == 64) {
            bytes32 vs;
            assembly {
                r := mload(add(signature, 0x20))
                vs := mload(add(signature, 0x40))
            }
            s = vs & bytes32(0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff);
            v = uint8((uint256(vs) >> 255) + 27);
        } else {
            revert("invalid signature length");
        }

        require(uint256(s) <= uint256(_MALLEABILITY_THRESHOLD), "invalid signature s");
        require(v == 27 || v == 28, "invalid signature v");

        signer = ecrecover(digest, v, r, s);
        require(signer != address(0), "invalid signature");
    }
}
