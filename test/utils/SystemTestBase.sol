// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../../contracts/BuybackVault.sol";
import {MarketRiskControls} from "../../contracts/MarketRiskControls.sol";
import {MatchingEngine} from "../../contracts/MatchingEngine.sol";
import {MockStablecoin} from "../../contracts/mocks/MockStablecoin.sol";
import {PrimaryIssuancePool} from "../../contracts/PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../../contracts/RevenueDistributor.sol";
import {SecondaryTradingVenue} from "../../contracts/SecondaryTradingVenue.sol";
import {SettlementRouter} from "../../contracts/SettlementRouter.sol";
import {SignedOrderBook} from "../../contracts/SignedOrderBook.sol";
import {SteamRevenueToken} from "../../contracts/SteamRevenueToken.sol";
import {SystemEmergencyController} from "../../contracts/SystemEmergencyController.sol";
import {TransferVenueRegistry} from "../../contracts/TransferVenueRegistry.sol";
import {SteamRevenueAnalytics} from "../../contracts/analytics/SteamRevenueAnalytics.sol";

interface Vm {
    function addr(uint256 privateKey) external returns (address keyAddr);
    function prank(address newSender) external;
    function startPrank(address newSender) external;
    function stopPrank() external;
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
    function warp(uint256 newTimestamp) external;
    function label(address account, string calldata newLabel) external;
}

contract TestBase {
    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function assertEq(uint256 left, uint256 right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(address left, address right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(bool left, bool right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(bytes32 left, bytes32 right, string memory err) internal pure {
        require(left == right, err);
    }

    function assertEq(string memory left, string memory right, string memory err) internal pure {
        require(keccak256(bytes(left)) == keccak256(bytes(right)), err);
    }

    function assertTrue(bool condition, string memory err) internal pure {
        require(condition, err);
    }

    function assertApproxEq(uint256 left, uint256 right, uint256 tolerance, string memory err) internal pure {
        if (left > right) {
            require(left - right <= tolerance, err);
            return;
        }

        require(right - left <= tolerance, err);
    }
}

contract SystemTestBase is TestBase {
    uint256 internal constant INITIAL_SUPPLY = 1_000_000 * 1e18;
    uint256 internal constant SALE_INVENTORY = 400_000 * 1e18;
    uint256 internal constant STABLE_INITIAL_SUPPLY = 5_000_000 * 1e6;
    uint256 internal constant TOKEN_PRICE = 1_000_000;
    uint256 internal constant MIN_TEST_GOVERNANCE_DELAY = 1 hours;

    address internal constant TREASURY = address(0xCAFE);
    address internal constant NEW_TREASURY = address(0xFADE);
    address internal constant INVESTOR = address(0xBEEF);
    address internal constant INVESTOR_TWO = address(0xBEE2);
    address internal constant NEXT_OWNER = address(0xABCD);
    address internal constant OPERATOR = address(0x0A11CE);
    address internal constant METADATA_ADMIN = address(0xA001);
    address internal constant TREASURY_ADMIN = address(0xA002);
    address internal constant PAUSE_GUARDIAN = address(0xA003);
    address internal constant SALE_ADMIN = address(0xA004);
    address internal constant SALE_GUARDIAN = address(0xA005);
    address internal constant DISTRIBUTION_ADMIN = address(0xA006);
    address internal constant DISTRIBUTOR_GUARDIAN = address(0xA007);
    address internal constant BUYBACK_ADMIN = address(0xA008);
    address internal constant RESERVE_MANAGER = address(0xA009);
    address internal constant VAULT_GUARDIAN = address(0xA00A);
    address internal constant RESIDUAL_RECIPIENT = address(0xFEE1);
    address internal constant RECOVERY_RECIPIENT = address(0xD00D);
    address internal constant EXTERNAL_RECIPIENT = address(0xD0D0);
    address internal constant EMERGENCY_OPERATOR = address(0xD0E0);

    string internal constant ASSET_REFERENCE = "Steam Network Revenue Pool - Park A";
    string internal constant CONTRACT_URI = "ipfs://steam/contract.json";
    string internal constant ASSET_DOCUMENT_URI = "ipfs://steam/asset.json";
    string internal constant POLICY_URI = "ipfs://steam/policy.json";
    string internal constant TRANSFER_VENUE_POLICY_URI = "ipfs://steam/market-access.json";
    string internal constant MARKET_POLICY_URI = "ipfs://steam/signed-order-market.json";
    string internal constant REPORT_URI = "ipfs://steam/reports/2026-04.json";

    bytes32 internal constant REPORT_HASH = keccak256("2026-04-report");

    MockStablecoin internal stable;
    MockStablecoin internal auxiliaryToken;
    SteamRevenueToken internal token;
    PrimaryIssuancePool internal pool;
    RevenueDistributor internal distributor;
    BuybackVault internal vault;
    TransferVenueRegistry internal venueRegistry;
    SecondaryTradingVenue internal secondaryVenue;
    SignedOrderBook internal marketOrderBook;
    MarketRiskControls internal marketRiskControls;
    SettlementRouter internal marketSettlementRouter;
    MatchingEngine internal marketMatchingEngine;
    SystemEmergencyController internal emergencyController;
    SteamRevenueAnalytics internal analytics;

    function setUp() public virtual {
        _deployDefaultSystem();
    }

    function _deployDefaultSystem() internal {
        VM.label(address(this), "test-runner");
        VM.label(address(VM), "hevm-cheatcode");
        VM.label(TREASURY, "treasury");
        VM.label(NEW_TREASURY, "new-treasury");
        VM.label(INVESTOR, "investor");
        VM.label(INVESTOR_TWO, "investor-two");
        VM.label(NEXT_OWNER, "next-owner");
        VM.label(OPERATOR, "revenue-operator");
        VM.label(METADATA_ADMIN, "metadata-admin");
        VM.label(TREASURY_ADMIN, "treasury-admin");
        VM.label(PAUSE_GUARDIAN, "pause-guardian");
        VM.label(SALE_ADMIN, "sale-admin");
        VM.label(SALE_GUARDIAN, "sale-guardian");
        VM.label(DISTRIBUTION_ADMIN, "distribution-admin");
        VM.label(DISTRIBUTOR_GUARDIAN, "distributor-guardian");
        VM.label(BUYBACK_ADMIN, "buyback-admin");
        VM.label(RESERVE_MANAGER, "reserve-manager");
        VM.label(VAULT_GUARDIAN, "vault-guardian");
        VM.label(RESIDUAL_RECIPIENT, "residual-recipient");
        VM.label(RECOVERY_RECIPIENT, "recovery-recipient");
        VM.label(EXTERNAL_RECIPIENT, "external-recipient");
        VM.label(EMERGENCY_OPERATOR, "emergency-operator");

        stable = new MockStablecoin("Mock USD", "mUSD", 6, address(this), STABLE_INITIAL_SUPPLY);
        auxiliaryToken = new MockStablecoin("Mock Reward", "mRWD", 18, address(this), 20_000 * 1e18);

        token = new SteamRevenueToken(
            address(this),
            TREASURY,
            INITIAL_SUPPLY,
            ASSET_REFERENCE,
            CONTRACT_URI,
            ASSET_DOCUMENT_URI,
            POLICY_URI
        );

        pool = new PrimaryIssuancePool(address(this), address(token), address(stable), address(this), TOKEN_PRICE);
        distributor =
            new RevenueDistributor(address(this), address(token), address(pool), address(stable), OPERATOR, TREASURY);
        vault = new BuybackVault(address(this), address(token), address(stable));
        venueRegistry = new TransferVenueRegistry(
            address(this),
            address(token),
            address(distributor),
            address(vault),
            address(stable),
            TRANSFER_VENUE_POLICY_URI
        );
        secondaryVenue = new SecondaryTradingVenue(address(this), address(token), address(stable));
        emergencyController = new SystemEmergencyController(
            address(this),
            address(token),
            address(pool),
            address(distributor),
            address(vault),
            address(secondaryVenue)
        );
        marketOrderBook = new SignedOrderBook(address(this));
        marketRiskControls = new MarketRiskControls(address(this), address(stable), MARKET_POLICY_URI);
        marketSettlementRouter = new SettlementRouter(address(this));
        marketMatchingEngine = new MatchingEngine(
            address(this),
            address(marketOrderBook),
            address(marketSettlementRouter),
            address(marketRiskControls),
            TREASURY
        );
        analytics = new SteamRevenueAnalytics(address(token), address(pool), address(distributor), address(vault));

        token.setGovernanceDelay(MIN_TEST_GOVERNANCE_DELAY);
        distributor.setGovernanceDelay(MIN_TEST_GOVERNANCE_DELAY);
        vault.setGovernanceDelay(MIN_TEST_GOVERNANCE_DELAY);
        token.setLifecycleController(address(emergencyController));
        pool.setLifecycleController(address(emergencyController));
        distributor.setLifecycleController(address(emergencyController));
        vault.setLifecycleController(address(emergencyController));
        secondaryVenue.setLifecycleController(address(emergencyController));
        marketRiskControls.setLifecycleController(address(emergencyController));
        emergencyController.setEmergencyOperator(EMERGENCY_OPERATOR);
        token.setPauseGuardian(address(emergencyController));
        pool.setEmergencyGuardian(address(emergencyController));
        distributor.setEmergencyGuardian(address(emergencyController));
        vault.setEmergencyGuardian(address(emergencyController));
        secondaryVenue.setEmergencyGuardian(address(emergencyController));
        marketOrderBook.setMatchingEngine(address(marketMatchingEngine));
        marketSettlementRouter.setMatchingEngine(address(marketMatchingEngine));
        marketMatchingEngine.setFeeModel(100, 50);
        marketMatchingEngine.setLifecycleController(address(emergencyController));
        marketMatchingEngine.setEmergencyGuardian(address(emergencyController));
        marketRiskControls.setEmergencyGuardian(address(emergencyController));
        emergencyController.setAdvancedMarketStack(address(marketMatchingEngine), address(marketRiskControls));
        distributor.setVenueRegistryAdmin(address(venueRegistry));
        venueRegistry.registerVenue(
            address(secondaryVenue),
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            true,
            address(stable),
            0,
            0,
            0,
            "ipfs://steam/venues/secondary-trading-venue.json"
        );
        venueRegistry.registerVenue(
            address(marketMatchingEngine),
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            false,
            address(stable),
            0,
            0,
            0,
            MARKET_POLICY_URI
        );

        VM.label(address(stable), "settlement-token");
        VM.label(address(auxiliaryToken), "auxiliary-token");
        VM.label(address(token), "steam-revenue-token");
        VM.label(address(pool), "primary-issuance-pool");
        VM.label(address(distributor), "revenue-distributor");
        VM.label(address(vault), "buyback-vault");
        VM.label(address(venueRegistry), "transfer-venue-registry");
        VM.label(address(secondaryVenue), "secondary-trading-venue");
        VM.label(address(marketOrderBook), "signed-order-book");
        VM.label(address(marketRiskControls), "market-risk-controls");
        VM.label(address(marketSettlementRouter), "market-settlement-router");
        VM.label(address(marketMatchingEngine), "matching-engine");
        VM.label(address(emergencyController), "system-emergency-controller");
        VM.label(address(analytics), "analytics");

        token.proposeRevenueDistributor(address(distributor));
        distributor.acceptTokenBinding();

        VM.prank(TREASURY);
        token.releaseTreasuryInventory(address(pool), SALE_INVENTORY, "Initial primary sale tranche");

        stable.mint(INVESTOR, 500_000 * 1e6);
        stable.mint(INVESTOR_TWO, 500_000 * 1e6);
        stable.mint(OPERATOR, 500_000 * 1e6);

        auxiliaryToken.mint(address(token), 500 * 1e18);
        auxiliaryToken.mint(address(pool), 500 * 1e18);
        auxiliaryToken.mint(address(distributor), 500 * 1e18);
        auxiliaryToken.mint(address(vault), 500 * 1e18);
    }

    function _purchase(address buyer, uint256 paymentAmount) internal returns (uint256 tokenAmount) {
        VM.startPrank(buyer);
        stable.approve(address(pool), paymentAmount);
        tokenAmount = pool.purchase(paymentAmount, buyer);
        VM.stopPrank();
    }

    function _purchaseExact(address buyer, uint256 tokenAmount) internal returns (uint256 paymentAmount) {
        uint256 quotedPayment = pool.quotePayment(tokenAmount);
        VM.startPrank(buyer);
        stable.approve(address(pool), quotedPayment);
        paymentAmount = pool.purchaseExactTokens(tokenAmount, buyer);
        VM.stopPrank();
    }

    function _depositRevenueFromOwner(uint256 amount, string memory periodLabel, string memory memo_, bytes32 reportHash)
        internal
    {
        stable.approve(address(distributor), amount);
        distributor.depositRevenue(amount, periodLabel, memo_, REPORT_URI, reportHash);
    }

    function _depositRevenueFromOperator(
        uint256 amount,
        string memory periodLabel,
        string memory memo_,
        bytes32 reportHash
    ) internal {
        VM.startPrank(OPERATOR);
        stable.approve(address(distributor), amount);
        distributor.depositRevenue(amount, periodLabel, memo_, REPORT_URI, reportHash);
        VM.stopPrank();
    }

    function _depositGrossRevenue(uint256 amount, string memory periodLabel, string memory memo_, bytes32 reportHash)
        internal
        returns (uint256 holderAmount, uint256 residualAmount)
    {
        stable.approve(address(distributor), amount);
        return distributor.depositGrossRevenue(amount, periodLabel, memo_, REPORT_URI, reportHash);
    }

    function _createSecondaryListing(
        address seller,
        uint256 tokenAmount,
        uint256 unitPrice,
        uint256 expiry,
        address proceedsRecipient
    ) internal returns (uint256 listingId) {
        VM.startPrank(seller);
        token.approve(address(secondaryVenue), tokenAmount);
        listingId = secondaryVenue.createListing(tokenAmount, unitPrice, expiry, proceedsRecipient);
        VM.stopPrank();
    }

    function _purchaseFromSecondaryVenue(
        address buyer,
        uint256 listingId,
        uint256 tokenAmount,
        address recipient
    ) internal returns (uint256 settlementAmount) {
        uint256 quoted = secondaryVenue.quotePurchase(listingId, tokenAmount);
        VM.startPrank(buyer);
        stable.approve(address(secondaryVenue), quoted);
        settlementAmount = secondaryVenue.purchase(listingId, tokenAmount, recipient);
        VM.stopPrank();
    }

    function _fundBuybackReserve(uint256 amount) internal {
        stable.approve(address(vault), amount);
        vault.fundBuybackReserve(amount);
    }

    function _configureTimedDistributorGovernance(uint256 newDelay) internal {
        distributor.setGovernanceDelay(newDelay);
    }

    function _configureTimedBuybackGovernance(uint256 newDelay) internal {
        vault.setGovernanceDelay(newDelay);
    }

    function _configureTimedTokenGovernance(uint256 newDelay) internal {
        token.setGovernanceDelay(newDelay);
    }

    function _queueAndExecuteTreasuryUpdate(address newTreasury) internal {
        token.setTreasury(newTreasury);
        VM.warp(block.timestamp + token.governanceDelay());
        token.executeTreasuryUpdate();
    }

    function _queueAndExecuteHolderRevenueShareUpdate(uint256 newShareBps) internal {
        distributor.setHolderRevenueShareBps(newShareBps);
        VM.warp(block.timestamp + distributor.governanceDelay());
        distributor.executeHolderRevenueShareBpsUpdate();
    }

    function _queueAndExecuteResidualRevenueRecipientUpdate(address newRecipient) internal {
        distributor.setResidualRevenueRecipient(newRecipient);
        VM.warp(block.timestamp + distributor.governanceDelay());
        distributor.executeResidualRevenueRecipientUpdate();
    }

    function _queueAndExecuteBuybackPriceUpdate(uint256 newPricePerToken) internal {
        vault.setBuybackPricePerToken(newPricePerToken);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackPricePerTokenUpdate();
    }

    function _queueAndExecuteMinimumBuybackNoticePeriodUpdate(uint256 newNoticePeriod) internal {
        vault.setMinimumBuybackNoticePeriod(newNoticePeriod);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeMinimumBuybackNoticePeriodUpdate();
    }

    function _queueAndExecuteBuybackWindowUpdate(uint256 newWindowStart, uint256 newWindowEnd) internal {
        vault.setBuybackWindow(newWindowStart, newWindowEnd);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackWindowUpdate();
    }

    function _queueAndExecuteBuybackReserveWithdrawal(address recipient, uint256 amount) internal {
        vault.withdrawBuybackReserve(recipient, amount);
        VM.warp(block.timestamp + vault.governanceDelay());
        vault.executeBuybackReserveWithdrawal();
    }

    function _simulateDistributorOutflow(uint256 amount) internal {
        VM.prank(address(distributor));
        assertTrue(stable.transfer(EXTERNAL_RECIPIENT, amount), "simulated distributor outflow failed");
    }

    function _simulateVaultOutflow(uint256 amount) internal {
        VM.prank(address(vault));
        assertTrue(stable.transfer(EXTERNAL_RECIPIENT, amount), "simulated vault outflow failed");
    }
}
