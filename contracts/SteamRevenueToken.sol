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
        uint256 grossAmount;
        uint256 holderAmount;
        uint256 residualAmount;
        uint256 timestamp;
        string periodLabel;
        string distributionMemo;
        string reportURI;
        bytes32 reportHash;
    }

    struct DistributionSnapshot {
        uint256 distributionIndex;
        uint256 totalSupplyAtSnapshot;
        uint256 treasuryBalanceAtSnapshot;
        uint256 holderRevenueShareBpsAtSnapshot;
        uint256 buybackPricePerTokenAtSnapshot;
        uint256 timestamp;
        string periodLabel;
    }

    uint256 public constant MAGNITUDE = 2 ** 128;
    uint256 public constant BPS_SCALE = 10_000;
    uint256 public constant DEFAULT_MINIMUM_BUYBACK_NOTICE_PERIOD = 7 days;

    string public assetReference;
    string public contractURI;
    string public assetDocumentURI;
    string public policyURI;
    address public referenceOracle;
    bool public paused;
    address public treasury;
    uint256 public holderRevenueShareBps;
    address public residualRevenueRecipient;
    uint256 public buybackPricePerToken;
    uint256 public buybackReserveBalance;
    bool public buybackActive;
    uint256 public buybackWindowStart;
    uint256 public buybackWindowEnd;
    uint256 public minimumBuybackNoticePeriod;

    IERC20 private immutable PAYOUT_TOKEN;
    uint256 private immutable MAX_SUPPLY;
    uint256 public totalGrossRevenueReported;
    uint256 public totalRevenueDeposited;
    uint256 public totalRevenueClaimed;
    uint256 public totalResidualRevenueAllocated;

    uint256 public magnifiedRevenuePerShare;
    mapping(address => int256) public magnifiedRevenueCorrections;
    mapping(address => uint256) public withdrawnRevenue;
    mapping(bytes32 => bool) private _processedDistributionPeriods;

    DistributionRecord[] private _distributionHistory;
    DistributionSnapshot[] private _distributionSnapshots;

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
    event TreasuryUpdated(address indexed previousTreasury, address indexed newTreasury);
    event TreasuryInventoryReleased(
        address indexed treasury,
        address indexed recipient,
        uint256 amount,
        string trancheLabel
    );
    event ContractURIUpdated(string previousURI, string newURI);
    event AssetDocumentURIUpdated(string previousURI, string newURI);
    event PolicyURIUpdated(string previousURI, string newURI);
    event ReferenceOracleUpdated(address indexed previousOracle, address indexed newOracle);
    event HolderRevenueShareUpdated(uint256 previousShareBps, uint256 newShareBps);
    event ResidualRevenueRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
    event BuybackPriceUpdated(uint256 previousPricePerToken, uint256 newPricePerToken);
    event BuybackStatusUpdated(bool buybackActive);
    event BuybackWindowUpdated(
        uint256 previousWindowStart,
        uint256 previousWindowEnd,
        uint256 newWindowStart,
        uint256 newWindowEnd
    );
    event MinimumBuybackNoticePeriodUpdated(uint256 previousNoticePeriod, uint256 newNoticePeriod);
    event BuybackReserveFunded(address indexed caller, uint256 amount);
    event BuybackReserveWithdrawn(address indexed recipient, uint256 amount);
    event TokensRedeemed(address indexed account, uint256 tokenAmount, uint256 payoutAmount);
    event DistributionPeriodRegistered(string periodLabel, bytes32 indexed periodKey);
    event DistributionSnapshotRecorded(
        uint256 indexed snapshotIndex,
        uint256 indexed distributionIndex,
        string periodLabel,
        uint256 totalSupplyAtSnapshot,
        uint256 treasuryBalanceAtSnapshot,
        uint256 holderRevenueShareBpsAtSnapshot,
        uint256 buybackPricePerTokenAtSnapshot
    );
    event GrossRevenueProcessed(
        uint256 indexed index,
        uint256 grossAmount,
        uint256 holderAmount,
        uint256 residualAmount,
        string periodLabel,
        string distributionMemo,
        string reportURI,
        bytes32 indexed reportHash
    );

    constructor(
        address initialOwner,
        address treasuryAddress,
        address payoutTokenAddress,
        uint256 initialSupply,
        string memory assetReference_,
        string memory contractUri_,
        string memory assetDocumentUri_,
        string memory policyUri_
    ) ERC20Base("Steam Revenue Token", "SVT", 18) Owned(initialOwner) {
        require(treasuryAddress != address(0), "treasury=0");
        require(payoutTokenAddress != address(0), "payout=0");

        PAYOUT_TOKEN = IERC20(payoutTokenAddress);
        MAX_SUPPLY = initialSupply;
        assetReference = assetReference_;
        contractURI = contractUri_;
        assetDocumentURI = assetDocumentUri_;
        policyURI = policyUri_;
        treasury = treasuryAddress;
        holderRevenueShareBps = BPS_SCALE;
        residualRevenueRecipient = treasuryAddress;
        minimumBuybackNoticePeriod = DEFAULT_MINIMUM_BUYBACK_NOTICE_PERIOD;

        _mint(treasuryAddress, initialSupply);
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
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash);
        _registerDistributionPeriod(periodLabel);
        require(PAYOUT_TOKEN.transferFrom(msg.sender, address(this), amount), "transferFrom failed");

        totalGrossRevenueReported += amount;
        _allocateHolderRevenue(amount);
        _recordDistribution(amount, amount, 0, periodLabel, distributionMemo, reportUri_, reportHash);
        _recordDistributionSnapshot(_distributionHistory.length - 1, periodLabel);

        emit RevenueDeposited(_distributionHistory.length - 1, amount, periodLabel, distributionMemo, reportUri_, reportHash);
    }

    function depositGrossRevenue(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwner nonReentrant returns (uint256 holderAmount, uint256 residualAmount) {
        require(grossAmount > 0, "amount=0");
        require(totalSupply > 0, "supply=0");
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash);
        _registerDistributionPeriod(periodLabel);

        holderAmount = (grossAmount * holderRevenueShareBps) / BPS_SCALE;
        require(holderAmount > 0, "holder share=0");
        residualAmount = grossAmount - holderAmount;

        require(PAYOUT_TOKEN.transferFrom(msg.sender, address(this), grossAmount), "transferFrom failed");

        if (residualAmount > 0) {
            require(PAYOUT_TOKEN.transfer(residualRevenueRecipient, residualAmount), "residual transfer failed");
        }

        totalGrossRevenueReported += grossAmount;
        totalResidualRevenueAllocated += residualAmount;
        _allocateHolderRevenue(holderAmount);
        _recordDistribution(grossAmount, holderAmount, residualAmount, periodLabel, distributionMemo, reportUri_, reportHash);
        _recordDistributionSnapshot(_distributionHistory.length - 1, periodLabel);

        emit GrossRevenueProcessed(
            _distributionHistory.length - 1,
            grossAmount,
            holderAmount,
            residualAmount,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash
        );
        emit RevenueDeposited(
            _distributionHistory.length - 1, holderAmount, periodLabel, distributionMemo, reportUri_, reportHash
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

    function setPolicyURI(string calldata newPolicyURI) external onlyOwner {
        emit PolicyURIUpdated(policyURI, newPolicyURI);
        policyURI = newPolicyURI;
    }

    function setReferenceOracle(address newOracle) external onlyOwner {
        emit ReferenceOracleUpdated(referenceOracle, newOracle);
        referenceOracle = newOracle;
    }

    function setTreasury(address newTreasury) external onlyOwner {
        require(newTreasury != address(0), "treasury=0");

        address previousTreasury = treasury;
        if (newTreasury == previousTreasury) {
            return;
        }

        require(balanceOf(previousTreasury) == 0, "inventory not migrated");

        treasury = newTreasury;
        emit TreasuryUpdated(previousTreasury, newTreasury);

        if (residualRevenueRecipient == previousTreasury) {
            residualRevenueRecipient = newTreasury;
            emit ResidualRevenueRecipientUpdated(previousTreasury, newTreasury);
        }
    }

    function releaseTreasuryInventory(address recipient, uint256 amount, string calldata trancheLabel)
        external
        returns (bool)
    {
        require(msg.sender == treasury, "treasury only");
        require(recipient != address(0), "recipient=0");
        require(bytes(trancheLabel).length > 0, "tranche empty");

        _transfer(msg.sender, recipient, amount);
        emit TreasuryInventoryReleased(msg.sender, recipient, amount, trancheLabel);
        return true;
    }

    function setHolderRevenueShareBps(uint256 newShareBps) external onlyOwner {
        require(newShareBps > 0 && newShareBps <= BPS_SCALE, "share out of range");
        emit HolderRevenueShareUpdated(holderRevenueShareBps, newShareBps);
        holderRevenueShareBps = newShareBps;
    }

    function setResidualRevenueRecipient(address newRecipient) external onlyOwner {
        require(newRecipient != address(0), "recipient=0");
        emit ResidualRevenueRecipientUpdated(residualRevenueRecipient, newRecipient);
        residualRevenueRecipient = newRecipient;
    }

    function setBuybackPricePerToken(uint256 newPricePerToken) external onlyOwner {
        require(newPricePerToken > 0, "price=0");
        emit BuybackPriceUpdated(buybackPricePerToken, newPricePerToken);
        buybackPricePerToken = newPricePerToken;
    }

    function setBuybackActive(bool active) external onlyOwner {
        buybackActive = active;
        emit BuybackStatusUpdated(active);
    }

    function setBuybackWindow(uint256 newWindowStart, uint256 newWindowEnd) external onlyOwner {
        require(
            (newWindowStart == 0 && newWindowEnd == 0) || (newWindowStart < newWindowEnd),
            "invalid window"
        );
        if (newWindowStart != 0 || newWindowEnd != 0) {
            require(
                newWindowStart >= block.timestamp + minimumBuybackNoticePeriod,
                "notice too short"
            );
        }

        emit BuybackWindowUpdated(buybackWindowStart, buybackWindowEnd, newWindowStart, newWindowEnd);
        buybackWindowStart = newWindowStart;
        buybackWindowEnd = newWindowEnd;
    }

    function setMinimumBuybackNoticePeriod(uint256 newNoticePeriod) external onlyOwner {
        emit MinimumBuybackNoticePeriodUpdated(minimumBuybackNoticePeriod, newNoticePeriod);
        minimumBuybackNoticePeriod = newNoticePeriod;
    }

    function fundBuybackReserve(uint256 amount) external onlyOwner nonReentrant {
        require(amount > 0, "amount=0");
        require(PAYOUT_TOKEN.transferFrom(msg.sender, address(this), amount), "transferFrom failed");
        buybackReserveBalance += amount;
        emit BuybackReserveFunded(msg.sender, amount);
    }

    function withdrawBuybackReserve(address recipient, uint256 amount) external onlyOwner nonReentrant {
        require(recipient != address(0), "recipient=0");
        require(amount > 0, "amount=0");
        require(buybackReserveBalance >= amount, "reserve");
        buybackReserveBalance -= amount;
        require(PAYOUT_TOKEN.transfer(recipient, amount), "transfer failed");
        emit BuybackReserveWithdrawn(recipient, amount);
    }

    function quoteBuyback(uint256 tokenAmount) public view returns (uint256 payoutAmount) {
        require(buybackPricePerToken > 0, "price=0");
        return (tokenAmount * buybackPricePerToken) / _tokenUnit();
    }

    function isBuybackWindowOpen() public view returns (bool) {
        if (buybackWindowStart == 0 && buybackWindowEnd == 0) {
            return true;
        }

        return block.timestamp >= buybackWindowStart && block.timestamp <= buybackWindowEnd;
    }

    function isDistributionPeriodProcessed(string calldata periodLabel) external view returns (bool) {
        return _processedDistributionPeriods[_distributionPeriodKey(periodLabel)];
    }

    function redeemToBuyback(uint256 tokenAmount) external nonReentrant returns (uint256 payoutAmount) {
        require(buybackActive, "buyback inactive");
        require(isBuybackWindowOpen(), "window closed");
        require(tokenAmount > 0, "amount=0");

        payoutAmount = quoteBuyback(tokenAmount);
        require(payoutAmount > 0, "payout=0");
        require(buybackReserveBalance >= payoutAmount, "reserve");

        buybackReserveBalance -= payoutAmount;
        _burn(msg.sender, tokenAmount);
        require(PAYOUT_TOKEN.transfer(msg.sender, payoutAmount), "transfer failed");

        emit TokensRedeemed(msg.sender, tokenAmount, payoutAmount);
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

    function payoutTokenAvailableForClaims() external view returns (uint256) {
        return _availablePayoutTokenForClaims();
    }

    function distributionCount() external view returns (uint256) {
        return _distributionHistory.length;
    }

    function snapshotCount() external view returns (uint256) {
        return _distributionSnapshots.length;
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
            record.holderAmount,
            record.timestamp,
            record.periodLabel,
            record.distributionMemo,
            record.reportURI,
            record.reportHash
        );
    }

    function distributionBreakdownAt(uint256 index)
        external
        view
        returns (
            uint256 grossAmount,
            uint256 holderAmount,
            uint256 residualAmount,
            uint256 timestamp,
            string memory periodLabel,
            string memory distributionMemo,
            string memory reportURI,
            bytes32 reportHash
        )
    {
        DistributionRecord storage record = _distributionHistory[index];
        return (
            record.grossAmount,
            record.holderAmount,
            record.residualAmount,
            record.timestamp,
            record.periodLabel,
            record.distributionMemo,
            record.reportURI,
            record.reportHash
        );
    }

    function snapshotAt(uint256 index)
        external
        view
        returns (
            uint256 distributionIndex,
            uint256 totalSupplyAtSnapshot,
            uint256 treasuryBalanceAtSnapshot,
            uint256 holderRevenueShareBpsAtSnapshot,
            uint256 buybackPricePerTokenAtSnapshot,
            uint256 timestamp,
            string memory periodLabel
        )
    {
        DistributionSnapshot storage snapshot = _distributionSnapshots[index];
        return (
            snapshot.distributionIndex,
            snapshot.totalSupplyAtSnapshot,
            snapshot.treasuryBalanceAtSnapshot,
            snapshot.holderRevenueShareBpsAtSnapshot,
            snapshot.buybackPricePerTokenAtSnapshot,
            snapshot.timestamp,
            snapshot.periodLabel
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
        require(_availablePayoutTokenForClaims() >= claimedAmount, "claims liquidity");

        withdrawnRevenue[account] += claimedAmount;
        totalRevenueClaimed += claimedAmount;
        require(PAYOUT_TOKEN.transfer(account, claimedAmount), "transfer failed");

        emit RevenueClaimed(caller, account, claimedAmount);
    }

    function _requireDistributionMetadata(
        string calldata periodLabel,
        string calldata reportUri_,
        bytes32 reportHash
    ) internal pure {
        require(bytes(periodLabel).length > 0, "period empty");
        require(bytes(reportUri_).length > 0 || reportHash != bytes32(0), "report missing");
    }

    function _allocateHolderRevenue(uint256 amount) internal {
        magnifiedRevenuePerShare += (amount * MAGNITUDE) / totalSupply;
        totalRevenueDeposited += amount;
    }

    function _recordDistribution(
        uint256 grossAmount,
        uint256 holderAmount,
        uint256 residualAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) internal {
        _distributionHistory.push(
            DistributionRecord({
                grossAmount: grossAmount,
                holderAmount: holderAmount,
                residualAmount: residualAmount,
                timestamp: block.timestamp,
                periodLabel: periodLabel,
                distributionMemo: distributionMemo,
                reportURI: reportUri_,
                reportHash: reportHash
            })
        );
    }

    function _recordDistributionSnapshot(uint256 distributionIndex, string calldata periodLabel) internal {
        _distributionSnapshots.push(
            DistributionSnapshot({
                distributionIndex: distributionIndex,
                totalSupplyAtSnapshot: totalSupply,
                treasuryBalanceAtSnapshot: balanceOf(treasury),
                holderRevenueShareBpsAtSnapshot: holderRevenueShareBps,
                buybackPricePerTokenAtSnapshot: buybackPricePerToken,
                timestamp: block.timestamp,
                periodLabel: periodLabel
            })
        );

        emit DistributionSnapshotRecorded(
            _distributionSnapshots.length - 1,
            distributionIndex,
            periodLabel,
            totalSupply,
            balanceOf(treasury),
            holderRevenueShareBps,
            buybackPricePerToken
        );
    }

    function _registerDistributionPeriod(string calldata periodLabel) internal {
        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        require(!_processedDistributionPeriods[periodKey], "period already processed");
        _processedDistributionPeriods[periodKey] = true;
        emit DistributionPeriodRegistered(periodLabel, periodKey);
    }

    function _distributionPeriodKey(string calldata periodLabel) internal pure returns (bytes32) {
        return keccak256(bytes(periodLabel));
    }

    function _availablePayoutTokenForClaims() internal view returns (uint256) {
        uint256 payoutBalance = PAYOUT_TOKEN.balanceOf(address(this));

        if (payoutBalance <= buybackReserveBalance) {
            return 0;
        }

        return payoutBalance - buybackReserveBalance;
    }

    function _tokenUnit() internal view returns (uint256) {
        return 10 ** decimals();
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
