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

/// @title Revenue Distributor
/// @notice Revenue, reporting, claim, and liquidation accounting module for the SVT product lifecycle.
/// @dev Treasury inventory, sale-pool inventory, and optionally excluded venue inventory do not
/// participate in holder claims.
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
    }

    error ZeroAddress();
    error NotContract();
    error PoolTokenMismatch();
    error Unauthorized();
    error AlreadyPaused();
    error NotPaused();
    error NotPendingBinding();
    error InvalidDueAt();
    error ObligationExists();
    error ProtocolClosedState();
    error ObligationMissing();
    error ReportAlreadyFiled();
    error ComplianceMissing();
    error InvalidVenue();
    error VenueExclusionUnchanged();
    error ExcludedInventoryUnderflow();
    error ShareOutOfRange();
    error LiquidationActive();
    error LiquidationInactive();
    error DepositsFrozen();
    error ClaimsFrozen();
    error AmountZero();
    error EligibleSupplyZero();
    error UnsupportedSettlementToken();
    error AccountZero();
    error RevenueOutstanding();
    error LiquidationOutstanding();
    error ProtectedToken();
    error TokenOnly();
    error NothingClaimable();
    error ClaimsLiquidityInsufficient();
    error AmountTooLarge();
    error MagnifiedOverflow();
    error ReportNotFiled();
    error ReportUriMismatch();
    error ReportHashMismatch();
    error HashAlgorithmMismatch();
    error PeriodAlreadyProcessed();
    error ReportMissing();
    error HashAlgorithmMissing();
    error PeriodEmpty();
    error PeriodPadded();
    error PeriodCharInvalid();
    error DistributorPaused();
    error TokenNotBound();
    error HolderShareZero();
    error HolderShareTooSmall();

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

    /// @notice Deploys the revenue distribution layer for an existing SVT product stack.
    /// @param initialOwner Owner with authority over distributor policy and delayed admin actions.
    /// @param tokenAddress SVT token contract whose balances define holder participation.
    /// @param primarySalePoolAddress Sale pool whose unsold inventory is excluded from claims.
    /// @param settlementTokenAddress Settlement token used for deposits and payouts.
    /// @param initialRevenueOperator Operator allowed to file reports and make deposits.
    /// @param initialResidualRevenueRecipient Recipient of the non-holder portion of gross revenue.
    constructor(
        address initialOwner,
        address tokenAddress,
        address primarySalePoolAddress,
        address settlementTokenAddress,
        address initialRevenueOperator,
        address initialResidualRevenueRecipient
    ) Owned(initialOwner) {
        if (tokenAddress == address(0)) revert ZeroAddress();
        if (primarySalePoolAddress == address(0)) revert ZeroAddress();
        if (settlementTokenAddress == address(0)) revert ZeroAddress();
        if (initialResidualRevenueRecipient == address(0)) revert ZeroAddress();

        TOKEN = SteamRevenueToken(tokenAddress);
        PRIMARY_SALE_POOL = PrimaryIssuancePool(primarySalePoolAddress);
        SETTLEMENT_TOKEN = IERC20(settlementTokenAddress);

        if (address(PRIMARY_SALE_POOL.saleToken()) != tokenAddress) revert PoolTokenMismatch();

        revenueOperator = initialRevenueOperator;
        holderRevenueShareBps = BPS_SCALE;
        residualRevenueRecipient = initialResidualRevenueRecipient;
        _initializeGovernanceDelay(DEFAULT_GOVERNANCE_DELAY);
    }

    /// @notice Returns the bound SVT token contract.
    /// @return The live product token instance.
    function productToken() external view returns (SteamRevenueToken) {
        return TOKEN;
    }

    /// @notice Returns the primary-sale pool whose inventory is excluded from claims.
    /// @return The primary issuance pool instance.
    function primarySalePool() external view returns (PrimaryIssuancePool) {
        return PRIMARY_SALE_POOL;
    }

    /// @notice Returns the settlement token used for revenue deposits and holder payouts.
    /// @return The live settlement token instance.
    function settlementToken() external view returns (IERC20) {
        return SETTLEMENT_TOKEN;
    }

    /// @notice Pauses claim-facing distributor actions during an incident.
    function pause() external {
        _onlyPauseAuthority();
        if (paused) revert DistributorPaused();
        paused = true;
        emit Paused(msg.sender);
    }

    /// @notice Restores distributor operations after a pause.
    function unpause() external onlyOwner {
        if (!paused) revert NotPaused();
        paused = false;
        emit Unpaused(msg.sender);
    }

    /// @notice Accepts token binding after the token contract has proposed this distributor.
    function acceptTokenBinding() external onlyOwner {
        if (TOKEN.pendingRevenueDistributor() != address(this)) revert NotPendingBinding();
        TOKEN.acceptRevenueDistributor();
    }

    /// @notice Reports whether ordinary live distribution activity has already started.
    /// @return True when deposits or claims have already occurred.
    function isLiveOperationStarted() external view returns (bool) {
        return _distributionHistory.length > 0 || totalRevenueDeposited > 0 || totalRevenueClaimed > 0;
    }

    function setDistributionAdmin(address newAdmin) external onlyOwner {
        distributionAdmin = newAdmin;
    }

    function setRoleManager(address newRoleManager) external onlyOwner {
        if (newRoleManager != address(0) && newRoleManager.code.length == 0) revert NotContract();
        emit RoleManagerUpdated(roleManager, newRoleManager);
        roleManager = newRoleManager;
    }

    function setLifecycleController(address newController) external onlyOwner {
        if (newController != address(0) && newController.code.length == 0) revert NotContract();
        emit LifecycleControllerUpdated(lifecycleController, newController);
        lifecycleController = newController;
    }

    function setMigrationCoordinator(address newCoordinator) external onlyOwner {
        if (newCoordinator != address(0) && newCoordinator.code.length == 0) revert NotContract();
        emit MigrationCoordinatorUpdated(migrationCoordinator, newCoordinator);
        migrationCoordinator = newCoordinator;
    }

    function setGovernanceDelay(uint256 newDelay) external onlyOwner {
        _setGovernanceDelay(newDelay);
    }

    function setVenueRegistryAdmin(address newAdmin) external onlyOwner {
        venueRegistryAdmin = newAdmin;
    }

    function setEmergencyGuardian(address newGuardian) external onlyOwner {
        emit EmergencyGuardianUpdated(emergencyGuardian, newGuardian);
        emergencyGuardian = newGuardian;
    }

    /// @notice Schedules a formal reporting and deposit obligation for a revenue period.
    /// @param periodLabel Canonical label identifying the reporting period.
    /// @param dueAt Deadline timestamp for the obligation.
    /// @param minimumDepositAmount Minimum expected deposit for the period.
    /// @param transferComplianceRequired Whether transfer-compliance attestation is required.
    /// @param venueComplianceRequired Whether venue-compliance attestation is required.
    function schedulePeriodObligation(
        string calldata periodLabel,
        uint256 dueAt,
        uint256 minimumDepositAmount,
        bool transferComplianceRequired,
        bool venueComplianceRequired
    ) external {
        _onlyDistributionAuthority();
        _requireCanonicalPeriodLabel(periodLabel);
        if (dueAt == 0 || dueAt <= block.timestamp) revert InvalidDueAt();

        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        PeriodObligation storage obligation = _periodObligations[periodKey];
        if (obligation.dueAt != 0) revert ObligationExists();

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

    /// @notice Files the report metadata and compliance attestations for a scheduled period.
    /// @param periodLabel Canonical label of the period being reported.
    /// @param reportUri_ URI to the period report or disclosure artifact.
    /// @param reportHash Hash of the report artifact.
    /// @param reportHashAlgorithm Algorithm used to produce `reportHash`.
    /// @param transferComplianceAttested True when transfer-compliance obligations were satisfied.
    /// @param venueComplianceAttested True when venue-compliance obligations were satisfied.
    function filePeriodReport(
        string calldata periodLabel,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm,
        bool transferComplianceAttested,
        bool venueComplianceAttested
    ) external onlyOwnerOrRevenueOperator whenNotPaused {
        if (protocolClosed) revert ProtocolClosedState();
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        PeriodObligation storage obligation = _periodObligations[periodKey];
        if (obligation.dueAt == 0) revert ObligationMissing();
        if (obligation.reportFiled) revert ReportAlreadyFiled();
        if (obligation.transferComplianceRequired) {
            if (!transferComplianceAttested) revert ComplianceMissing();
        }
        if (obligation.venueComplianceRequired) {
            if (!venueComplianceAttested) revert ComplianceMissing();
        }

        obligation.reportFiled = true;
        obligation.transferComplianceAttested = transferComplianceAttested;
        obligation.venueComplianceAttested = venueComplianceAttested;
        obligation.reportedAt = block.timestamp;
        obligation.reportURI = reportUri_;
        obligation.reportHash = reportHash;
        obligation.reportHashAlgorithm = reportHashAlgorithm;
    }

    /// @notice Updates the operator authorised to make revenue deposits and file reports.
    /// @param newOperator Replacement revenue operator address.
    function setRevenueOperator(address newOperator) external {
        _onlyDistributionAuthority();
        emit RevenueOperatorUpdated(revenueOperator, newOperator);
        revenueOperator = newOperator;
    }

    /// @notice Marks or unmarks a venue address as excluded from claimable holder supply.
    /// @param venue Venue address to include or exclude from holder claims.
    /// @param excluded True to exclude the venue inventory from claimable supply.
    function setSecondaryMarketVenueExcluded(address venue, bool excluded) external {
        _onlyVenueRegistryAuthority();
        if (
            venue == address(0) || venue == address(this) || venue == address(PRIMARY_SALE_POOL)
                || venue == TOKEN.treasury()
        ) revert InvalidVenue();

        bool currentExcluded = secondaryMarketVenueExcluded[venue];
        if (currentExcluded == excluded) revert VenueExclusionUnchanged();

        uint256 venueBalance = TOKEN.balanceOf(venue);
        if (excluded) {
            excludedVenueInventory += venueBalance;
        } else {
            if (excludedVenueInventory < venueBalance) revert ExcludedInventoryUnderflow();
            excludedVenueInventory -= venueBalance;
        }

        secondaryMarketVenueExcluded[venue] = excluded;
        emit SecondaryMarketVenueExclusionUpdated(venue, excluded, venueBalance, excludedVenueInventory);
    }

    function setHolderRevenueShareBps(uint256 newShareBps) external {
        _onlyDistributionAuthority();
        if (newShareBps == 0 || newShareBps > BPS_SCALE) revert ShareOutOfRange();
        _queueUintUpdate(pendingHolderRevenueShareUpdate, HOLDER_REVENUE_SHARE_UPDATE, newShareBps);
    }

    function cancelHolderRevenueShareBpsUpdate() external {
        _onlyDistributionAuthority();
        _cancelUintUpdate(pendingHolderRevenueShareUpdate, HOLDER_REVENUE_SHARE_UPDATE);
    }

    function executeHolderRevenueShareBpsUpdate() external {
        uint256 previousShareBps = holderRevenueShareBps;
        uint256 newShareBps = _consumeUintUpdate(pendingHolderRevenueShareUpdate, HOLDER_REVENUE_SHARE_UPDATE);
        holderRevenueShareBps = newShareBps;
        emit HolderRevenueShareUpdated(previousShareBps, newShareBps);
    }

    function setResidualRevenueRecipient(address newRecipient) external {
        _onlyDistributionAuthority();
        if (newRecipient == address(0)) revert ZeroAddress();
        _queueAddressUpdate(pendingResidualRevenueRecipientUpdate, RESIDUAL_RECIPIENT_UPDATE, newRecipient);
    }

    function cancelResidualRevenueRecipientUpdate() external {
        _onlyDistributionAuthority();
        _cancelAddressUpdate(pendingResidualRevenueRecipientUpdate, RESIDUAL_RECIPIENT_UPDATE);
    }

    function executeResidualRevenueRecipientUpdate() external {
        address previousRecipient = residualRevenueRecipient;
        address newRecipient = _consumeAddressUpdate(pendingResidualRevenueRecipientUpdate, RESIDUAL_RECIPIENT_UPDATE);
        residualRevenueRecipient = newRecipient;
        emit ResidualRevenueRecipientUpdated(previousRecipient, newRecipient);
    }

    function setMigrationFreeze(bool freezeDeposits, bool freezeClaims) external override {
        _onlyOwnerOrMigrationCoordinator();
        depositsFrozenForMigration = freezeDeposits;
        claimsFrozenForMigration = freezeClaims;
        emit MigrationFreezeUpdated(freezeDeposits, freezeClaims);
    }

    /// @notice Computes the supply eligible to participate in holder claims.
    /// @return Eligible circulating supply after inventory exclusions.
    function claimableSupply() public view returns (uint256) {
        uint256 totalSupply_ = TOKEN.totalSupply();
        uint256 excludedInventory =
            TOKEN.balanceOf(TOKEN.treasury()) + TOKEN.balanceOf(address(PRIMARY_SALE_POOL)) + excludedVenueInventory;

        if (excludedInventory >= totalSupply_) {
            return 0;
        }

        return totalSupply_ - excludedInventory;
    }

    /// @notice Returns the ordinary revenue currently withdrawable by an account.
    /// @param account Account whose claimable revenue is being queried.
    /// @return Withdrawable ordinary revenue for `account`.
    function withdrawableRevenueOf(address account) public view returns (uint256) {
        return _withdrawableRevenueOf(accumulativeRevenueOf(account), withdrawnRevenue[account]);
    }

    /// @notice Returns the cumulative ordinary revenue allocated to an account.
    /// @param account Account whose lifetime revenue allocation is being queried.
    /// @return Total ordinary revenue attributed to `account`.
    function accumulativeRevenueOf(address account) public view returns (uint256) {
        return _accumulativeRevenueOf(account, magnifiedRevenuePerShare, magnifiedRevenueCorrections);
    }

    function unclaimedRevenueBalance() public view returns (uint256) {
        return totalRevenueDeposited - totalRevenueClaimed;
    }

    function accumulativeLiquidationRevenueOf(address account) public view returns (uint256) {
        return _accumulativeRevenueOf(account, magnifiedLiquidationPerShare, magnifiedLiquidationCorrections);
    }

    function withdrawableLiquidationRevenueOf(address account) public view returns (uint256) {
        return _withdrawableRevenueOf(
            accumulativeLiquidationRevenueOf(account), withdrawnLiquidationRevenue[account]
        );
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

    /// @notice Returns the stored obligation record and current default status for a period.
    /// @param periodLabel Canonical period label to inspect.
    /// @return obligation Stored obligation record for the period.
    /// @return inDefault True when the period is currently in default.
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

    /// @notice Deposits revenue directly to holders without a residual split.
    /// @param amount Settlement-token amount to distribute to holders.
    /// @param periodLabel Canonical period label for the deposit.
    /// @param distributionMemo Human-readable memo describing the distribution.
    /// @param reportUri_ URI to the associated report artifact.
    /// @param reportHash Hash of the associated report artifact.
    function depositRevenue(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwnerOrRevenueOperator whenNotPaused nonReentrant {
        _requireDepositsOpen();
        _depositRevenue(
            amount, periodLabel, distributionMemo, reportUri_, reportHash, _defaultReportHashAlgorithm(reportHash)
        );
    }

    /// @notice Deposits revenue directly to holders while explicitly declaring the hash algorithm.
    /// @param amount Settlement-token amount to distribute to holders.
    /// @param periodLabel Canonical period label for the deposit.
    /// @param distributionMemo Human-readable memo describing the distribution.
    /// @param reportUri_ URI to the associated report artifact.
    /// @param reportHash Hash of the associated report artifact.
    /// @param reportHashAlgorithm Algorithm used to produce `reportHash`.
    function depositRevenueWithHashAlgorithm(
        uint256 amount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) public onlyOwnerOrRevenueOperator whenNotPaused nonReentrant {
        _requireDepositsOpen();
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
        if (amount == 0) revert AmountZero();
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);
        _enforcePeriodObligationReport(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        uint256 eligibleSupply = _requireEligibleSupply();

        _registerDistributionPeriod(periodLabel);
        _collectSettlementToken(amount);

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

    /// @notice Deposits gross revenue and splits it between holders and the residual recipient.
    /// @param grossAmount Total settlement-token amount entering the distributor.
    /// @param periodLabel Canonical period label for the deposit.
    /// @param distributionMemo Human-readable memo describing the distribution.
    /// @param reportUri_ URI to the associated report artifact.
    /// @param reportHash Hash of the associated report artifact.
    /// @return holderAmount Amount allocated to claimable holders.
    /// @return residualAmount Amount routed to the residual recipient.
    function depositGrossRevenue(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwnerOrRevenueOperator whenNotPaused nonReentrant returns (uint256 holderAmount, uint256 residualAmount) {
        _requireDepositsOpen();
        return _depositGrossRevenue(
            grossAmount,
            periodLabel,
            distributionMemo,
            reportUri_,
            reportHash,
            _defaultReportHashAlgorithm(reportHash)
        );
    }

    /// @notice Deposits gross revenue while explicitly declaring the report-hash algorithm.
    /// @param grossAmount Total settlement-token amount entering the distributor.
    /// @param periodLabel Canonical period label for the deposit.
    /// @param distributionMemo Human-readable memo describing the distribution.
    /// @param reportUri_ URI to the associated report artifact.
    /// @param reportHash Hash of the associated report artifact.
    /// @param reportHashAlgorithm Algorithm used to produce `reportHash`.
    /// @return holderAmount Amount allocated to claimable holders.
    /// @return residualAmount Amount routed to the residual recipient.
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
        _requireDepositsOpen();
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
        if (grossAmount == 0) revert AmountZero();
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);
        _enforcePeriodObligationReport(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        context.eligibleSupply = _requireEligibleSupply();

        _registerDistributionPeriod(periodLabel);

        (context.holderAmount, context.residualAmount) = _splitHolderAndResidualAmounts(grossAmount);

        _collectSettlementToken(grossAmount);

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

    /// @notice Claims ordinary revenue for the caller.
    /// @return claimedAmount Settlement-token amount transferred to the caller.
    function claimRevenue() external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        _requireClaimsOpen();
        claimedAmount = _claimRevenueFor(msg.sender, msg.sender);
    }

    /// @notice Claims ordinary revenue for another account while paying that account directly.
    /// @param account Beneficiary account whose accrued revenue will be claimed.
    /// @return claimedAmount Settlement-token amount transferred to `account`.
    function claimRevenueFor(address account) external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        _requireClaimsOpen();
        if (account == address(0)) revert AccountZero();
        claimedAmount = _claimRevenueFor(msg.sender, account);
    }

    /// @notice Switches the distributor into liquidation accounting mode.
    function activateLiquidation() external {
        _onlyOwnerOrLifecycleController();
        if (protocolClosed) revert ProtocolClosedState();
        if (liquidationActive) revert LiquidationActive();
        liquidationActive = true;
        liquidationActivatedAt = block.timestamp;
        emit LiquidationActivated(msg.sender, block.timestamp);
    }

    /// @notice Deposits liquidation proceeds and allocates the holder share for liquidation claims.
    /// @param grossAmount Total settlement-token proceeds entering liquidation accounting.
    /// @param periodLabel Canonical period label for the liquidation deposit.
    /// @param distributionMemo Human-readable memo for the liquidation deposit.
    /// @param reportUri_ URI to the liquidation report or reconciliation artifact.
    /// @param reportHash Hash of the liquidation report or reconciliation artifact.
    /// @return holderAmount Amount allocated to liquidation claimants.
    /// @return residualAmount Amount routed to the residual recipient, including rounding dust.
    function depositLiquidationProceeds(
        uint256 grossAmount,
        string calldata periodLabel,
        string calldata distributionMemo,
        string calldata reportUri_,
        bytes32 reportHash
    ) external onlyOwnerOrRevenueOperator whenNotPaused nonReentrant returns (uint256 holderAmount, uint256 residualAmount) {
        _requireLiquidationOpen();
        distributionMemo;
        ReportHashAlgorithm reportHashAlgorithm = _defaultReportHashAlgorithm(reportHash);
        _requireDistributionMetadata(periodLabel, reportUri_, reportHash, reportHashAlgorithm);
        _enforcePeriodObligationReport(periodLabel, reportUri_, reportHash, reportHashAlgorithm);

        uint256 eligibleSupply = _requireEligibleSupply();
        if (grossAmount == 0) revert AmountZero();

        _registerDistributionPeriod(periodLabel);
        _collectSettlementToken(grossAmount);

        (holderAmount, residualAmount) = _splitHolderAndResidualAmounts(grossAmount);
        {
            uint256 requestedHolderAmount = holderAmount;
            uint256 roundingDust;
            (holderAmount, roundingDust) = _allocateLiquidationRevenue(requestedHolderAmount, eligibleSupply);
            if (holderAmount == 0) revert HolderShareTooSmall();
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
    }

    /// @notice Claims liquidation proceeds for the caller.
    /// @return claimedAmount Settlement-token amount transferred to the caller.
    function claimLiquidationRevenue() external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        _requireLiquidationOpen();
        claimedAmount = _claimLiquidationRevenueFor(msg.sender, msg.sender);
    }

    /// @notice Claims liquidation proceeds for another account while paying that account directly.
    /// @param account Beneficiary account whose liquidation claim will be withdrawn.
    /// @return claimedAmount Settlement-token amount transferred to `account`.
    function claimLiquidationRevenueFor(address account) external whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        _requireLiquidationOpen();
        if (account == address(0)) revert AccountZero();
        claimedAmount = _claimLiquidationRevenueFor(msg.sender, account);
    }

    /// @notice Closes the protocol after ordinary and liquidation claims are fully reconciled.
    function closeProtocol() external {
        _onlyOwnerOrLifecycleController();
        if (!liquidationActive) revert LiquidationInactive();
        if (protocolClosed) revert ProtocolClosedState();
        if (unclaimedRevenueBalance() != 0) revert RevenueOutstanding();
        if (unclaimedLiquidationBalance() != 0) revert LiquidationOutstanding();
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

    /// @notice Returns the holder-side record for a distribution index.
    /// @param index Distribution index to inspect.
    /// @return amount Holder amount allocated in the distribution.
    /// @return timestamp Timestamp when the distribution was recorded.
    /// @return periodLabel Canonical period label.
    /// @return distributionMemo Human-readable memo attached to the distribution.
    /// @return reportURI URI to the associated report artifact.
    /// @return reportHash Hash of the associated report artifact.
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

    /// @notice Returns the full gross-versus-holder breakdown for a distribution.
    /// @param index Distribution index to inspect.
    /// @return grossAmount Total amount reported for the distribution.
    /// @return holderAmount Portion allocated to claimable holders.
    /// @return residualAmount Portion allocated away from holders.
    /// @return eligibleSupplyAtDeposit Claimable supply used when the distribution was recorded.
    /// @return timestamp Timestamp when the distribution was recorded.
    /// @return periodLabel Canonical period label.
    /// @return distributionMemo Human-readable memo attached to the distribution.
    /// @return reportURI URI to the associated report artifact.
    /// @return reportHash Hash of the associated report artifact.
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

    /// @notice Returns the snapshot metadata captured for a recorded distribution.
    /// @param index Snapshot index to inspect.
    /// @return distributionIndex Distribution index tied to the snapshot.
    /// @return totalSupplyAtSnapshot Total token supply at snapshot time.
    /// @return treasuryInventoryAtSnapshot Treasury inventory excluded at snapshot time.
    /// @return salePoolInventoryAtSnapshot Sale-pool inventory excluded at snapshot time.
    /// @return eligibleSupplyAtSnapshot Claimable supply used for the snapshot.
    /// @return holderRevenueShareBpsAtSnapshot Holder share basis points active at snapshot time.
    /// @return timestamp Snapshot timestamp.
    /// @return periodLabel Canonical period label attached to the snapshot.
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
        if (tokenAddress == address(SETTLEMENT_TOKEN)) revert ProtectedToken();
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
        if (msg.sender != address(TOKEN)) revert TokenOnly();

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
        if (claimedAmount == 0) revert NothingClaimable();
        if (settlementTokenBalance() < claimedAmount) revert ClaimsLiquidityInsufficient();

        withdrawnRevenue[account] += claimedAmount;
        totalRevenueClaimed += claimedAmount;
        SETTLEMENT_TOKEN.safeTransfer(account, claimedAmount);

        emit RevenueClaimed(caller, account, claimedAmount);
    }

    function _claimLiquidationRevenueFor(address caller, address account) internal returns (uint256 claimedAmount) {
        claimedAmount = withdrawableLiquidationRevenueOf(account);
        if (claimedAmount == 0) revert NothingClaimable();
        if (settlementTokenBalance() < claimedAmount) revert ClaimsLiquidityInsufficient();

        withdrawnLiquidationRevenue[account] += claimedAmount;
        totalLiquidationClaimed += claimedAmount;
        SETTLEMENT_TOKEN.safeTransfer(account, claimedAmount);

        emit LiquidationClaimed(caller, account, claimedAmount);
    }

    function _allocateHolderRevenue(uint256 amount, uint256 eligibleSupply) internal {
        if (amount > type(uint256).max / MAGNITUDE) revert AmountTooLarge();
        uint256 increment = (amount * MAGNITUDE) / eligibleSupply;
        uint256 updatedMagnifiedRevenuePerShare = magnifiedRevenuePerShare + increment;
        if (updatedMagnifiedRevenuePerShare > _maxSafeMagnifiedRevenuePerShare()) revert MagnifiedOverflow();
        magnifiedRevenuePerShare = updatedMagnifiedRevenuePerShare;
        totalRevenueDeposited += amount;
    }

    function _allocateLiquidationRevenue(uint256 amount, uint256 eligibleSupply)
        internal
        returns (uint256 allocatedAmount, uint256 roundingDust)
    {
        if (amount > type(uint256).max / MAGNITUDE) revert AmountTooLarge();
        uint256 increment = (amount * MAGNITUDE) / eligibleSupply;
        uint256 updatedMagnifiedRevenuePerShare = magnifiedLiquidationPerShare + increment;
        if (updatedMagnifiedRevenuePerShare > _maxSafeMagnifiedRevenuePerShare()) revert MagnifiedOverflow();
        magnifiedLiquidationPerShare = updatedMagnifiedRevenuePerShare;
        allocatedAmount = (increment * eligibleSupply) / MAGNITUDE;
        roundingDust = amount - allocatedAmount;
        totalLiquidationDeposited += allocatedAmount;
    }

    function _accumulativeRevenueOf(
        address account,
        uint256 magnifiedPerShare,
        mapping(address => int256) storage corrections
    ) internal view returns (uint256) {
        if (_isExcludedHolder(account)) {
            return 0;
        }

        uint256 balance = TOKEN.balanceOf(account);
        if (balance == 0) {
            return 0;
        }

        int256 corrected = (magnifiedPerShare * balance).toInt256() + corrections[account];
        if (corrected <= 0) {
            return 0;
        }

        return (corrected / MAGNITUDE_INT).toUint256();
    }

    function _withdrawableRevenueOf(uint256 accumulative, uint256 alreadyWithdrawn) internal pure returns (uint256) {
        if (accumulative <= alreadyWithdrawn) {
            return 0;
        }

        return accumulative - alreadyWithdrawn;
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
    }

    function _recordObligationDeposit(string calldata periodLabel, uint256 depositedAmount) internal {
        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        PeriodObligation storage obligation = _periodObligations[periodKey];
        if (obligation.dueAt == 0) {
            return;
        }

        obligation.depositedAmount += depositedAmount;
        obligation.depositSatisfied = obligation.depositedAmount >= obligation.minimumDepositAmount;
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

        if (!obligation.reportFiled) revert ReportNotFiled();
        if (keccak256(bytes(obligation.reportURI)) != keccak256(bytes(reportUri_))) revert ReportUriMismatch();
        if (obligation.reportHash != reportHash) revert ReportHashMismatch();
        if (obligation.reportHashAlgorithm != reportHashAlgorithm) revert HashAlgorithmMismatch();
    }

    function _registerDistributionPeriod(string calldata periodLabel) internal {
        bytes32 periodKey = _distributionPeriodKey(periodLabel);
        if (_processedDistributionPeriods[periodKey]) revert PeriodAlreadyProcessed();
        _processedDistributionPeriods[periodKey] = true;
    }

    function _requireDistributionMetadata(
        string calldata periodLabel,
        string calldata reportUri_,
        bytes32 reportHash,
        ReportHashAlgorithm reportHashAlgorithm
    ) internal pure {
        _requireCanonicalPeriodLabel(periodLabel);
        if (bytes(reportUri_).length == 0 && reportHash == bytes32(0)) revert ReportMissing();
        if (reportHash == bytes32(0)) {
            if (reportHashAlgorithm != ReportHashAlgorithm.NONE) revert HashAlgorithmMismatch();
        } else {
            if (reportHashAlgorithm == ReportHashAlgorithm.NONE) revert HashAlgorithmMissing();
        }
    }

    function _distributionPeriodKey(string calldata periodLabel) internal pure returns (bytes32 periodKey) {
        periodKey = keccak256(bytes(periodLabel));
    }

    function _requireCanonicalPeriodLabel(string calldata periodLabel) internal pure {
        bytes calldata label = bytes(periodLabel);
        if (label.length == 0) revert PeriodEmpty();
        if (_isWhitespace(label[0]) || _isWhitespace(label[label.length - 1])) revert PeriodPadded();

        for (uint256 i = 0; i < label.length; ++i) {
            bytes1 character = label[i];
            if (uint8(character) < 0x21 || uint8(character) > 0x7E) revert PeriodCharInvalid();
        }
    }

    function _periodInDefault(bytes32 periodKey) internal view returns (bool) {
        PeriodObligation storage obligation = _periodObligations[periodKey];
        return obligation.dueAt != 0 && block.timestamp > obligation.dueAt
            && (!obligation.reportFiled || !obligation.depositSatisfied);
    }

    function _onlyPauseAuthority() internal view {
        if (
            msg.sender != owner && msg.sender != emergencyGuardian
                && !_hasRole(SystemRoles.DISTRIBUTOR_GUARDIAN_ROLE, msg.sender)
        ) revert Unauthorized();
    }

    function _onlyOwnerOrRevenueOperator() internal view {
        if (
            msg.sender != owner && msg.sender != revenueOperator
                && !_hasRole(SystemRoles.REVENUE_OPERATOR_ROLE, msg.sender)
        ) revert Unauthorized();
    }

    function _onlyDistributionAuthority() internal view {
        if (
            msg.sender != owner && msg.sender != distributionAdmin
                && !_hasRole(SystemRoles.DISTRIBUTION_ADMIN_ROLE, msg.sender)
        ) revert Unauthorized();
    }

    function _onlyVenueRegistryAuthority() internal view {
        if (
            msg.sender != owner && msg.sender != venueRegistryAdmin
                && !_hasRole(SystemRoles.VENUE_REGISTRY_ADMIN_ROLE, msg.sender)
        ) revert Unauthorized();
    }

    function _onlyOwnerOrMigrationCoordinator() internal view {
        if (msg.sender != owner && msg.sender != migrationCoordinator) revert Unauthorized();
    }

    function _onlyOwnerOrLifecycleController() internal view {
        if (msg.sender != owner && msg.sender != lifecycleController) revert Unauthorized();
    }

    function _requireDepositsOpen() internal view {
        if (liquidationActive) revert LiquidationActive();
        if (protocolClosed) revert ProtocolClosedState();
        if (depositsFrozenForMigration) revert DepositsFrozen();
    }

    function _requireClaimsOpen() internal view {
        if (protocolClosed) revert ProtocolClosedState();
        if (claimsFrozenForMigration) revert ClaimsFrozen();
    }

    function _requireLiquidationOpen() internal view {
        if (!liquidationActive) revert LiquidationInactive();
        if (protocolClosed) revert ProtocolClosedState();
    }

    function _whenNotPaused() internal view {
        if (paused) revert DistributorPaused();
    }

    function _defaultReportHashAlgorithm(bytes32 reportHash) internal pure returns (ReportHashAlgorithm) {
        return reportHash == bytes32(0) ? ReportHashAlgorithm.NONE : ReportHashAlgorithm.KECCAK256;
    }

    function _isWhitespace(bytes1 character) internal pure returns (bool) {
        return character == 0x20 || character == 0x09 || character == 0x0A || character == 0x0D;
    }

    function _requireEligibleSupply() internal view returns (uint256 eligibleSupply) {
        eligibleSupply = claimableSupply();
        if (eligibleSupply == 0) revert EligibleSupplyZero();
    }

    function _maxSafeMagnifiedRevenuePerShare() internal view returns (uint256) {
        uint256 totalSupply_ = TOKEN.totalSupply();
        if (totalSupply_ == 0) {
            return MAX_SIGNED_MAGNITUDE;
        }

        return MAX_SIGNED_MAGNITUDE / totalSupply_;
    }

    function _requireActiveBinding() internal view {
        if (TOKEN.revenueDistributor() != address(this)) revert TokenNotBound();
    }

    function _collectSettlementToken(uint256 amount) internal {
        uint256 balanceBefore = settlementTokenBalance();
        SETTLEMENT_TOKEN.safeTransferFrom(msg.sender, address(this), amount);
        uint256 balanceAfter = settlementTokenBalance();
        if (balanceAfter - balanceBefore != amount) revert UnsupportedSettlementToken();
    }

    function _lockTokenBindingIfNeeded() internal {
        if (!TOKEN.revenueDistributorLocked()) {
            TOKEN.notifyRevenueDistributorActivated();
        }
    }

    function _splitHolderAndResidualAmounts(uint256 grossAmount)
        internal
        view
        returns (uint256 holderAmount, uint256 residualAmount)
    {
        holderAmount = (grossAmount * holderRevenueShareBps) / BPS_SCALE;
        if (holderAmount == 0) revert HolderShareZero();
        residualAmount = grossAmount - holderAmount;
    }

    function _isExcludedHolder(address account) internal view returns (bool) {
        return account == address(0) || account == address(this) || account == TOKEN.treasury()
            || account == address(PRIMARY_SALE_POOL) || secondaryMarketVenueExcluded[account];
    }

    function _updateExcludedVenueInventory(address from, address to, uint256 amount) internal {
        bool fromExcludedVenue = secondaryMarketVenueExcluded[from];
        bool toExcludedVenue = secondaryMarketVenueExcluded[to];

        if (fromExcludedVenue && !toExcludedVenue) {
            if (excludedVenueInventory < amount) revert ExcludedInventoryUnderflow();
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
