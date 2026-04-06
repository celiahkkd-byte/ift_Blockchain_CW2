// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IRemixOwned {
    function owner() external view returns (address);
    function pendingOwner() external view returns (address);
    function transferOwnership(address newOwner) external;
    function cancelOwnershipTransfer() external;
    function acceptOwnership() external;
}

interface IRemixERC20Full {
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);
    function decimals() external view returns (uint8);
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function allowance(address accountOwner, address spender) external view returns (uint256);
    function transfer(address recipient, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function transferFrom(address sender, address recipient, uint256 amount) external returns (bool);
    function increaseAllowance(address spender, uint256 addedValue) external returns (bool);
    function decreaseAllowance(address spender, uint256 subtractedValue) external returns (bool);
}

interface IRemixTimelockedGovernance {
    function MINIMUM_GOVERNANCE_DELAY() external view returns (uint256);
    function governanceDelay() external view returns (uint256);
}

interface IRemixTimelockedRecovery {
    function MINIMUM_RECOVERY_DELAY() external view returns (uint256);
    function DEFAULT_RECOVERY_DELAY() external view returns (uint256);
    function recoveryDelay() external view returns (uint256);
    function recoveryRequest()
        external
        view
        returns (address tokenAddress, address recipient, uint256 amount, uint256 executeAfter, bool pending);
}
