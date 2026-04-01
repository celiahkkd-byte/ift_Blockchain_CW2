// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../contracts/BuybackVault.sol";
import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {MarketRiskControls} from "../contracts/MarketRiskControls.sol";
import {MatchingEngine} from "../contracts/MatchingEngine.sol";
import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {MockStablecoin} from "../contracts/mocks/MockStablecoin.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {SecondaryTradingVenue} from "../contracts/SecondaryTradingVenue.sol";
import {SettlementRouter} from "../contracts/SettlementRouter.sol";
import {SignedOrderBook} from "../contracts/SignedOrderBook.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";
import {SystemEmergencyController} from "../contracts/SystemEmergencyController.sol";
import {TransferVenueRegistry} from "../contracts/TransferVenueRegistry.sol";
import {MarketTypes} from "../contracts/utils/MarketTypes.sol";
import {SystemTestBase, TestBase} from "./utils/SystemTestBase.sol";

contract GovernanceActionTarget {
    uint256 public pingCount;

    function ping() external {
        pingCount += 1;
    }
}

contract LifecycleAbuseHandler is TestBase {
    bytes32 internal constant STANDARD_ORDER_CLASS = keccak256("STANDARD_ORDER");
    bytes32 internal constant INVALID_ORDER_CLASS = keccak256("INVALID_ORDER_CLASS");

    struct HandlerActors {
        address ownerAddress;
        address saleAdmin;
        address marketAdmin;
        address emergencyOperator;
        address investorOne;
        address investorTwo;
        address governanceProposer;
        address governanceExecutor;
        address governanceCanceller;
        uint256 orderSellerPk;
        address orderTaker;
    }

    struct HandlerContracts {
        address pool;
        address secondaryVenue;
        address matchingEngine;
        address riskControls;
        address emergencyController;
        address coordinator;
        address venueRegistry;
        address distributor;
        address vault;
        address orderBook;
        address settlementRouter;
        address token;
        address stable;
        address governanceTimelock;
        address governanceTarget;
    }

    PrimaryIssuancePool internal immutable POOL;
    SecondaryTradingVenue internal immutable SECONDARY_VENUE;
    MatchingEngine internal immutable MATCHING_ENGINE;
    MarketRiskControls internal immutable RISK_CONTROLS;
    SystemEmergencyController internal immutable EMERGENCY_CONTROLLER;
    MigrationCoordinator internal immutable COORDINATOR;
    TransferVenueRegistry internal immutable VENUE_REGISTRY;
    RevenueDistributor internal immutable DISTRIBUTOR;
    BuybackVault internal immutable VAULT;
    SignedOrderBook internal immutable ORDER_BOOK;
    SettlementRouter internal immutable SETTLEMENT_ROUTER;
    SteamRevenueToken internal immutable TOKEN;
    MockStablecoin internal immutable STABLE;
    CoreTimelock internal immutable GOVERNANCE_TIMELOCK;
    GovernanceActionTarget internal immutable GOVERNANCE_TARGET;

    address internal immutable OWNER_ADDRESS;
    address internal immutable SALE_ADMIN;
    address internal immutable MARKET_ADMIN;
    address internal immutable EMERGENCY_OPERATOR;
    address internal immutable INVESTOR_ONE;
    address internal immutable INVESTOR_TWO;
    address internal immutable GOVERNANCE_PROPOSER;
    address internal immutable GOVERNANCE_EXECUTOR;
    address internal immutable GOVERNANCE_CANCELLER;
    address internal immutable ORDER_SELLER;
    address internal immutable ORDER_TAKER;

    uint256 internal immutable ORDER_SELLER_PK;

    bool internal ownerScheduleSucceededAfterDisable;
    bool internal ownerExecuteSucceededAfterDisable;
    bool internal ownerCancelSucceededAfterDisable;
    bool internal haltedExecutionSucceeded;
    bool internal invalidClassExecutionSucceeded;
    bool internal pausedRedemptionSucceeded;
    bool internal deprecatedVenueReactivationSucceeded;

    MarketTypes.MakerOrder internal _persistentOrder;
    bytes32 internal _persistentOrderHash;
    bool internal _persistentOrderInitialized;
    uint256 internal _persistentOrderTrackedFills;
    bool internal _persistentOrderFillExceededTotal;

    bool internal cancelledOrderFillSucceeded;
    bool internal invalidatedNonceOrderFillSucceeded;
    bool internal expiredGovernanceOpExecutionSucceeded;
    bool internal executedGovernanceOpRescheduled;

    bool internal fullStopPurchaseSucceeded;
    bool internal fullStopDepositSucceeded;
    bool internal fullStopRedemptionSucceeded;
    bool internal fullStopTradeSucceeded;

    uint256 internal lastMagnifiedRevenuePerShare;
    bool internal magnifiedRevenuePerShareDecreased;

    uint256 internal cumulativeBuybackSettlementPaid;
    uint256 internal cumulativeBuybackReserveFunded;

    uint256 internal governanceOperationNonce;
    bytes32 internal governanceOperationSalt;
    bool internal governanceOperationPending;
    bool internal governanceOperationReady;

    uint256 internal nextRevenueSequence;
    uint256 internal trackedListingId;
    uint256 internal nextOrderNonce;

    constructor(HandlerActors memory actors, HandlerContracts memory contracts_) {
        OWNER_ADDRESS = actors.ownerAddress;
        SALE_ADMIN = actors.saleAdmin;
        MARKET_ADMIN = actors.marketAdmin;
        EMERGENCY_OPERATOR = actors.emergencyOperator;
        INVESTOR_ONE = actors.investorOne;
        INVESTOR_TWO = actors.investorTwo;
        GOVERNANCE_PROPOSER = actors.governanceProposer;
        GOVERNANCE_EXECUTOR = actors.governanceExecutor;
        GOVERNANCE_CANCELLER = actors.governanceCanceller;
        ORDER_SELLER_PK = actors.orderSellerPk;
        ORDER_SELLER = VM.addr(actors.orderSellerPk);
        ORDER_TAKER = actors.orderTaker;

        POOL = PrimaryIssuancePool(contracts_.pool);
        SECONDARY_VENUE = SecondaryTradingVenue(contracts_.secondaryVenue);
        MATCHING_ENGINE = MatchingEngine(contracts_.matchingEngine);
        RISK_CONTROLS = MarketRiskControls(contracts_.riskControls);
        EMERGENCY_CONTROLLER = SystemEmergencyController(contracts_.emergencyController);
        COORDINATOR = MigrationCoordinator(contracts_.coordinator);
        VENUE_REGISTRY = TransferVenueRegistry(contracts_.venueRegistry);
        DISTRIBUTOR = RevenueDistributor(contracts_.distributor);
        VAULT = BuybackVault(contracts_.vault);
        ORDER_BOOK = SignedOrderBook(contracts_.orderBook);
        SETTLEMENT_ROUTER = SettlementRouter(contracts_.settlementRouter);
        TOKEN = SteamRevenueToken(contracts_.token);
        STABLE = MockStablecoin(contracts_.stable);
        GOVERNANCE_TIMELOCK = CoreTimelock(payable(contracts_.governanceTimelock));
        GOVERNANCE_TARGET = GovernanceActionTarget(contracts_.governanceTarget);
        nextOrderNonce = 1;
    }

    function adminCloseSale() external {
        VM.prank(SALE_ADMIN);
        _call(address(POOL), abi.encodeWithSelector(POOL.setSaleClosed.selector, true));
    }

    function adminOpenSale() external {
        VM.prank(SALE_ADMIN);
        _call(address(POOL), abi.encodeWithSelector(POOL.setSaleClosed.selector, false));
    }

    function coordinatorCloseSale() external {
        VM.prank(OWNER_ADDRESS);
        COORDINATOR.setPrimaryIssuanceMigrationStatus(address(POOL), true);
    }

    function ownerClearSaleMigrationLock() external {
        VM.prank(OWNER_ADDRESS);
        POOL.setMigrationSaleClosed(false);
    }

    function adminCloseSecondaryVenue() external {
        VM.prank(MARKET_ADMIN);
        _call(address(SECONDARY_VENUE), abi.encodeWithSelector(SECONDARY_VENUE.setMarketClosed.selector, true));
    }

    function adminOpenSecondaryVenue() external {
        VM.prank(MARKET_ADMIN);
        _call(address(SECONDARY_VENUE), abi.encodeWithSelector(SECONDARY_VENUE.setMarketClosed.selector, false));
    }

    function coordinatorCloseSecondaryVenue() external {
        VM.prank(OWNER_ADDRESS);
        COORDINATOR.setSecondaryVenueMigrationStatus(address(SECONDARY_VENUE), true);
    }

    function ownerClearSecondaryVenueMigrationLock() external {
        VM.prank(OWNER_ADDRESS);
        SECONDARY_VENUE.setMigrationMarketClosed(false);
    }

    function adminCloseMatchingEngine() external {
        VM.prank(MARKET_ADMIN);
        _call(address(MATCHING_ENGINE), abi.encodeWithSelector(MATCHING_ENGINE.setMarketClosed.selector, true));
    }

    function adminOpenMatchingEngine() external {
        VM.prank(MARKET_ADMIN);
        _call(address(MATCHING_ENGINE), abi.encodeWithSelector(MATCHING_ENGINE.setMarketClosed.selector, false));
    }

    function coordinatorCloseMatchingEngine() external {
        VM.prank(OWNER_ADDRESS);
        COORDINATOR.setMatchingEngineMigrationStatus(address(MATCHING_ENGINE), true);
    }

    function ownerClearMatchingEngineMigrationLock() external {
        VM.prank(OWNER_ADDRESS);
        MATCHING_ENGINE.setMigrationMarketClosed(false);
    }

    function emergencyFreezeSecondaryMarkets() external {
        VM.prank(EMERGENCY_OPERATOR);
        EMERGENCY_CONTROLLER.activateSecondaryVenueIncidentPosture();
    }

    function activateFullStopAndAttemptForbiddenOps() external {
        VM.prank(EMERGENCY_OPERATOR);
        EMERGENCY_CONTROLLER.activateFullStop();

        // Attempt primary purchase
        uint256 purchaseAmount = 1_000 * 1e6;
        VM.startPrank(INVESTOR_ONE);
        STABLE.approve(address(POOL), purchaseAmount);
        (bool purchaseOk,) = address(POOL).call(
            abi.encodeWithSelector(POOL.purchase.selector, purchaseAmount, INVESTOR_ONE)
        );
        VM.stopPrank();
        if (purchaseOk) { fullStopPurchaseSucceeded = true; }

        // Attempt revenue deposit
        VM.startPrank(OWNER_ADDRESS);
        STABLE.approve(address(DISTRIBUTOR), purchaseAmount);
        (bool depositOk,) = address(DISTRIBUTOR).call(
            abi.encodeWithSelector(
                DISTRIBUTOR.depositRevenue.selector,
                purchaseAmount,
                "EMERGENCY-PROBE",
                "Full-stop probe deposit",
                "ipfs://probe",
                keccak256("emergency-probe")
            )
        );
        VM.stopPrank();
        if (depositOk) { fullStopDepositSucceeded = true; }

        // Attempt buyback redemption
        uint256 investorBalance = TOKEN.balanceOf(INVESTOR_ONE);
        if (investorBalance > 0) {
            VM.startPrank(INVESTOR_ONE);
            TOKEN.approve(address(VAULT), 1);
            (bool redeemOk,) = address(VAULT).call(
                abi.encodeWithSelector(VAULT.redeemToBuyback.selector, 1)
            );
            VM.stopPrank();
            if (redeemOk) { fullStopRedemptionSucceeded = true; }
        }

        // Attempt signed order execution
        if (_persistentOrderInitialized) {
            bytes memory sig = _signOrder(_persistentOrder);
            VM.prank(ORDER_TAKER);
            (bool tradeOk,) = address(MATCHING_ENGINE).call(
                abi.encodeWithSelector(
                    MATCHING_ENGINE.executeOrder.selector,
                    _persistentOrder, sig, 1, _persistentOrder.limitPrice, ORDER_TAKER, address(0)
                )
            );
            if (tradeOk) { fullStopTradeSucceeded = true; }
        }
    }

    function marketAdminHaltTrading() external {
        VM.prank(MARKET_ADMIN);
        _call(address(RISK_CONTROLS), abi.encodeWithSelector(RISK_CONTROLS.setTradingHalted.selector, true));
    }

    function marketAdminResumeTrading() external {
        VM.prank(MARKET_ADMIN);
        _call(address(RISK_CONTROLS), abi.encodeWithSelector(RISK_CONTROLS.setTradingHalted.selector, false));
    }

    function scheduleGovernanceOpAsProposer() external {
        if (governanceOperationPending) {
            return;
        }

        governanceOperationSalt = keccak256(abi.encode("stateful-governance-op", governanceOperationNonce++));

        VM.prank(GOVERNANCE_PROPOSER);
        GOVERNANCE_TIMELOCK.schedule(address(GOVERNANCE_TARGET), 0, _governanceCalldata(), governanceOperationSalt);

        governanceOperationPending = true;
        governanceOperationReady = false;
    }

    function advanceGovernanceDelay() external {
        if (!governanceOperationPending || governanceOperationReady) {
            return;
        }

        VM.warp(block.timestamp + GOVERNANCE_TIMELOCK.minDelay());
        governanceOperationReady = true;
    }

    function executeGovernanceOpAsExecutor() external {
        if (!governanceOperationPending || !governanceOperationReady) {
            return;
        }

        VM.prank(GOVERNANCE_EXECUTOR);
        GOVERNANCE_TIMELOCK.execute(address(GOVERNANCE_TARGET), 0, _governanceCalldata(), governanceOperationSalt);

        governanceOperationPending = false;
        governanceOperationReady = false;
    }

    function cancelGovernanceOpAsCanceller() external {
        if (!governanceOperationPending) {
            return;
        }

        VM.prank(GOVERNANCE_CANCELLER);
        GOVERNANCE_TIMELOCK.cancel(address(GOVERNANCE_TARGET), 0, _governanceCalldata(), governanceOperationSalt);

        governanceOperationPending = false;
        governanceOperationReady = false;
    }

    function ownerAttemptGovernanceSchedule() external {
        bytes32 candidateSalt = keccak256(abi.encode("owner-bypass-probe", governanceOperationNonce++));

        VM.prank(OWNER_ADDRESS);
        (bool success,) = address(GOVERNANCE_TIMELOCK).call(
            abi.encodeWithSelector(
                GOVERNANCE_TIMELOCK.schedule.selector, address(GOVERNANCE_TARGET), uint256(0), _governanceCalldata(), candidateSalt
            )
        );

        if (success) {
            ownerScheduleSucceededAfterDisable = true;
        }
    }

    function ownerAttemptGovernanceExecute() external {
        if (!governanceOperationPending || !governanceOperationReady) {
            return;
        }

        VM.prank(OWNER_ADDRESS);
        (bool success,) = address(GOVERNANCE_TIMELOCK).call(
            abi.encodeWithSelector(
                GOVERNANCE_TIMELOCK.execute.selector,
                address(GOVERNANCE_TARGET),
                uint256(0),
                _governanceCalldata(),
                governanceOperationSalt
            )
        );

        if (success) {
            ownerExecuteSucceededAfterDisable = true;
            governanceOperationPending = false;
            governanceOperationReady = false;
        }
    }

    function ownerAttemptGovernanceCancel() external {
        if (!governanceOperationPending) {
            return;
        }

        VM.prank(OWNER_ADDRESS);
        (bool success,) = address(GOVERNANCE_TIMELOCK).call(
            abi.encodeWithSelector(
                GOVERNANCE_TIMELOCK.cancel.selector,
                address(GOVERNANCE_TARGET),
                uint256(0),
                _governanceCalldata(),
                governanceOperationSalt
            )
        );

        if (success) {
            ownerCancelSucceededAfterDisable = true;
            governanceOperationPending = false;
            governanceOperationReady = false;
        }
    }

    function createInvestorListing(uint96 tokenAmountRaw, uint32 expiryOffsetRaw) external {
        _refreshTrackedListing();
        if (trackedListingId != 0) {
            return;
        }

        uint256 sellerBalance = TOKEN.balanceOf(INVESTOR_ONE);
        if (sellerBalance == 0) {
            return;
        }

        uint256 listingAmount = (uint256(tokenAmountRaw) % sellerBalance) + 1;
        uint256 expiry = block.timestamp + (uint256(expiryOffsetRaw) % 7 days) + 1 hours;

        VM.startPrank(INVESTOR_ONE);
        TOKEN.approve(address(SECONDARY_VENUE), listingAmount);
        trackedListingId = SECONDARY_VENUE.createListing(listingAmount, 2_000_000, expiry, INVESTOR_ONE);
        VM.stopPrank();
    }

    function purchaseInvestorListing(uint96 tokenAmountRaw) external {
        _refreshTrackedListing();
        if (trackedListingId == 0) {
            return;
        }

        (,,, uint256 amountRemaining,, bool active) = SECONDARY_VENUE.listingState(trackedListingId);
        if (!active || amountRemaining == 0) {
            trackedListingId = 0;
            return;
        }

        uint256 purchaseAmount = (uint256(tokenAmountRaw) % amountRemaining) + 1;
        uint256 quotedAmount = SECONDARY_VENUE.quotePurchase(trackedListingId, purchaseAmount);

        VM.startPrank(INVESTOR_TWO);
        STABLE.approve(address(SECONDARY_VENUE), quotedAmount);
        SECONDARY_VENUE.purchase(trackedListingId, purchaseAmount, INVESTOR_TWO);
        VM.stopPrank();

        _refreshTrackedListing();
    }

    function closeOrExpireInvestorListing(bool expireListing) external {
        _refreshTrackedListing();
        if (trackedListingId == 0) {
            return;
        }

        (,,,, uint256 expiry, bool active) = SECONDARY_VENUE.listingState(trackedListingId);
        if (!active) {
            trackedListingId = 0;
            return;
        }

        if (expireListing) {
            if (expiry == 0) {
                return;
            }
            VM.warp(expiry + 1);
            SECONDARY_VENUE.closeExpiredListing(trackedListingId);
        } else {
            VM.prank(INVESTOR_ONE);
            SECONDARY_VENUE.cancelListing(trackedListingId);
        }

        trackedListingId = 0;
    }

    function ownerDepositRevenue(uint96 amountRaw) external {
        uint256 amount = (uint256(amountRaw) % (2_500 * 1e6)) + 1e6;

        VM.startPrank(OWNER_ADDRESS);
        STABLE.approve(address(DISTRIBUTOR), amount);
        DISTRIBUTOR.depositRevenue(
            amount,
            _distributionLabel(),
            "Stateful lifecycle invariant deposit",
            "ipfs://steam/invariant-revenue.json",
            keccak256(abi.encode("stateful-deposit", nextRevenueSequence - 1, amount))
        );
        VM.stopPrank();

        uint256 currentMrps = DISTRIBUTOR.magnifiedRevenuePerShare();
        if (currentMrps < lastMagnifiedRevenuePerShare) {
            magnifiedRevenuePerShareDecreased = true;
        }
        lastMagnifiedRevenuePerShare = currentMrps;
    }

    function investorClaimRevenue() external {
        uint256 claimable = DISTRIBUTOR.withdrawableRevenueOf(INVESTOR_ONE);
        if (claimable == 0) {
            return;
        }

        VM.prank(INVESTOR_ONE);
        DISTRIBUTOR.claimRevenue();
    }

    function investorTwoClaimRevenue() external {
        uint256 claimable = DISTRIBUTOR.withdrawableRevenueOf(INVESTOR_TWO);
        if (claimable == 0) {
            return;
        }

        VM.prank(INVESTOR_TWO);
        DISTRIBUTOR.claimRevenue();
    }

    function fundBuybackReserve(uint96 amountRaw) external {
        uint256 amount = (uint256(amountRaw) % (3_000 * 1e6)) + 1e6;

        VM.startPrank(OWNER_ADDRESS);
        STABLE.approve(address(VAULT), amount);
        VAULT.fundBuybackReserve(amount);
        VM.stopPrank();

        cumulativeBuybackReserveFunded += amount;
    }

    function investorRedeemToBuyback(uint96 amountRaw) external {
        uint256 investorBalance = TOKEN.balanceOf(INVESTOR_ONE);
        if (investorBalance == 0) {
            return;
        }

        uint256 redeemAmount = (uint256(amountRaw) % investorBalance) + 1;
        uint256 quotedPayout = VAULT.quoteBuyback(redeemAmount);
        if (quotedPayout == 0 || quotedPayout > VAULT.buybackReserveBalance()) {
            return;
        }

        uint256 reserveBefore = VAULT.buybackReserveBalance();
        VM.startPrank(INVESTOR_ONE);
        TOKEN.approve(address(VAULT), redeemAmount);
        VAULT.redeemToBuyback(redeemAmount);
        VM.stopPrank();
        uint256 reserveAfter = VAULT.buybackReserveBalance();
        cumulativeBuybackSettlementPaid += (reserveBefore - reserveAfter);
    }

    function pauseBuybackVault() external {
        VM.prank(OWNER_ADDRESS);
        _call(address(VAULT), abi.encodeWithSelector(VAULT.pause.selector));
    }

    function unpauseBuybackVault() external {
        VM.prank(OWNER_ADDRESS);
        _call(address(VAULT), abi.encodeWithSelector(VAULT.unpause.selector));
    }

    function attemptRedeemWhilePaused(uint96 amountRaw) external {
        uint256 investorBalance = TOKEN.balanceOf(INVESTOR_ONE);
        if (investorBalance == 0) {
            return;
        }

        uint256 redeemAmount = (uint256(amountRaw) % investorBalance) + 1;
        uint256 quotedPayout = VAULT.quoteBuyback(redeemAmount);
        if (quotedPayout == 0 || quotedPayout > VAULT.buybackReserveBalance()) {
            return;
        }

        VM.prank(OWNER_ADDRESS);
        _call(address(VAULT), abi.encodeWithSelector(VAULT.pause.selector));

        VM.startPrank(INVESTOR_ONE);
        TOKEN.approve(address(VAULT), redeemAmount);
        (bool success,) = address(VAULT).call(abi.encodeWithSelector(VAULT.redeemToBuyback.selector, redeemAmount));
        VM.stopPrank();

        if (success) {
            pausedRedemptionSucceeded = true;
        }
    }

    function deprecateSecondaryVenue() external {
        VM.prank(OWNER_ADDRESS);
        VENUE_REGISTRY.setVenueDeprecated(
            address(SECONDARY_VENUE), true, "ipfs://steam/venues/secondary-trading-venue-deprecated.json"
        );
    }

    function attemptReactivateDeprecatedVenue() external {
        (, , bool deprecated, , , , , , ,) = VENUE_REGISTRY.venueState(address(SECONDARY_VENUE));
        if (!deprecated) {
            return;
        }

        VM.prank(OWNER_ADDRESS);
        (bool success,) = address(VENUE_REGISTRY).call(
            abi.encodeWithSelector(VENUE_REGISTRY.setVenueActive.selector, address(SECONDARY_VENUE), true)
        );

        if (success) {
            deprecatedVenueReactivationSucceeded = true;
        }
    }

    function initiateTrackedSellOrder() external {
        if (_persistentOrderInitialized) {
            return;
        }

        _openMatchingLayer();
        _ensureOrderParticipantsReady();

        uint256 sellerBalance = TOKEN.balanceOf(ORDER_SELLER);
        if (sellerBalance < 2) {
            return;
        }

        MarketTypes.MakerOrder memory order = _buildSellOrder(STANDARD_ORDER_CLASS);
        bytes32 orderHash = ORDER_BOOK.hashOrder(order);

        _persistentOrder = order;
        _persistentOrderHash = orderHash;
        _persistentOrderTrackedFills = 0;
        _persistentOrderInitialized = true;
    }

    function fillTrackedOrderPartially(uint96 fillAmountRaw) external {
        if (!_persistentOrderInitialized) {
            return;
        }

        uint256 alreadyFilled = ORDER_BOOK.filledTokenAmount(_persistentOrderHash);
        if (alreadyFilled >= _persistentOrder.totalTokenAmount) {
            return;
        }

        uint256 remaining = _persistentOrder.totalTokenAmount - alreadyFilled;
        uint256 fillAmount = (uint256(fillAmountRaw) % remaining) + 1;

        _openMatchingLayer();
        _ensureOrderParticipantsReady();

        bytes memory signature = _signOrder(_persistentOrder);

        VM.prank(ORDER_TAKER);
        (bool success,) = address(MATCHING_ENGINE).call(
            abi.encodeWithSelector(
                MATCHING_ENGINE.executeOrder.selector,
                _persistentOrder,
                signature,
                fillAmount,
                _persistentOrder.limitPrice,
                ORDER_TAKER,
                address(0)
            )
        );

        if (success) {
            _persistentOrderTrackedFills += fillAmount;
            if (_persistentOrderTrackedFills > _persistentOrder.totalTokenAmount) {
                _persistentOrderFillExceededTotal = true;
            }
        }
    }

    function attemptSignedOrderWhileHalted(uint96 fillAmountRaw) external {
        _openMatchingLayer();
        _ensureOrderParticipantsReady();

        VM.prank(MARKET_ADMIN);
        RISK_CONTROLS.setTradingHalted(true);

        MarketTypes.MakerOrder memory order = _buildSellOrder(STANDARD_ORDER_CLASS);
        uint256 fillAmount = _boundedFillAmount(order.totalTokenAmount, fillAmountRaw);

        VM.prank(ORDER_TAKER);
        (bool success,) = address(MATCHING_ENGINE).call(
            abi.encodeWithSelector(
                MATCHING_ENGINE.executeOrder.selector, order, _signOrder(order), fillAmount, 2_000_000, ORDER_TAKER, address(0)
            )
        );

        if (success) {
            haltedExecutionSucceeded = true;
        }
    }

    function attemptSignedOrderWithInvalidClass(uint96 fillAmountRaw) external {
        _openMatchingLayer();
        _ensureOrderParticipantsReady();

        VM.prank(MARKET_ADMIN);
        RISK_CONTROLS.setInvalidOrderClass(INVALID_ORDER_CLASS, true);

        MarketTypes.MakerOrder memory order = _buildSellOrder(INVALID_ORDER_CLASS);
        uint256 fillAmount = _boundedFillAmount(order.totalTokenAmount, fillAmountRaw);

        VM.prank(ORDER_TAKER);
        (bool success,) = address(MATCHING_ENGINE).call(
            abi.encodeWithSelector(
                MATCHING_ENGINE.executeOrder.selector, order, _signOrder(order), fillAmount, 2_000_000, ORDER_TAKER, address(0)
            )
        );

        if (success) {
            invalidClassExecutionSucceeded = true;
        }
    }

    function cancelPersistentOrderAndAttemptFill(uint96 fillAmountRaw) external {
        if (!_persistentOrderInitialized) { return; }

        bytes32 orderHash = ORDER_BOOK.hashOrder(_persistentOrder);
        if (ORDER_BOOK.cancelledOrders(orderHash)) { return; }

        VM.prank(ORDER_SELLER);
        ORDER_BOOK.cancelOrder(_persistentOrder);

        _openMatchingLayer();
        _ensureOrderParticipantsReady();
        bytes memory sig = _signOrder(_persistentOrder);
        uint256 fillAmount = _boundedFillAmount(_persistentOrder.totalTokenAmount, fillAmountRaw);

        VM.prank(ORDER_TAKER);
        (bool success,) = address(MATCHING_ENGINE).call(
            abi.encodeWithSelector(
                MATCHING_ENGINE.executeOrder.selector,
                _persistentOrder, sig, fillAmount, _persistentOrder.limitPrice, ORDER_TAKER, address(0)
            )
        );

        if (success) {
            cancelledOrderFillSucceeded = true;
        }
    }

    function invalidatePersistentNonceAndAttemptFill(uint96 fillAmountRaw) external {
        if (!_persistentOrderInitialized) { return; }

        uint256 currentMinNonce = ORDER_BOOK.minimumValidNonce(ORDER_SELLER);
        if (_persistentOrder.nonce < currentMinNonce) { return; }

        VM.prank(ORDER_SELLER);
        ORDER_BOOK.invalidateUpTo(_persistentOrder.nonce + 1);

        _openMatchingLayer();
        _ensureOrderParticipantsReady();
        bytes memory sig = _signOrder(_persistentOrder);
        uint256 fillAmount = _boundedFillAmount(_persistentOrder.totalTokenAmount, fillAmountRaw);

        VM.prank(ORDER_TAKER);
        (bool success,) = address(MATCHING_ENGINE).call(
            abi.encodeWithSelector(
                MATCHING_ENGINE.executeOrder.selector,
                _persistentOrder, sig, fillAmount, _persistentOrder.limitPrice, ORDER_TAKER, address(0)
            )
        );

        if (success) {
            invalidatedNonceOrderFillSucceeded = true;
        }
    }

    function attemptExpireAndExecuteGovernanceOp() external {
        bytes32 expirySalt = keccak256(abi.encode("expiry-probe", governanceOperationNonce++));

        VM.prank(GOVERNANCE_PROPOSER);
        GOVERNANCE_TIMELOCK.schedule(address(GOVERNANCE_TARGET), 0, _governanceCalldata(), expirySalt);

        VM.warp(block.timestamp + GOVERNANCE_TIMELOCK.minDelay() + GOVERNANCE_TIMELOCK.OPERATION_GRACE_PERIOD() + 1);

        if (governanceOperationPending) {
            governanceOperationReady = false;
        }

        VM.prank(GOVERNANCE_EXECUTOR);
        (bool success,) = address(GOVERNANCE_TIMELOCK).call(
            abi.encodeWithSelector(
                GOVERNANCE_TIMELOCK.execute.selector,
                address(GOVERNANCE_TARGET), uint256(0), _governanceCalldata(), expirySalt
            )
        );

        if (success) {
            expiredGovernanceOpExecutionSucceeded = true;
        }
    }

    function attemptRescheduleExecutedGovernanceOp() external {
        bytes32 replaySalt = keccak256(abi.encode("replay-probe", governanceOperationNonce++));

        VM.prank(GOVERNANCE_PROPOSER);
        (bool scheduleOk,) = address(GOVERNANCE_TIMELOCK).call(
            abi.encodeWithSelector(
                GOVERNANCE_TIMELOCK.schedule.selector,
                address(GOVERNANCE_TARGET), uint256(0), _governanceCalldata(), replaySalt
            )
        );
        if (!scheduleOk) { return; }

        VM.warp(block.timestamp + GOVERNANCE_TIMELOCK.minDelay());

        if (governanceOperationPending) {
            governanceOperationReady = false;
        }

        VM.prank(GOVERNANCE_EXECUTOR);
        (bool executeOk,) = address(GOVERNANCE_TIMELOCK).call(
            abi.encodeWithSelector(
                GOVERNANCE_TIMELOCK.execute.selector,
                address(GOVERNANCE_TARGET), uint256(0), _governanceCalldata(), replaySalt
            )
        );
        if (!executeOk) { return; }

        VM.prank(GOVERNANCE_PROPOSER);
        (bool rescheduleSuccess,) = address(GOVERNANCE_TIMELOCK).call(
            abi.encodeWithSelector(
                GOVERNANCE_TIMELOCK.schedule.selector,
                address(GOVERNANCE_TARGET), uint256(0), _governanceCalldata(), replaySalt
            )
        );

        if (rescheduleSuccess) {
            executedGovernanceOpRescheduled = true;
        }
    }

    function governanceOwnerBypassDisabled() external view returns (bool) {
        return GOVERNANCE_TIMELOCK.ownerBypassDisabled();
    }

    function governanceOwnerBypassViolationFlags() external view returns (bool schedule, bool execute, bool cancel) {
        return (
            ownerScheduleSucceededAfterDisable, ownerExecuteSucceededAfterDisable, ownerCancelSucceededAfterDisable
        );
    }

    function haltedExecutionSucceededUnexpectedly() external view returns (bool) {
        return haltedExecutionSucceeded;
    }

    function invalidClassExecutionSucceededUnexpectedly() external view returns (bool) {
        return invalidClassExecutionSucceeded;
    }

    function pausedRedemptionSucceededUnexpectedly() external view returns (bool) {
        return pausedRedemptionSucceeded;
    }

    function deprecatedVenueReactivationSucceededUnexpectedly() external view returns (bool) {
        return deprecatedVenueReactivationSucceeded;
    }

    function persistentOrderFillState()
        external
        view
        returns (bool initialized, bytes32 orderHash, uint256 orderTotal, uint256 trackedFills, uint256 onChainFills)
    {
        initialized = _persistentOrderInitialized;
        orderHash = _persistentOrderHash;
        orderTotal = _persistentOrder.totalTokenAmount;
        trackedFills = _persistentOrderTrackedFills;
        onChainFills = _persistentOrderInitialized ? ORDER_BOOK.filledTokenAmount(_persistentOrderHash) : 0;
    }

    function persistentOrderFillExceededTotalUnexpectedly() external view returns (bool) {
        return _persistentOrderFillExceededTotal;
    }

    function cancelledOrderFillSucceededUnexpectedly() external view returns (bool) {
        return cancelledOrderFillSucceeded;
    }

    function invalidatedNonceOrderFillSucceededUnexpectedly() external view returns (bool) {
        return invalidatedNonceOrderFillSucceeded;
    }

    function expiredGovernanceOpExecutionSucceededUnexpectedly() external view returns (bool) {
        return expiredGovernanceOpExecutionSucceeded;
    }

    function executedGovernanceOpRescheduledUnexpectedly() external view returns (bool) {
        return executedGovernanceOpRescheduled;
    }

    function fullStopViolationFlags()
        external
        view
        returns (bool purchase, bool deposit, bool redemption, bool trade)
    {
        return (fullStopPurchaseSucceeded, fullStopDepositSucceeded, fullStopRedemptionSucceeded, fullStopTradeSucceeded);
    }

    function trackedOrderParticipants() external view returns (address seller, address taker) {
        return (ORDER_SELLER, ORDER_TAKER);
    }

    function magnifiedRevenuePerShareDecreasedUnexpectedly() external view returns (bool) {
        return magnifiedRevenuePerShareDecreased;
    }

    function buybackAccountingState()
        external
        view
        returns (uint256 totalFunded, uint256 totalPaidOut)
    {
        return (cumulativeBuybackReserveFunded, cumulativeBuybackSettlementPaid);
    }

    function _openMatchingLayer() internal {
        VM.prank(MARKET_ADMIN);
        _call(address(MATCHING_ENGINE), abi.encodeWithSelector(MATCHING_ENGINE.setMarketClosed.selector, false));
        VM.prank(MARKET_ADMIN);
        _call(address(RISK_CONTROLS), abi.encodeWithSelector(RISK_CONTROLS.setTradingHalted.selector, false));
        VM.prank(MARKET_ADMIN);
        _call(
            address(RISK_CONTROLS),
            abi.encodeWithSelector(RISK_CONTROLS.setInvalidOrderClass.selector, INVALID_ORDER_CLASS, false)
        );
    }

    function _ensureOrderParticipantsReady() internal {
        if (TOKEN.balanceOf(ORDER_SELLER) == 0) {
            uint256 paymentAmount = 20_000 * 1e6;
            VM.prank(OWNER_ADDRESS);
            STABLE.mint(ORDER_SELLER, paymentAmount);
            VM.startPrank(ORDER_SELLER);
            STABLE.approve(address(POOL), paymentAmount);
            POOL.purchase(paymentAmount, ORDER_SELLER);
            VM.stopPrank();
        }

        if (STABLE.balanceOf(ORDER_TAKER) < 100_000 * 1e6) {
            VM.prank(OWNER_ADDRESS);
            STABLE.mint(ORDER_TAKER, 100_000 * 1e6);
        }

        VM.prank(ORDER_SELLER);
        TOKEN.approve(address(SETTLEMENT_ROUTER), type(uint256).max);

        VM.prank(ORDER_TAKER);
        STABLE.approve(address(SETTLEMENT_ROUTER), type(uint256).max);
    }

    function _refreshTrackedListing() internal {
        if (trackedListingId == 0) {
            return;
        }

        (,,,,, bool active) = SECONDARY_VENUE.listingState(trackedListingId);
        if (!active) {
            trackedListingId = 0;
        }
    }

    function _buildSellOrder(bytes32 orderClass) internal returns (MarketTypes.MakerOrder memory order) {
        uint256 sellerBalance = TOKEN.balanceOf(ORDER_SELLER);

        order = MarketTypes.MakerOrder({
            maker: ORDER_SELLER,
            authorizedTaker: address(0),
            productToken: address(TOKEN),
            settlementToken: address(STABLE),
            totalTokenAmount: sellerBalance,
            limitPrice: 2_000_000,
            minFillAmount: 1,
            expiry: block.timestamp + 7 days,
            nonce: nextOrderNonce++,
            maxFeeBps: 500,
            side: MarketTypes.Side.SELL,
            orderClass: orderClass
        });
    }

    function _signOrder(MarketTypes.MakerOrder memory order) internal returns (bytes memory signature) {
        bytes32 digest = ORDER_BOOK.hashOrder(order);
        (uint8 v, bytes32 r, bytes32 s) = VM.sign(ORDER_SELLER_PK, digest);
        signature = abi.encodePacked(r, s, v);
    }

    function _boundedFillAmount(uint256 totalTokenAmount, uint96 fillAmountRaw) internal pure returns (uint256) {
        if (totalTokenAmount == 0) {
            return 0;
        }

        return (uint256(fillAmountRaw) % totalTokenAmount) + 1;
    }

    function _distributionLabel() internal returns (string memory) {
        string memory label = string(abi.encodePacked("INV-", _toString(nextRevenueSequence)));
        nextRevenueSequence += 1;
        return label;
    }

    function _governanceCalldata() internal pure returns (bytes memory) {
        return abi.encodeWithSelector(GovernanceActionTarget.ping.selector);
    }

    function _toString(uint256 value) internal pure returns (string memory) {
        if (value == 0) {
            return "0";
        }

        uint256 length;
        uint256 temp = value;
        while (temp != 0) {
            length++;
            temp /= 10;
        }

        bytes memory buffer = new bytes(length);
        while (value != 0) {
            length -= 1;
            buffer[length] = bytes1(uint8(48 + (value % 10)));
            value /= 10;
        }

        return string(buffer);
    }

    function _call(address target, bytes memory data) internal {
        (bool success,) = target.call(data);
        success;
    }
}

contract StatefulLifecycleInvariantTest is SystemTestBase {
    uint256 internal constant SELL_ORDER_SELLER_PK = 0xA11CE33;
    uint256 internal constant SELL_ORDER_TAKER_PK = 0xB0B22;

    address internal constant INVARIANT_SALE_ADMIN = address(0xF001);
    address internal constant INVARIANT_MARKET_ADMIN = address(0xF002);
    address internal constant GOVERNANCE_PROPOSER = address(0xF101);
    address internal constant GOVERNANCE_EXECUTOR = address(0xF102);
    address internal constant GOVERNANCE_CANCELLER = address(0xF103);

    MigrationCoordinator internal coordinator;
    LifecycleAbuseHandler internal handler;
    CoreTimelock internal governanceTimelock;
    GovernanceActionTarget internal governanceTarget;

    function setUp() public override {
        super.setUp();

        _purchase(INVESTOR, 120_000 * 1e6);
        _queueAndExecuteBuybackPriceUpdate(1_500_000);
        _queueAndExecuteMinimumBuybackNoticePeriodUpdate(1 days);
        _queueAndExecuteBuybackWindowUpdate(block.timestamp + 1 days, block.timestamp + 7 days);
        vault.setBuybackActive(true);
        VM.warp(block.timestamp + 1 days + 1);

        pool.setSaleAdmin(INVARIANT_SALE_ADMIN);
        secondaryVenue.setMarketAdmin(INVARIANT_MARKET_ADMIN);
        marketMatchingEngine.setMarketAdmin(INVARIANT_MARKET_ADMIN);
        marketRiskControls.setRiskAdmin(INVARIANT_MARKET_ADMIN);

        coordinator = new MigrationCoordinator(address(this));
        pool.setMigrationCoordinator(address(coordinator));
        secondaryVenue.setMigrationCoordinator(address(coordinator));
        marketMatchingEngine.setMigrationCoordinator(address(coordinator));

        coordinator.registerModule(coordinator.MODULE_PRIMARY_ISSUANCE(), address(pool), true);
        coordinator.registerModule(coordinator.MODULE_SECONDARY_VENUE(), address(secondaryVenue), true);
        coordinator.registerModule(coordinator.MODULE_MATCHING_ENGINE(), address(marketMatchingEngine), true);

        governanceTimelock = new CoreTimelock(
            address(this), MIN_TEST_GOVERNANCE_DELAY, GOVERNANCE_PROPOSER, GOVERNANCE_EXECUTOR, GOVERNANCE_CANCELLER
        );
        governanceTarget = new GovernanceActionTarget();
        governanceTimelock.disableOwnerBypass();

        address orderTaker = VM.addr(SELL_ORDER_TAKER_PK);
        stable.mint(orderTaker, 100_000 * 1e6);

        LifecycleAbuseHandler.HandlerActors memory actors = LifecycleAbuseHandler.HandlerActors({
            ownerAddress: address(this),
            saleAdmin: INVARIANT_SALE_ADMIN,
            marketAdmin: INVARIANT_MARKET_ADMIN,
            emergencyOperator: EMERGENCY_OPERATOR,
            investorOne: INVESTOR,
            investorTwo: INVESTOR_TWO,
            governanceProposer: GOVERNANCE_PROPOSER,
            governanceExecutor: GOVERNANCE_EXECUTOR,
            governanceCanceller: GOVERNANCE_CANCELLER,
            orderSellerPk: SELL_ORDER_SELLER_PK,
            orderTaker: orderTaker
        });

        LifecycleAbuseHandler.HandlerContracts memory contracts_ = LifecycleAbuseHandler.HandlerContracts({
            pool: address(pool),
            secondaryVenue: address(secondaryVenue),
            matchingEngine: address(marketMatchingEngine),
            riskControls: address(marketRiskControls),
            emergencyController: address(emergencyController),
            coordinator: address(coordinator),
            venueRegistry: address(venueRegistry),
            distributor: address(distributor),
            vault: address(vault),
            orderBook: address(marketOrderBook),
            settlementRouter: address(marketSettlementRouter),
            token: address(token),
            stable: address(stable),
            governanceTimelock: address(governanceTimelock),
            governanceTarget: address(governanceTarget)
        });

        handler = new LifecycleAbuseHandler(actors, contracts_);
    }

    function invariant_migrationLockedPrimarySaleStaysClosed() public view {
        assertTrue(!pool.migrationSaleCloseLocked() || pool.saleClosed(), "migration-locked sale reopened");
    }

    function invariant_migrationLockedSecondaryVenueStaysClosed() public view {
        assertTrue(
            !secondaryVenue.migrationMarketCloseLocked() || secondaryVenue.marketClosed(),
            "migration-locked secondary venue reopened"
        );
    }

    function invariant_migrationLockedMatchingEngineStaysClosed() public view {
        assertTrue(
            !marketMatchingEngine.migrationMarketCloseLocked() || marketMatchingEngine.marketClosed(),
            "migration-locked matching engine reopened"
        );
    }

    function invariant_ownerBypassDisabledBlocksOwnerFallbackGovernance() public view {
        (bool scheduleViolation, bool executeViolation, bool cancelViolation) =
            handler.governanceOwnerBypassViolationFlags();

        assertTrue(handler.governanceOwnerBypassDisabled(), "governance owner bypass re-enabled");
        assertTrue(!scheduleViolation, "disabled owner bypass still allowed schedule fallback");
        assertTrue(!executeViolation, "disabled owner bypass still allowed execute fallback");
        assertTrue(!cancelViolation, "disabled owner bypass still allowed cancel fallback");
    }

    function invariant_haltedTradingNeverExecutesOrder() public view {
        assertTrue(!handler.haltedExecutionSucceededUnexpectedly(), "trading halt allowed a successful match");
    }

    function invariant_invalidOrderClassNeverExecutesOrder() public view {
        assertTrue(!handler.invalidClassExecutionSucceededUnexpectedly(), "invalid order class executed successfully");
    }

    function invariant_excludedVenueNeverAccruesClaims() public view {
        assertEq(distributor.withdrawableRevenueOf(address(secondaryVenue)), 0, "excluded venue accrued claims");
        assertEq(distributor.excludedVenueInventory(), secondaryVenue.activeListingInventory(), "excluded inventory mismatch");
    }

    function invariant_claimableAndExcludedInventoryReconcileTotalSupply() public view {
        assertEq(
            distributor.claimableSupply()
                + distributor.excludedVenueInventory()
                + token.balanceOf(TREASURY)
                + token.balanceOf(address(pool)),
            token.totalSupply(),
            "claimable, excluded, treasury, and sale inventory diverged from total supply"
        );
    }

    function invariant_secondaryVenueCustodyTracksActiveListingInventory() public view {
        assertEq(
            token.balanceOf(address(secondaryVenue)),
            secondaryVenue.activeListingInventory(),
            "secondary venue custody diverged from active listing inventory"
        );
    }

    function invariant_holderClaimsStayWithinDepositedRevenue() public view {
        assertTrue(
            _trackedWithdrawableTotal() + distributor.totalRevenueClaimed() <= distributor.totalRevenueDeposited(),
            "claimed plus tracked withdrawable holder revenue exceeded deposited holder revenue"
        );
    }

    function invariant_buybackReserveLedgerNeverExceedsSettlementLiquidity() public view {
        assertTrue(
            vault.buybackReserveBalance() <= vault.settlementTokenBalance(),
            "buyback reserve ledger exceeded settlement liquidity"
        );
    }

    function invariant_distributorSettlementBalanceCoversPendingClaims() public view {
        assertTrue(
            distributor.settlementTokenBalance() >= distributor.unclaimedRevenueBalance(),
            "distributor settlement token balance insufficient to cover unclaimed holder revenue"
        );
    }

    function invariant_pausedBuybackNeverAllowsRedemption() public view {
        assertTrue(!handler.pausedRedemptionSucceededUnexpectedly(), "paused vault allowed redemption");
    }

    function invariant_deprecatedVenueCannotBeReactivated() public view {
        (bool registered, bool active, bool deprecated,,,,,,,) = venueRegistry.venueState(address(secondaryVenue));
        registered;

        if (deprecated) {
            assertTrue(!active, "deprecated venue stayed active");
        }

        assertTrue(!handler.deprecatedVenueReactivationSucceededUnexpectedly(), "deprecated venue was reactivated");
    }

    function invariant_orderFillNeverExceedsOrderTotal() public view {
        (
            bool initialized,
            bytes32 orderHash,
            uint256 orderTotal,
            uint256 trackedFills,
            uint256 onChainFills
        ) = handler.persistentOrderFillState();

        assertTrue(!handler.persistentOrderFillExceededTotalUnexpectedly(), "handler tracked fills exceeded order total");

        if (!initialized) {
            return;
        }

        assertTrue(onChainFills <= orderTotal, "on-chain fill amount exceeded order total");
        assertTrue(trackedFills <= orderTotal, "locally tracked fills exceeded order total");
        assertEq(onChainFills, trackedFills, "on-chain fill state diverged from handler tracking");
        orderHash;
    }

    function invariant_cancelledOrderNeverSettles() public view {
        assertTrue(
            !handler.cancelledOrderFillSucceededUnexpectedly(),
            "cancelled order was successfully filled after cancellation"
        );
    }

    function invariant_invalidatedNonceOrderNeverSettles() public view {
        assertTrue(
            !handler.invalidatedNonceOrderFillSucceededUnexpectedly(),
            "invalidated-nonce order was successfully filled after nonce invalidation"
        );
    }

    function invariant_expiredGovernanceOperationNeverExecutes() public view {
        assertTrue(
            !handler.expiredGovernanceOpExecutionSucceededUnexpectedly(),
            "expired governance operation was successfully executed"
        );
    }

    function invariant_executedGovernanceOperationNeverReentersQueue() public view {
        assertTrue(
            !handler.executedGovernanceOpRescheduledUnexpectedly(),
            "executed governance operation was re-scheduled into the pending queue"
        );
    }

    function invariant_deprecatedModuleNeverActiveForItsType() public view {
        address[3] memory modules = [address(pool), address(secondaryVenue), address(marketMatchingEngine)];
        bytes32[3] memory types_ = [
            coordinator.MODULE_PRIMARY_ISSUANCE(),
            coordinator.MODULE_SECONDARY_VENUE(),
            coordinator.MODULE_MATCHING_ENGINE()
        ];

        for (uint256 i = 0; i < modules.length; i++) {
            MigrationCoordinator.ModuleLifecycleState state = coordinator.moduleLifecycleState(modules[i]);
            if (
                state == MigrationCoordinator.ModuleLifecycleState.DEPRECATED_PRE_CUTOFF
                    || state == MigrationCoordinator.ModuleLifecycleState.DEPRECATED_POST_CUTOFF
                    || state == MigrationCoordinator.ModuleLifecycleState.FINALIZED_LEGACY
            ) {
                assertTrue(
                    coordinator.activeModuleByType(types_[i]) != modules[i],
                    "deprecated/finalized module is still the active module for its type"
                );
            }
        }
    }

    function invariant_magnifiedRevenuePerShareNeverDecreases() public view {
        assertTrue(
            !handler.magnifiedRevenuePerShareDecreasedUnexpectedly(),
            "magnifiedRevenuePerShare decreased -- revenue distribution accounting corrupted"
        );
    }

    function invariant_buybackReserveNeverExceedsCumulativeFunding() public view {
        (uint256 totalFunded, uint256 totalPaidOut) = handler.buybackAccountingState();
        assertTrue(
            vault.buybackReserveBalance() <= totalFunded - totalPaidOut,
            "buyback reserve ledger exceeds net funding (funded - paid out)"
        );
        assertTrue(
            totalPaidOut <= totalFunded,
            "buyback cumulative payouts exceeded cumulative funding"
        );
    }

    function invariant_venueRegistryDeprecatedNeverActive() public view {
        (bool registered, bool active, bool deprecated,,,,,,,) = venueRegistry.venueState(address(secondaryVenue));
        registered;
        if (deprecated) {
            assertTrue(!active, "venue registry: deprecated venue is marked active");
        }
    }

    function invariant_revenueAccountingFundamentalEquation() public view {
        uint256 deposited = distributor.totalRevenueDeposited();
        uint256 claimed = distributor.totalRevenueClaimed();
        uint256 unclaimed = distributor.unclaimedRevenueBalance();
        assertEq(deposited, claimed + unclaimed, "revenue accounting: deposited != claimed + unclaimed");
    }

    function invariant_fullStopBlocksAllEconomicIngress() public view {
        (bool purchase, bool deposit, bool redemption, bool trade) = handler.fullStopViolationFlags();
        assertTrue(!purchase, "full-stop emergency allowed a primary purchase");
        assertTrue(!deposit, "full-stop emergency allowed a revenue deposit");
        assertTrue(!redemption, "full-stop emergency allowed a buyback redemption");
        assertTrue(!trade, "full-stop emergency allowed a signed-order trade");
    }

    function targetContracts() public view returns (address[] memory targets) {
        targets = new address[](1);
        targets[0] = address(handler);
    }

    fallback(bytes calldata) external returns (bytes memory emptyArrayEncoding) {
        return abi.encode(new uint256[](0));
    }

    function _trackedWithdrawableTotal() internal view returns (uint256 totalWithdrawable) {
        (address orderSeller, address orderTaker) = handler.trackedOrderParticipants();

        totalWithdrawable += distributor.withdrawableRevenueOf(INVESTOR);
        totalWithdrawable += distributor.withdrawableRevenueOf(INVESTOR_TWO);
        totalWithdrawable += distributor.withdrawableRevenueOf(TREASURY);
        totalWithdrawable += distributor.withdrawableRevenueOf(address(pool));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(secondaryVenue));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(vault));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(distributor));
        totalWithdrawable += distributor.withdrawableRevenueOf(address(marketMatchingEngine));
        totalWithdrawable += distributor.withdrawableRevenueOf(orderSeller);
        totalWithdrawable += distributor.withdrawableRevenueOf(orderTaker);
    }
}
