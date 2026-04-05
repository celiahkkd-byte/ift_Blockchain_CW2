// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./interfaces/IERC20.sol";
import {IRevenueDistributorHook} from "./interfaces/IRevenueDistributorHook.sol";
import {PrimaryIssuancePool} from "./PrimaryIssuancePool.sol";
import {SteamRevenueToken} from "./SteamRevenueToken.sol";
import {IRoleManager} from "./interfaces/IRoleManager.sol";
import {IRevenueDistributorMigrationControl} from "./interfaces/IMigrationControl.sol";
import {Owned} from "./utils/Owned.sol";
import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {SafeCastLib} from "./utils/SafeCastLib.sol";
import {SafeTransferLib} from "./utils/SafeTransferLib.sol";
import {SystemRoles} from "./utils/SystemRoles.sol";
import {TimelockedGovernance} from "./utils/TimelockedGovernance.sol";
import {TimelockedRecovery} from "./utils/TimelockedRecovery.sol";

contract RevenueDistributor is
    Owned,
    ReentrancyGuard,
    IRevenueDistributorHook,
    TimelockedGovernance,
    TimelockedRecovery,
    IRevenueDistributorMigrationControl
{
    using SafeCastLib for int256;
    using SafeCastLib for uint256;
    using SafeTransferLib for IERC20;

    enum ReportHashAlgorithm {
        NONE,
        KECCAK256,
        SHA256
    }

    struct DistributionRecord {
        uint256 grossAmount;
        uint256 holderAmount;
        uint256 residualAmount;
        uint256 eligibleSupplyAtDeposit;
        uint256 timestamp;
        string periodLabel;
        string distributionMemo;
        string reportURI;
        bytes32 reportHash;
        ReportHashAlgorithm reportHashAlgorithm;
    }

    struct DistributionSnapshot {
        uint256 distributionIndex;
        uint256 totalSupplyAtSnapshot;
        uint256 treasuryInventoryAtSnapshot;
        uint256 salePoolInventoryAtSnapshot;
        uint256 eligibleSupplyAtSnapshot;
        uint256 holderRevenueShareBpsAtSnapshot;
        uint256 timestamp;
        string periodLabel;
    }

    struct PeriodObligation {
        uint256 dueAt;
        uint256 minimumDepositAmount;
        bool transferComplianceRequired;
        bool venueComplianceRequired;
        bool reportFiled;
        bool depositSatisfied;
        bool transferComplianceAttested;
        bool venueComplianceAttested;
        uint256 reportedAt;
        uint256 depositedAmount;
        string periodLabel;
        string reportURI;
        bytes32 reportHash;
        ReportHashAlgorithm reportHashAlgorithm;
    }

    struct GrossRevenueContext {
        uint256 holderAmount;
        uint256 residualAmount;
        uint256 eligibleSupply;
        uint256 balanceBefore;
        uint256 balanceAfter;
    }

    uint256 public constant MAGNITUDE = 2 ** 128;
    uint256 public constant BPS_SCALE = 10_000;
    uint256 public constant DEFAULT_GOVERNANCE_DELAY = 1 days;
    uint256 private constant MAX_SIGNED_MAGNITUDE = type(uint256).max >> 1;
    int256 private constant MAGNITUDE_INT = 2 ** 128;
    bytes32 private constant HOLDER_REVENUE_SHARE_UPDATE = keccak256("holderRevenueShareBps");
    bytes32 private constant RESIDUAL_RECIPIENT_UPDATE = keccak256("residualRevenueRecipient");

    SteamRevenueToken private immutable TOKEN;
    PrimaryIssuancePool private immutable PRIMARY_SALE_POOL;
    IERC20 private immutable SETTLEMENT_TOKEN;

    bool public paused;
    address public revenueOperator;
    address public distributionAdmin;
    address public venueRegistryAdmin;
    address public emergencyGuardian;
    address public roleManager;
    address public lifecycleController;
    address public migrationCoordinator;
    uint256 public holderRevenueShareBps;
    address public residualRevenueRecipient;
    uint256 public excludedVenueInventory;
    bool public depositsFrozenForMigration;
    bool public claimsFrozenForMigration;
    PendingUintUpdate public pendingHolderRevenueShareUpdate;
    PendingAddressUpdate public pendingResidualRevenueRecipientUpdate;

    uint256 public totalGrossRevenueReported;
    uint256 public totalRevenueDeposited;
    uint256 public totalRevenueClaimed;
    uint256 public totalResidualRevenueAllocated;
    uint256 public magnifiedRevenuePerShare;
    bool public liquidationActive;
    bool public protocolClosed;
    uint256 public liquidationActivatedAt;
    uint256 public protocolClosedAt;
    uint256 public totalLiquidationGrossReported;
    uint256 public totalLiquidationDeposited;
    uint256 public totalLiquidationClaimed;
    uint256 public totalLiquidationResidualAllocated;
    uint256 public magnifiedLiquidationPerShare;

    mapping(address => int256) public magnifiedRevenueCorrections;
    mapping(address => int256) public magnifiedLiquidationCorrections;
    mapping(address => uint256) public withdrawnRevenue;
    mapping(address => uint256) public withdrawnLiquidationRevenue;
    mapping(address => bool) public secondaryMarketVenueExcluded;
    mapping(bytes32 => bool) private _processedDistributionPeriods;
    mapping(bytes32 => PeriodObligation) private _periodObligations;

    DistributionRecord[] private _distributionHistory;
    DistributionSnapshot[] private _distributionSnapshots;
    bytes32[] private _periodObligationKeys;

    event Paused(address indexed account);
    event Unpaused(address indexed account);
    event RevenueOperatorUpdated(address indexed previousOperator, address indexed newOperator);
    event DistributionAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event VenueRegistryAdminUpdated(address indexed previousAdmin, address indexed newAdmin);
    event EmergencyGuardianUpdated(address indexed previousGuardian, address indexed newGuardian);
    event RoleManagerUpdated(address indexed previousRoleManager, address indexed newRoleManager);
    event LifecycleControllerUpdated(address indexed previousController, address indexed newController);
    event MigrationCoordinatorUpdated(address indexed previousCoordinator, address indexed newCoordinator);
    event MigrationFreezeUpdated(bool depositsFrozen, bool claimsFrozen);
    event HolderRevenueShareUpdated(uint256 previousShareBps, uint256 newShareBps);
    event ResidualRevenueRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);
    event SecondaryMarketVenueExclusionUpdated(
        address indexed venue,
        bool indexed excluded,
        uint256 venueBalance,
        uint256 excludedVenueInventory
    );
    event RevenueDeposited(
        uint256 indexed index,
        uint256 amount,
        string periodLabel,
        string distributionMemo,
        string reportURI,
        bytes32 indexed reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    );
    event GrossRevenueProcessed(
        uint256 indexed index,
        uint256 grossAmount,
        uint256 holderAmount,
        uint256 residualAmount,
        string periodLabel,
        string distributionMemo,
        string reportURI,
        bytes32 indexed reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    );
    event RevenueClaimed(address indexed caller, address indexed account, uint256 amount);
    event PeriodObligationScheduled(
        bytes32 indexed periodKey,
        string periodLabel,
        uint256 dueAt,
        uint256 minimumDepositAmount,
        bool transferComplianceRequired,
        bool venueComplianceRequired
    );
    event PeriodReportFiled(
        bytes32 indexed periodKey,
        string periodLabel,
        string reportURI,
        bytes32 indexed reportHash,
        ReportHashAlgorithm reportHashAlgorithm,
        bool transferComplianceAttested,
        bool venueComplianceAttested
    );
    event PeriodDepositProgress(
        bytes32 indexed periodKey, string periodLabel, uint256 depositedAmount, uint256 minimumDepositAmount, bool satisfied
    );
    event LiquidationActivated(address indexed caller, uint256 activatedAt);
    event LiquidationProceedsDeposited(
        uint256 grossAmount,
        uint256 holderAmount,
        uint256 residualAmount,
        string periodLabel,
        string reportURI,
        bytes32 indexed reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    );
    event LiquidationClaimed(address indexed caller, address indexed account, uint256 amount);
    event ProtocolClosed(address indexed caller, uint256 closedAt);
    event DistributionPeriodRegistered(string periodLabel, bytes32 indexed periodKey);
    event DistributionSnapshotRecorded(
        uint256 indexed snapshotIndex,
        uint256 indexed distributionIndex,
        string periodLabel,
        uint256 totalSupplyAtSnapshot,
        uint256 treasuryInventoryAtSnapshot,
        uint256 salePoolInventoryAtSnapshot,
        uint256 eligibleSupplyAtSnapshot,
        uint256 holderRevenueShareBpsAtSnapshot
    );
    modifier onlyOwnerOrRevenueOperator() {
        _onlyOwnerOrRevenueOperator();
        _;
    }

    modifier whenNotPaused() {
        _whenNotPaused();
        _;
    }

    constructor(
        address initialOwner,
        address tokenAddress,
        address primarySalePoolAddress,
        address settlementTokenAddress,
        address initialRevenueOperator,
        address initialResidualRevenueRecipient
    ) Owned(initialOwner) {
        require(tokenAddress != address(0), "token=0");
        require(primarySalePoolAddress != address(0), "pool=0");
        require(settlementTokenAddress != address(0), "settlement=0");
        require(initialResidualRevenueRecipient != address(0), "residual=0");

        TOKEN = SteamRevenueToken(tokenAddress);
        PRIMARY_SALE_POOL = PrimaryIssuancePool(primarySalePoolAddress);
        SETTLEMENT_TOKEN = IERC20(settlementTokenAddress);

        require(address(PRIMARY_SALE_POOL.saleToken()) == tokenAddress, "pool/token mismatch");

        revenueOperator = initialRevenueOperator;
        holderRevenueShareBps = BPS_SCALE;
        residualRevenueRecipient = initialResidualRevenueRecipient;
        _initializeGovernanceDelay(DEFAULT_GOVERNANCE_DELAY);
    }

    function productToken() public view returns (SteamRevenueToken) {
        return TOKEN;
    }

    function primarySalePool() public view returns (PrimaryIssuancePool) {
        return PRIMARY_SALE_POOL;
    }

    function settlementToken() public view returns (IERC20) {
        return SETTLEMENT_TOKEN;
    }

    function pause() external {
        require(
            msg.sender == owner || msg.sender == emergencyGuardian
                || _hasRole(SystemRoles.DISTRIBUTOR_GUARDIAN_ROLE, msg.sender),
            "owner/guardian only"
        );
        require(!paused, "already paused");
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyOwner {
        require(paused, "not paused");
        paused = false;
        emit Unpaused(msg.sender);
    }

    function acceptTokenBinding() external onlyOwner {
        require(TOKEN.pendingRevenueDistributor() == address(this), "not pending");
        TOKEN.acceptRevenueDistributor();
    }

    function isLiveOperationStarted() external view returns (bool) {
        return _distributionHistory.length > 0 || totalRevenueDeposited > 0 || totalRevenueClaimed > 0;
    }

    function setDistributionAdmin(address newAdmin) external onlyOwner {
        emit DistributionAdminUpdated(distributionAdmin, newAdmin);
        distributionAdmin = newAdmin;
    }

    function setRoleManager(address newRoleManager) external onlyOwner {
        require(newRoleManager == address(0) || newRoleManager.code.length > 0, "role manager not contract");
        emit RoleManagerUpdated(roleManager, newRoleManager);
        roleManager = newRoleManager;
    }

    function setLifecycleController(address newController) external onlyOwner {
        require(newController == address(0) || newController.code.length > 0, "controller not contract");
        emit LifecycleControllerUpdated(lifecycleController, newController);
        lifecycleController = newController;
    }

    function setMigrationCoordinator(address newCoordinator) external onlyOwner {
        require(newCoordinator == address(0) || newCoordinator.code.length > 0, "coordinator not contract");
        emit MigrationCoordinatorUpdated(migrationCoordinator, newCoordinator);
        migrationCoordinator = newCoordinator;
    }

    function setGovernanceDelay(uint256 newDelay) external onlyOwner {
        _setGovernanceDelay(newDelay);
    }

    function setVenueRegistryAdmin(address newAdmin) external onlyOwner {
        emit VenueRegistryAdminUpdated(venueRegistryAdmin, newAdmin);
        venueRegistryAdmin = newAdmin;
    }

    function setEmergencyGuardian(address newGuardian) external onlyOwner {
        emit EmergencyGuardianUpdated(emergencyGuardian, newGuardian);
        emergencyGuardian = newGuardian;
    }

    function schedulePeriodObligation(
        string calldata periodLabel,
        uint256 dueAt,
        uint256 minimumDepositAmount,
        bool transferComplianceRequired,
        bool venueComplianceRequired
    ) external {
        _onlyDistributionAuthority();
        _requireCanonicalPeriodLabel(periodLabel);
        require(dueAt > 0, "dueAt=0");
        require(dueAt > block.timestamp, "dueAt stale");

        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        PeriodObligation storage obligation = _periodObligations[periodKey];
        require(obligation.dueAt == 0, "obligation exists");

        obligation.dueAt = dueAt;
        obligation.minimumDepositAmount = minimumDepositAmount;
        obligation.transferComplianceRequired = transferComplianceRequired;
        obligation.venueComplianceRequired = venueComplianceRequired;
        obligation.periodLabel = periodLabel;
        _periodObligationKeys.push(periodKey);

        emit PeriodObligationScheduled(
            periodKey,
            periodLabel,
            dueAt,
            minimumDepositAmount,
            transferComplianceRequired,
            venueComplianceRequired
        );
    }

    function filePeriodReport(
        string calldata periodLabel,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm,
        bool transferComplianceAttested,
        bool venueComplianceAttested
    ) external onlyOwnerOrRevenueOperator whenNotPaused {
        require(!protocolClosed, "protocol closed");
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        PeriodObligation storage obligation = _periodObligations[periodKey];
        require(obligation.dueAt != 0, "obligation missing");
        require(!obligation.reportFiled, "report filed");
        if (obligation.transferComplianceRequired) {
            require(transferComplianceAttested, "transfer compliance missing");
        }
        if (obligation.venueComplianceRequired) {
            require(venueComplianceAttested, "venue compliance missing");
        }

        obligation.reportFiled = true;
        obligation.transferComplianceAttested = transferComplianceAttested;
        obligation.venueComplianceAttested = venueComplianceAttested;
        obligation.reportedAt = block.timestamp;
        obligation.reportURI = reportUri_;
        obligation.reportHash = reportHash;
        obligation.reportHashAlgorithm = reportHashAlgorithm;

        emit PeriodReportFiled(
            periodKey,
            periodLabel,
            reportUri_,
            reportHash,
            reportHashAlgorithm,
            transferComplianceAttested,
            venueComplianceAttested
        );
    }

    function setRevenueOperator(address newOperator) external {
        require(
            msg.sender == owner || msg.sender == distributionAdmin
                || _hasRole(SystemRoles.DISTRIBUTION_ADMIN_ROLE, msg.sender),
            "owner/distribution admin only"
        );
        emit RevenueOperatorUpdated(revenueOperator, newOperator);
        revenueOperator = newOperator;
    }

    function setSecondaryMarketVenueExcluded(address venue, bool excluded) external {
        require(
            msg.sender == owner || msg.sender == venueRegistryAdmin
                || _hasRole(SystemRoles.VENUE_REGISTRY_ADMIN_ROLE, msg.sender),
            "owner/venue registry admin only"
        );
        require(venue != address(0), "venue=0");
        require(venue != address(this), "venue=distributor");
        require(venue != address(PRIMARY_SALE_POOL), "venue=sale pool");
        require(venue != TOKEN.treasury(), "venue=treasury");

        bool currentExcluded = secondaryMarketVenueExcluded[venue];
        require(currentExcluded != excluded, "venue exclusion unchanged");

        uint256 venueBalance = TOKEN.balanceOf(venue);
        if (excluded) {
            excludedVenueInventory += venueBalance;
        } else {
            require(excludedVenueInventory >= venueBalance, "excluded inventory");
            excludedVenueInventory -= venueBalance;
        }

        secondaryMarketVenueExcluded[venue] = excluded;
        emit SecondaryMarketVenueExclusionUpdated(venue, excluded, venueBalance, excludedVenueInventory);
    }

    function setHolderRevenueShareBps(uint256 newShareBps) external {
        require(
            msg.sender == owner || msg.sender == distributionAdmin
                || _hasRole(SystemRoles.DISTRIBUTION_ADMIN_ROLE, msg.sender),
            "owner/distribution admin only"
        );
        require(newShareBps > 0 && newShareBps <= BPS_SCALE, "share out of range");
        _queueUintUpdate(pendingHolderRevenueShareUpdate, HOLDER_REVENUE_SHARE_UPDATE, newShareBps);
    }

    function cancelHolderRevenueShareBpsUpdate() external {
        require(
            msg.sender == owner || msg.sender == distributionAdmin
                || _hasRole(SystemRoles.DISTRIBUTION_ADMIN_ROLE, msg.sender),
            "owner/distribution admin only"
        );
        _cancelUintUpdate(pendingHolderRevenueShareUpdate, HOLDER_REVENUE_SHARE_UPDATE);
    }

    function executeHolderRevenueShareBpsUpdate() external {
        uint256 previousShareBps = holderRevenueShareBps;
        uint256 newShareBps = _consumeUintUpdate(pendingHolderRevenueShareUpdate, HOLDER_REVENUE_SHARE_UPDATE);
        holderRevenueShareBps = newShareBps;
        emit HolderRevenueShareUpdated(previousShareBps, newShareBps);
    }

    function setResidualRevenueRecipient(address newRecipient) external {
        require(
            msg.sender == owner || msg.sender == distributionAdmin
                || _hasRole(SystemRoles.DISTRIBUTION_ADMIN_ROLE, msg.sender),
            "owner/distribution admin only"
        );
        require(newRecipient != address(0), "recipient=0");
        _queueAddressUpdate(pendingResidualRevenueRecipientUpdate, RESIDUAL_RECIPIENT_UPDATE, newRecipient);
    }

    function cancelResidualRevenueRecipientUpdate() external {
        require(
            msg.sender == owner || msg.sender == distributionAdmin
                || _hasRole(SystemRoles.DISTRIBUTION_ADMIN_ROLE, msg.sender),
            "owner/distribution admin only"
        );
        _cancelAddressUpdate(pendingResidualRevenueRecipientUpdate, RESIDUAL_RECIPIENT_UPDATE);
    }

    function executeResidualRevenueRecipientUpdate() external {
        address previousRecipient = residualRevenueRecipient;
        address newRecipient = _consumeAddressUpdate(pendingResidualRevenueRecipientUpdate, RESIDUAL_RECIPIENT_UPDATE);
        residualRevenueRecipient = newRecipient;
        emit ResidualRevenueRecipientUpdated(previousRecipient, newRecipient);
    }

    function setMigrationFreeze(bool freezeDeposits, bool freezeClaims) external override {
        require(msg.sender == owner || msg.sender == migrationCoordinator, "owner/coordinator only");
        depositsFrozenForMigration = freezeDeposits;
        claimsFrozenForMigration = freezeClaims;
        emit MigrationFreezeUpdated(freezeDeposits, freezeClaims);
    }

    function claimableSupply() public view returns (uint256) {
        uint256 totalSupply_ = TOKEN.totalSupply();
        uint256 excludedInventory =
            TOKEN.balanceOf(TOKEN.treasury()) + TOKEN.balanceOf(address(PRIMARY_SALE_POOL)) + excludedVenueInventory;

        if (excludedInventory >= totalSupply_) {
            return 0;
        }

        return totalSupply_ - excludedInventory;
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
        if (_isExcludedHolder(account)) {
            return 0;
        }

        uint256 balance = TOKEN.balanceOf(account);
        if (balance == 0) {
            return 0;
        }

        int256 corrected = _magnifiedRevenueForBalance(balance).toInt256() + magnifiedRevenueCorrections[account];

        if (corrected <= 0) {
            return 0;
        }

        return (corrected / MAGNITUDE_INT).toUint256();
    }

    function unclaimedRevenueBalance() public view returns (uint256) {
        return totalRevenueDeposited - totalRevenueClaimed;
    }

    function accumulativeLiquidationRevenueOf(address account) public view returns (uint256) {
        if (_isExcludedHolder(account)) {
            return 0;
        }

        uint256 balance = TOKEN.balanceOf(account);
        if (balance == 0) {
            return 0;
        }

        int256 corrected = _magnifiedLiquidationForBalance(balance).toInt256() + magnifiedLiquidationCorrections[account];
        if (corrected <= 0) {
            return 0;
        }

        return (corrected / MAGNITUDE_INT).toUint256();
    }

    function withdrawableLiquidationRevenueOf(address account) public view returns (uint256) {
        uint256 accumulative = accumulativeLiquidationRevenueOf(account);
        uint256 alreadyWithdrawn = withdrawnLiquidationRevenue[account];

        if (accumulative <= alreadyWithdrawn) {
            return 0;
        }

        return accumulative - alreadyWithdrawn;
    }

    function unclaimedLiquidationBalance() public view returns (uint256) {
        return totalLiquidationDeposited - totalLiquidationClaimed;
    }

    function periodObligationCount() external view returns (uint256) {
        return _periodObligationKeys.length;
    }

    function reportingDefaultCount() public view returns (uint256 defaults) {
        for (uint256 i = 0; i < _periodObligationKeys.length; ++i) {
            if (_periodInDefault(_periodObligationKeys[i])) {
                defaults += 1;
            }
        }
    }

    function periodObligationState(string calldata periodLabel)
        external
        view
        returns (PeriodObligation memory obligation, bool inDefault)
    {
        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        obligation = _periodObligations[periodKey];
        inDefault = obligation.dueAt != 0 && _periodInDefault(periodKey);
    }

    function settlementTokenBalance() public view returns (uint256) {
        return SETTLEMENT_TOKEN.balanceOf(address(this));
    }

    function payoutTokenAvailableForClaims() public view returns (uint256) {
        return settlementTokenBalance();
    }

    function depositRevenue(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwnerOrRevenueOperator whenNotPaused nonReentrant {
        require(!liquidationActive, "liquidation active");
        require(!protocolClosed, "protocol closed");
        require(!depositsFrozenForMigration, "deposits frozen");
        _depositRevenue(
            amount, periodLabel, distributionMemo, reportUri_, reportHash, _defaultReportHashAlgorithm(reportHash)
        );
    }

    function depositRevenueWithHashAlgorithm(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) public onlyOwnerOrRevenueOperator whenNotPaused nonReentrant {
        require(!liquidationActive, "liquidation active");
        require(!protocolClosed, "protocol closed");
        require(!depositsFrozenForMigration, "deposits frozen");
        _depositRevenue(amount, periodLabel, distributionMemo, reportUri_, reportHash, reportHashAlgorithm);
    }

    function _depositRevenue(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) internal {
        _requireActiveBinding();
        _lockTokenBindingIfNeeded();
        require(amount > 0, "amount=0");
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);
        _enforcePeriodObligationReport(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        uint256 eligibleSupply = claimableSupply();
        require(eligibleSupply > 0, "eligible supply=0");

        _registerDistributionPeriod(periodLabel);
        uint256 balanceBefore = settlementTokenBalance();
        SETTLEMENT_TOKEN.safeTransferFrom(msg.sender, address(this), amount);
        uint256 balanceAfter = settlementTokenBalance();
        require(balanceAfter - balanceBefore == amount, "unsupported settlement token");

        totalGrossRevenueReported += amount;
        _allocateHolderRevenue(amount, eligibleSupply);
        _recordObligationDeposit(periodLabel, amount);
        _recordDistribution(
            amount, amount, 0, eligibleSupply, periodLabel, distributionMemo, reportUri_, reportHash, reportHashAlgorithm
        );
        _recordDistributionSnapshot(_distributionHistory.length - 1, eligibleSupply, periodLabel);

        emit RevenueDeposited(
            _distributionHistory.length - 1,
            amount,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            reportHashAlgorithm
        );
    }

    function depositGrossRevenue(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwnerOrRevenueOperator whenNotPaused nonReentrant returns (uint256 holderAmount, uint256 residualAmount) {
        require(!liquidationActive, "liquidation active");
        require(!protocolClosed, "protocol closed");
        require(!depositsFrozenForMigration, "deposits frozen");
        return _depositGrossRevenue(
            grossAmount,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            _defaultReportHashAlgorithm(reportHash)
        );
    }

    function depositGrossRevenueWithHashAlgorithm(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    )
        public
        onlyOwnerOrRevenueOperator
        whenNotPaused
        nonReentrant
        returns (uint256 holderAmount, uint256 residualAmount)
    {
        require(!liquidationActive, "liquidation active");
        require(!protocolClosed, "protocol closed");
        require(!depositsFrozenForMigration, "deposits frozen");
        return _depositGrossRevenue(
            grossAmount,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            reportHashAlgorithm
        );
    }

    function _depositGrossRevenue(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) internal returns (uint256 holderAmount, uint256 residualAmount) {
        GrossRevenueContext memory context;

        _requireActiveBinding();
        _lockTokenBindingIfNeeded();
        require(grossAmount > 0, "amount=0");
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);
        _enforcePeriodObligationReport(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        context.eligibleSupply = claimableSupply();
        require(context.eligibleSupply > 0, "eligible supply=0");

        _registerDistributionPeriod(periodLabel);

        context.holderAmount = (grossAmount * holderRevenueShareBps) / BPS_SCALE;
        require(context.holderAmount > 0, "holder share=0");
        context.residualAmount = grossAmount - context.holderAmount;

        context.balanceBefore = settlementTokenBalance();
        SETTLEMENT_TOKEN.safeTransferFrom(msg.sender, address(this), grossAmount);
        context.balanceAfter = settlementTokenBalance();
        require(context.balanceAfter - context.balanceBefore == grossAmount, "unsupported settlement token");

        if (context.residualAmount > 0) {
            SETTLEMENT_TOKEN.safeTransfer(residualRevenueRecipient, context.residualAmount);
        }

        totalGrossRevenueReported += grossAmount;
        totalResidualRevenueAllocated += context.residualAmount;
        _allocateHolderRevenue(context.holderAmount, context.eligibleSupply);
        _recordObligationDeposit(periodLabel, grossAmount);
        _finalizeGrossDistribution(
            grossAmount,
            context.holderAmount,
            context.residualAmount,
            context.eligibleSupply,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            reportHashAlgorithm
        );

        holderAmount = context.holderAmount;
        residualAmount = context.residualAmount;
    }

    function claimRevenue() external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        require(!protocolClosed, "protocol closed");
        require(!claimsFrozenForMigration, "claims frozen");
        claimedAmount = _claimRevenueFor(msg.sender, msg.sender);
    }

    function claimRevenueFor(address account) external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        require(!protocolClosed, "protocol closed");
        require(!claimsFrozenForMigration, "claims frozen");
        require(account != address(0), "account=0");
        claimedAmount = _claimRevenueFor(msg.sender, account);
    }

    function activateLiquidation() external {
        require(msg.sender == owner || msg.sender == lifecycleController, "owner/controller only");
        require(!protocolClosed, "protocol closed");
        require(!liquidationActive, "liquidation active");
        liquidationActive = true;
        liquidationActivatedAt = block.timestamp;
        emit LiquidationActivated(msg.sender, block.timestamp);
    }

    function depositLiquidationProceeds(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwnerOrRevenueOperator whenNotPaused nonReentrant returns (uint256 holderAmount, uint256 residualAmount) {
        require(liquidationActive, "liquidation inactive");
        require(!protocolClosed, "protocol closed");
        distributionMemo;
        ReportHashAlgorithm reportHashAlgorithm = _defaultReportHashAlgorithm(reportHash);
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);
        _enforcePeriodObligationReport(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        uint256 eligibleSupply = claimableSupply();
        require(eligibleSupply > 0, "eligible supply=0");
        require(grossAmount > 0, "amount=0");

        _registerDistributionPeriod(periodLabel);
        {
            uint256 balanceBefore = settlementTokenBalance();
            SETTLEMENT_TOKEN.safeTransferFrom(msg.sender, address(this), grossAmount);
            uint256 balanceAfter = settlementTokenBalance();
            require(balanceAfter - balanceBefore == grossAmount, "unsupported settlement token");
        }

        holderAmount = (grossAmount * holderRevenueShareBps) / BPS_SCALE;
        require(holderAmount > 0, "holder share=0");
        residualAmount = grossAmount - holderAmount;
        {
            uint256 requestedHolderAmount = holderAmount;
            uint256 roundingDust;
            (holderAmount, roundingDust) = _allocateLiquidationRevenue(requestedHolderAmount, eligibleSupply);
            require(holderAmount > 0, "holder share too small");
            residualAmount += roundingDust;
        }

        {
            uint256 residualAmount_ = residualAmount;
            if (residualAmount_ > 0) {
                SETTLEMENT_TOKEN.safeTransfer(residualRevenueRecipient, residualAmount_);
                totalLiquidationResidualAllocated += residualAmount_;
            }
        }

        totalLiquidationGrossReported += grossAmount;
        _recordObligationDeposit(periodLabel, grossAmount);

        emit LiquidationProceedsDeposited(
            grossAmount,
            holderAmount,
            residualAmount,
            periodLabel,
            reportUri_,
            reportHash,
            reportHashAlgorithm
        );
    }

    function claimLiquidationRevenue() external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        require(liquidationActive, "liquidation inactive");
        require(!protocolClosed, "protocol closed");
        claimedAmount = _claimLiquidationRevenueFor(msg.sender, msg.sender);
    }

    function claimLiquidationRevenueFor(address account) external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        require(liquidationActive, "liquidation inactive");
        require(!protocolClosed, "protocol closed");
        require(account != address(0), "account=0");
        claimedAmount = _claimLiquidationRevenueFor(msg.sender, account);
    }

    function closeProtocol() external {
        require(msg.sender == owner || msg.sender == lifecycleController, "owner/controller only");
        require(liquidationActive, "liquidation inactive");
        require(!protocolClosed, "protocol closed");
        require(unclaimedRevenueBalance() == 0, "revenue outstanding");
        require(unclaimedLiquidationBalance() == 0, "liquidation outstanding");
        protocolClosed = true;
        protocolClosedAt = block.timestamp;
        emit ProtocolClosed(msg.sender, block.timestamp);
    }

    function distributionCount() external view returns (uint256) {
        return _distributionHistory.length;
    }

    function snapshotCount() external view returns (uint256) {
        return _distributionSnapshots.length;
    }

    function isDistributionPeriodProcessed(string calldata periodLabel) external view returns (bool) {
        return _processedDistributionPeriods[_distributionPeriodKey(periodLabel)];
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
            uint256 eligibleSupplyAtDeposit,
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
            record.eligibleSupplyAtDeposit,
            record.timestamp,
            record.periodLabel,
            record.distributionMemo,
            record.reportURI,
            record.reportHash
        );
    }

    function distributionHashAlgorithmAt(uint256 index) external view returns (ReportHashAlgorithm reportHashAlgorithm) {
        return _distributionHistory[index].reportHashAlgorithm;
    }

    function snapshotAt(uint256 index)
        external
        view
        returns (
            uint256 distributionIndex,
            uint256 totalSupplyAtSnapshot,
            uint256 treasuryInventoryAtSnapshot,
            uint256 salePoolInventoryAtSnapshot,
            uint256 eligibleSupplyAtSnapshot,
            uint256 holderRevenueShareBpsAtSnapshot,
            uint256 timestamp,
            string memory periodLabel
        )
    {
        DistributionSnapshot storage snapshot = _distributionSnapshots[index];
        return (
            snapshot.distributionIndex,
            snapshot.totalSupplyAtSnapshot,
            snapshot.treasuryInventoryAtSnapshot,
            snapshot.salePoolInventoryAtSnapshot,
            snapshot.eligibleSupplyAtSnapshot,
            snapshot.holderRevenueShareBpsAtSnapshot,
            snapshot.timestamp,
            snapshot.periodLabel
        );
    }

    function setRecoveryDelay(uint256 newDelay) external onlyOwner {
        _setRecoveryDelay(newDelay);
    }

    function queueUnsupportedTokenRecovery(address tokenAddress, address recipient, uint256 amount) external onlyOwner {
        require(tokenAddress != address(SETTLEMENT_TOKEN), "protected token");
        _queueRecovery(tokenAddress, recipient, amount);
    }

    function cancelUnsupportedTokenRecovery() external onlyOwner {
        _cancelRecovery();
    }

    function executeUnsupportedTokenRecovery() external onlyOwner {
        (address tokenAddress, address recipient, uint256 amount) = _consumeRecovery();
        IERC20(tokenAddress).safeTransfer(recipient, amount);
    }

    function handleTokenTransfer(address from, address to, uint256 amount) external override {
        require(msg.sender == address(TOKEN), "token only");

        if (amount == 0) {
            return;
        }

        _updateExcludedVenueInventory(from, to, amount);

        int256 correction = (magnifiedRevenuePerShare * amount).toInt256();
        int256 liquidationCorrection = (magnifiedLiquidationPerShare * amount).toInt256();

        if (from == address(0)) {
            if (!_isExcludedHolder(to)) {
                magnifiedRevenueCorrections[to] -= correction;
                magnifiedLiquidationCorrections[to] -= liquidationCorrection;
            }
            return;
        }

        if (to == address(0)) {
            if (!_isExcludedHolder(from)) {
                magnifiedRevenueCorrections[from] += correction;
                magnifiedLiquidationCorrections[from] += liquidationCorrection;
            }
            return;
        }

        if (!_isExcludedHolder(from)) {
            magnifiedRevenueCorrections[from] += correction;
            magnifiedLiquidationCorrections[from] += liquidationCorrection;
        }

        if (!_isExcludedHolder(to)) {
            magnifiedRevenueCorrections[to] -= correction;
            magnifiedLiquidationCorrections[to] -= liquidationCorrection;
        }
    }

    function _claimRevenueFor(address caller, address account) internal returns (uint256 claimedAmount) {
        claimedAmount = withdrawableRevenueOf(account);
        require(claimedAmount > 0, "nothing claimable");
        require(settlementTokenBalance() >= claimedAmount, "claims liquidity");

        withdrawnRevenue[account] += claimedAmount;
        totalRevenueClaimed += claimedAmount;
        SETTLEMENT_TOKEN.safeTransfer(account, claimedAmount);

        emit RevenueClaimed(caller, account, claimedAmount);
    }

    function _claimLiquidationRevenueFor(address caller, address account) internal returns (uint256 claimedAmount) {
        claimedAmount = withdrawableLiquidationRevenueOf(account);
        require(claimedAmount > 0, "nothing claimable");
        require(settlementTokenBalance() >= claimedAmount, "claims liquidity");

        withdrawnLiquidationRevenue[account] += claimedAmount;
        totalLiquidationClaimed += claimedAmount;
        SETTLEMENT_TOKEN.safeTransfer(account, claimedAmount);

        emit LiquidationClaimed(caller, account, claimedAmount);
    }

    function _allocateHolderRevenue(uint256 amount, uint256 eligibleSupply) internal {
        require(amount <= type(uint256).max / MAGNITUDE, "amount too large");
        uint256 increment = (amount * MAGNITUDE) / eligibleSupply;
        uint256 updatedMagnifiedRevenuePerShare = magnifiedRevenuePerShare + increment;
        require(updatedMagnifiedRevenuePerShare <= _maxSafeMagnifiedRevenuePerShare(), "magnified overflow");
        magnifiedRevenuePerShare = updatedMagnifiedRevenuePerShare;
        totalRevenueDeposited += amount;
    }

    function _allocateLiquidationRevenue(uint256 amount, uint256 eligibleSupply)
        internal
        returns (uint256 allocatedAmount, uint256 roundingDust)
    {
        require(amount <= type(uint256).max / MAGNITUDE, "amount too large");
        uint256 increment = (amount * MAGNITUDE) / eligibleSupply;
        uint256 updatedMagnifiedRevenuePerShare = magnifiedLiquidationPerShare + increment;
        require(updatedMagnifiedRevenuePerShare <= _maxSafeMagnifiedRevenuePerShare(), "magnified overflow");
        magnifiedLiquidationPerShare = updatedMagnifiedRevenuePerShare;
        allocatedAmount = (increment * eligibleSupply) / MAGNITUDE;
        roundingDust = amount - allocatedAmount;
        totalLiquidationDeposited += allocatedAmount;
    }

    function _recordDistribution(
        uint256 grossAmount,
        uint256 holderAmount,
        uint256 residualAmount,
        uint256 eligibleSupply,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) internal {
        _distributionHistory.push(
            DistributionRecord({
                grossAmount: grossAmount,
                holderAmount: holderAmount,
                residualAmount: residualAmount,
                eligibleSupplyAtDeposit: eligibleSupply,
                timestamp: block.timestamp,
                periodLabel: periodLabel,
                distributionMemo: distributionMemo,
                reportURI: reportUri_,
                reportHash: reportHash,
                reportHashAlgorithm: reportHashAlgorithm
            })
        );
    }

    function _recordDistributionSnapshot(uint256 distributionIndex, uint256 eligibleSupply, string calldata periodLabel)
        internal
    {
        uint256 totalSupplyAtSnapshot = TOKEN.totalSupply();
        uint256 treasuryInventoryAtSnapshot = TOKEN.balanceOf(TOKEN.treasury());
        uint256 salePoolInventoryAtSnapshot = TOKEN.balanceOf(address(PRIMARY_SALE_POOL));

        _distributionSnapshots.push(
            DistributionSnapshot({
                distributionIndex: distributionIndex,
                totalSupplyAtSnapshot: totalSupplyAtSnapshot,
                treasuryInventoryAtSnapshot: treasuryInventoryAtSnapshot,
                salePoolInventoryAtSnapshot: salePoolInventoryAtSnapshot,
                eligibleSupplyAtSnapshot: eligibleSupply,
                holderRevenueShareBpsAtSnapshot: holderRevenueShareBps,
                timestamp: block.timestamp,
                periodLabel: periodLabel
            })
        );

        emit DistributionSnapshotRecorded(
            _distributionSnapshots.length - 1,
            distributionIndex,
            periodLabel,
            totalSupplyAtSnapshot,
            treasuryInventoryAtSnapshot,
            salePoolInventoryAtSnapshot,
            eligibleSupply,
            holderRevenueShareBps
        );
    }

    function _finalizeGrossDistribution(
        uint256 grossAmount,
        uint256 holderAmount,
        uint256 residualAmount,
        uint256 eligibleSupply,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) internal {
        _recordDistribution(
            grossAmount,
            holderAmount,
            residualAmount,
            eligibleSupply,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            reportHashAlgorithm
        );
        _recordDistributionSnapshot(_distributionHistory.length - 1, eligibleSupply, periodLabel);

        emit GrossRevenueProcessed(
            _distributionHistory.length - 1,
            grossAmount,
            holderAmount,
            residualAmount,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            reportHashAlgorithm
        );
        emit RevenueDeposited(
            _distributionHistory.length - 1,
            holderAmount,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            reportHashAlgorithm
        );
    }

    function _recordObligationDeposit(string calldata periodLabel, uint256 depositedAmount) internal {
        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        PeriodObligation storage obligation = _periodObligations[periodKey];
        if (obligation.dueAt == 0) {
            return;
        }

        obligation.depositedAmount += depositedAmount;
        obligation.depositSatisfied = obligation.depositedAmount >= obligation.minimumDepositAmount;

        emit PeriodDepositProgress(
            periodKey,
            periodLabel,
            obligation.depositedAmount,
            obligation.minimumDepositAmount,
            obligation.depositSatisfied
        );
    }

    function _enforcePeriodObligationReport(
        string calldata periodLabel,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) internal view {
        PeriodObligation storage obligation = _periodObligations[_distributionPeriodKey(periodLabel)];
        if (obligation.dueAt == 0) {
            return;
        }

        require(obligation.reportFiled, "report not filed");
        require(keccak256(bytes(obligation.reportURI)) == keccak256(bytes(reportUri_)), "report uri mismatch");
        require(obligation.reportHash == reportHash, "report hash mismatch");
        require(obligation.reportHashAlgorithm == reportHashAlgorithm, "hash algo mismatch");
    }

    function _registerDistributionPeriod(string calldata periodLabel) internal {
        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        require(!_processedDistributionPeriods[periodKey], "period already processed");
        _processedDistributionPeriods[periodKey] = true;
        emit DistributionPeriodRegistered(periodLabel, periodKey);
    }

    function _requireDistributionMetadata(
        string calldata periodLabel,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) internal pure {
        _requireCanonicalPeriodLabel(periodLabel);
        require(bytes(reportUri_).length > 0 || reportHash != bytes32(0), "report missing");
        if (reportHash == bytes32(0)) {
            require(reportHashAlgorithm == ReportHashAlgorithm.NONE, "hash algo mismatch");
        } else {
            require(reportHashAlgorithm != ReportHashAlgorithm.NONE, "hash algo missing");
        }
    }

    function _distributionPeriodKey(string calldata periodLabel) internal pure returns (bytes32 periodKey) {
        periodKey = keccak256(bytes(periodLabel));
    }

    function _requireCanonicalPeriodLabel(string calldata periodLabel) internal pure {
        bytes calldata label = bytes(periodLabel);
        require(label.length > 0, "period empty");
        require(!_isWhitespace(label[0]) && !_isWhitespace(label[label.length - 1]), "period padded");

        for (uint256 i = 0; i < label.length; ++i) {
            bytes1 character = label[i];
            require(uint8(character) >= 0x21 && uint8(character) <= 0x7E, "period char");
        }
    }

    function _periodInDefault(bytes32 periodKey) internal view returns (bool) {
        PeriodObligation storage obligation = _periodObligations[periodKey];
        return obligation.dueAt != 0 && block.timestamp > obligation.dueAt
            && (!obligation.reportFiled || !obligation.depositSatisfied);
    }

    function _onlyOwnerOrRevenueOperator() internal view {
        require(
            msg.sender == owner || msg.sender == revenueOperator || _hasRole(SystemRoles.REVENUE_OPERATOR_ROLE, msg.sender),
            "owner/operator only"
        );
    }

    function _onlyDistributionAuthority() internal view {
        require(
            msg.sender == owner || msg.sender == distributionAdmin
                || _hasRole(SystemRoles.DISTRIBUTION_ADMIN_ROLE, msg.sender),
            "owner/distribution admin only"
        );
    }

    function _whenNotPaused() internal view {
        require(!paused, "distributor paused");
    }

    function _defaultReportHashAlgorithm(bytes32 reportHash) internal pure returns (ReportHashAlgorithm) {
        return reportHash == bytes32(0) ? ReportHashAlgorithm.NONE : ReportHashAlgorithm.KECCAK256;
    }

    function _isWhitespace(bytes1 character) internal pure returns (bool) {
        return character == 0x20 || character == 0x09 || character == 0x0A || character == 0x0D;
    }

    function _magnifiedRevenueForBalance(uint256 balance) internal view returns (uint256) {
        return magnifiedRevenuePerShare * balance;
    }

    function _magnifiedLiquidationForBalance(uint256 balance) internal view returns (uint256) {
        return magnifiedLiquidationPerShare * balance;
    }

    function _maxSafeMagnifiedRevenuePerShare() internal view returns (uint256) {
        uint256 totalSupply_ = TOKEN.totalSupply();
        if (totalSupply_ == 0) {
            return MAX_SIGNED_MAGNITUDE;
        }

        return MAX_SIGNED_MAGNITUDE / totalSupply_;
    }

    function _requireActiveBinding() internal view {
        require(TOKEN.revenueDistributor() == address(this), "token not bound");
    }

    function _lockTokenBindingIfNeeded() internal {
        if (!TOKEN.revenueDistributorLocked()) {
            TOKEN.notifyRevenueDistributorActivated();
        }
    }

    function _isExcludedHolder(address account) internal view returns (bool) {
        return account == address(0) || account == address(this) || account == TOKEN.treasury()
            || account == address(PRIMARY_SALE_POOL) || secondaryMarketVenueExcluded[account];
    }

    function _updateExcludedVenueInventory(address from, address to, uint256 amount) internal {
        bool fromExcludedVenue = secondaryMarketVenueExcluded[from];
        bool toExcludedVenue = secondaryMarketVenueExcluded[to];

        if (fromExcludedVenue && !toExcludedVenue) {
            require(excludedVenueInventory >= amount, "excluded inventory");
            excludedVenueInventory -= amount;
        }

        if (toExcludedVenue && !fromExcludedVenue) {
            excludedVenueInventory += amount;
        }
    }

    function _hasRole(bytes32 role, address account) internal view returns (bool) {
        return roleManager != address(0) && IRoleManager(roleManager).hasRole(role, account);
    }
}
