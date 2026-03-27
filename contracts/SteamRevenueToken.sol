// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {ERC20Base} from "./token/ERC20Base.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {SafeCastLib} from "./utils/SafeCastLib.sol";

contract SteamRevenueToken is ERC20Base, Owned, ReentrancyGuard {
    using SafeCastLib for int256;
    using SafeCastLib for uint256;

    struct DistributionRecord {
        uint256 amount;
        uint256 timestamp;
        string periodLabel;
        string distributionMemo;
        string reportURI;
        bytes32 reportHash;
    }

    uint256 public constant MAGNITUDE = 2 ** 128;

    string public assetReference;
    string public contractURI;
    string public assetDocumentURI;
    bool public paused;

    IERC20 private immutable PAYOUT_TOKEN;
    uint256 private immutable MAX_SUPPLY;
    uint256 public totalRevenueDeposited;
    uint256 public totalRevenueClaimed;

    uint256 public magnifiedRevenuePerShare;
    mapping(address => int256) public magnifiedRevenueCorrections;
    mapping(address => uint256) public withdrawnRevenue;

    DistributionRecord[] private _distributionHistory;

    event Paused(address indexed account);
    event Unpaused(address indexed account);
    event RevenueDeposited(
        uint256 indexed index,
        uint256 amount,
        string periodLabel,
        string distributionMemo,
        string reportURI,
        bytes32 indexed reportHash
    );
    event RevenueClaimed(address indexed caller, address indexed account, uint256 amount);
    event UnsupportedTokenRecovered(address indexed token, address indexed recipient, uint256 amount);
    event ContractURIUpdated(string previousURI, string newURI);
    event AssetDocumentURIUpdated(string previousURI, string newURI);

    constructor(
        address initialOwner,
        address treasury,
        address payoutTokenAddress,
        uint256 initialSupply,
        string memory assetReference_,
        string memory contractUri_,
        string memory assetDocumentUri_
    ) ERC20Base("Steam Revenue Token", "SVT", 18) Owned(initialOwner) {
        require(treasury != address(0), "treasury=0");
        require(payoutTokenAddress != address(0), "payout=0");

        PAYOUT_TOKEN = IERC20(payoutTokenAddress);
        MAX_SUPPLY = initialSupply;
        assetReference = assetReference_;
        contractURI = contractUri_;
        assetDocumentURI = assetDocumentUri_;

        _mint(treasury, initialSupply);
    }

    function payoutToken() public view returns (IERC20) {
        return PAYOUT_TOKEN;
    }

    function maxSupply() public view returns (uint256) {
        return MAX_SUPPLY;
    }

    function pause() external onlyOwner {
        require(!paused, "already paused");
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyOwner {
        require(paused, "not paused");
        paused = false;
        emit Unpaused(msg.sender);
    }

    function depositRevenue(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwner nonReentrant {
        require(amount > 0, "amount=0");
        require(totalSupply > 0, "supply=0");
        require(bytes(periodLabel).length > 0, "period empty");
        require(bytes(reportUri_).length > 0 || reportHash != bytes32(0), "report missing");
        require(PAYOUT_TOKEN.transferFrom(msg.sender, address(this), amount), "transferFrom failed");

        magnifiedRevenuePerShare += (amount * MAGNITUDE) / totalSupply;
        totalRevenueDeposited += amount;

        _distributionHistory.push(
            DistributionRecord({
                amount: amount,
                timestamp: block.timestamp,
                periodLabel: periodLabel,
                distributionMemo: distributionMemo,
                reportURI: reportUri_,
                reportHash: reportHash
            })
        );

        emit RevenueDeposited(
            _distributionHistory.length - 1, amount, periodLabel, distributionMemo, reportUri_, reportHash
        );
    }

    function setContractURI(string calldata newContractURI) external onlyOwner {
        emit ContractURIUpdated(contractURI, newContractURI);
        contractURI = newContractURI;
    }

    function setAssetDocumentURI(string calldata newAssetDocumentURI) external onlyOwner {
        emit AssetDocumentURIUpdated(assetDocumentURI, newAssetDocumentURI);
        assetDocumentURI = newAssetDocumentURI;
    }

    function claimRevenue() external nonReentrant returns (uint256 claimedAmount) {
        claimedAmount = _claimRevenueFor(msg.sender, msg.sender);
    }

    function claimRevenueFor(address account) external nonReentrant returns (uint256 claimedAmount) {
        require(account != address(0), "account=0");
        claimedAmount = _claimRevenueFor(msg.sender, account);
    }

    function withdrawableRevenueOf(address account) public view returns (uint256) {
        uint256 accumulative = accumulativeRevenueOf(account);
        uint256 alreadyWithdrawn = withdrawnRevenue[account];

        if (accumulative <= alreadyWithdrawn) {
            return 0;
        }

        return accumulative - alreadyWithdrawn;
    }

    function accumulativeRevenueOf(address account) public view returns (uint256) {
        int256 corrected =
            (magnifiedRevenuePerShare * balanceOf(account)).toInt256() + magnifiedRevenueCorrections[account];

        if (corrected <= 0) {
            return 0;
        }

        return corrected.toUint256() / MAGNITUDE;
    }

    function payoutTokenBalance() external view returns (uint256) {
        return PAYOUT_TOKEN.balanceOf(address(this));
    }

    function unclaimedRevenueBalance() external view returns (uint256) {
        return totalRevenueDeposited - totalRevenueClaimed;
    }

    function distributionCount() external view returns (uint256) {
        return _distributionHistory.length;
    }

    function distributionAt(uint256 index)
        external
        view
        returns (
            uint256 amount,
            uint256 timestamp,
            string memory periodLabel,
            string memory distributionMemo,
            string memory reportURI,
            bytes32 reportHash
        )
    {
        DistributionRecord storage record = _distributionHistory[index];
        return (
            record.amount,
            record.timestamp,
            record.periodLabel,
            record.distributionMemo,
            record.reportURI,
            record.reportHash
        );
    }

    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }

    function burnFrom(address account, uint256 amount) external {
        uint256 currentAllowance = allowance(account, msg.sender);

        if (currentAllowance != type(uint256).max) {
            require(currentAllowance >= amount, "allowance");

            unchecked {
                _approve(account, msg.sender, currentAllowance - amount);
            }
        }

        _burn(account, amount);
    }

    function recoverUnsupportedToken(address tokenAddress, address recipient, uint256 amount) external onlyOwner {
        require(tokenAddress != address(0), "token=0");
        require(tokenAddress != address(PAYOUT_TOKEN), "protected token");
        require(tokenAddress != address(this), "protected token");
        require(recipient != address(0), "recipient=0");
        require(IERC20(tokenAddress).transfer(recipient, amount), "transfer failed");

        emit UnsupportedTokenRecovered(tokenAddress, recipient, amount);
    }

    function _claimRevenueFor(address caller, address account) internal returns (uint256 claimedAmount) {
        claimedAmount = withdrawableRevenueOf(account);
        require(claimedAmount > 0, "nothing claimable");

        withdrawnRevenue[account] += claimedAmount;
        totalRevenueClaimed += claimedAmount;
        require(PAYOUT_TOKEN.transfer(account, claimedAmount), "transfer failed");

        emit RevenueClaimed(caller, account, claimedAmount);
    }

    function _beforeTokenTransfer(address from, address to, uint256) internal view override {
        if (from != address(0) && to != address(0)) {
            require(!paused, "token paused");
        }
    }

    function _afterTokenTransfer(address from, address to, uint256 amount) internal override {
        if (amount == 0) {
            return;
        }

        int256 correction = (magnifiedRevenuePerShare * amount).toInt256();

        if (from == address(0)) {
            magnifiedRevenueCorrections[to] -= correction;
            return;
        }

        if (to == address(0)) {
            magnifiedRevenueCorrections[from] += correction;
            return;
        }

        magnifiedRevenueCorrections[from] += correction;
        magnifiedRevenueCorrections[to] -= correction;
    }
}
