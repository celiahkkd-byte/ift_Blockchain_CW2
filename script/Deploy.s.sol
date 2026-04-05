// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../contracts/BuybackVault.sol";
import {MarketRiskControls} from "../contracts/MarketRiskControls.sol";
import {MatchingEngine} from "../contracts/MatchingEngine.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {SecondaryTradingVenue} from "../contracts/SecondaryTradingVenue.sol";
import {SettlementRouter} from "../contracts/SettlementRouter.sol";
import {SignedOrderBook} from "../contracts/SignedOrderBook.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";
import {SystemEmergencyController} from "../contracts/SystemEmergencyController.sol";
import {TransferVenueRegistry} from "../contracts/TransferVenueRegistry.sol";
import {SteamRevenueAnalytics} from "../contracts/analytics/SteamRevenueAnalytics.sol";

interface Vm {
    function envAddress(string calldata name) external returns (address);
    function envUint(string calldata name) external returns (uint256);
    function envString(string calldata name) external returns (string memory);
    function addr(uint256 privateKey) external returns (address keyAddr);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

contract Deploy {
    struct DeploymentConfig {
        address settlementTokenAddress;
        address treasuryAddress;
        address proceedsRecipient;
        address revenueOperator;
        address residualRevenueRecipient;
        uint256 tokenInitialSupply;
        uint256 saleInventory;
        uint256 tokenPrice;
        string assetReference;
        string contractUri;
        string assetDocumentUri;
        string policyUri;
        string transferVenuePolicyUri;
        string marketPolicyUri;
        address matchingEngineFeeRecipient;
        uint256 matchingEngineMakerFeeBps;
        uint256 matchingEngineTakerFeeBps;
        uint256 requiredClaimReserveFloor;
        uint256 requiredBuybackReserveFloor;
        uint256 minimumClaimReserveCoverageBps;
        uint256 minimumBuybackReserveCoverageBps;
        uint256 maxReportingDefaults;
        uint256 distressCurePeriod;
    }

    struct DeploymentAddresses {
        address tokenAddress;
        address poolAddress;
        address distributorAddress;
        address vaultAddress;
        address venueRegistryAddress;
        address secondaryVenueAddress;
        address emergencyControllerAddress;
        address analyticsAddress;
        address signedOrderBookAddress;
        address marketRiskControlsAddress;
        address settlementRouterAddress;
        address matchingEngineAddress;
    }

    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    DeploymentConfig private deploymentConfig;

    event DeploymentSummaryCore(
        address settlementToken,
        address steamRevenueToken,
        address primaryIssuancePool,
        address revenueDistributor,
        address deployer
    );
    event DeploymentSummaryAux(
        address buybackVault,
        address transferVenueRegistry,
        address secondaryTradingVenue,
        address systemEmergencyController,
        address analytics,
        address deployer
    );
    event DeploymentSummaryMarket(
        address signedOrderBook,
        address marketRiskControls,
        address settlementRouter,
        address matchingEngine,
        address deployer
    );

    function run() external {
        uint256 privateKey = VM.envUint("PRIVATE_KEY");
        address deployer = VM.addr(privateKey);
        _loadConfig();
        DeploymentAddresses memory deployed;

        VM.startBroadcast(privateKey);
        deployed = _deployAndConfigureSystem(deployer);

        VM.stopBroadcast();

        emit DeploymentSummaryCore(
            deploymentConfig.settlementTokenAddress,
            deployed.tokenAddress,
            deployed.poolAddress,
            deployed.distributorAddress,
            deployer
        );
        emit DeploymentSummaryAux(
            deployed.vaultAddress,
            deployed.venueRegistryAddress,
            deployed.secondaryVenueAddress,
            deployed.emergencyControllerAddress,
            deployed.analyticsAddress,
            deployer
        );
        emit DeploymentSummaryMarket(
            deployed.signedOrderBookAddress,
            deployed.marketRiskControlsAddress,
            deployed.settlementRouterAddress,
            deployed.matchingEngineAddress,
            deployer
        );
    }

    function _loadConfig() internal {
        deploymentConfig.settlementTokenAddress = VM.envAddress("SETTLEMENT_TOKEN_ADDRESS");
        deploymentConfig.treasuryAddress = VM.envAddress("TREASURY_ADDRESS");
        deploymentConfig.proceedsRecipient = VM.envAddress("PROCEEDS_RECIPIENT");
        deploymentConfig.revenueOperator = VM.envAddress("REVENUE_OPERATOR");
        deploymentConfig.residualRevenueRecipient = VM.envAddress("RESIDUAL_REVENUE_RECIPIENT");
        deploymentConfig.tokenInitialSupply = VM.envUint("TOKEN_INITIAL_SUPPLY");
        deploymentConfig.saleInventory = VM.envUint("SALE_INVENTORY");
        deploymentConfig.tokenPrice = VM.envUint("TOKEN_PRICE");
        deploymentConfig.assetReference = VM.envString("ASSET_REFERENCE");
        deploymentConfig.contractUri = VM.envString("CONTRACT_URI");
        deploymentConfig.assetDocumentUri = VM.envString("ASSET_DOCUMENT_URI");
        deploymentConfig.policyUri = VM.envString("POLICY_URI");
        deploymentConfig.transferVenuePolicyUri = VM.envString("TRANSFER_VENUE_POLICY_URI");
        deploymentConfig.marketPolicyUri = VM.envString("MARKET_POLICY_URI");
        deploymentConfig.matchingEngineFeeRecipient = VM.envAddress("MATCHING_ENGINE_FEE_RECIPIENT");
        deploymentConfig.matchingEngineMakerFeeBps = VM.envUint("MATCHING_ENGINE_MAKER_FEE_BPS");
        deploymentConfig.matchingEngineTakerFeeBps = VM.envUint("MATCHING_ENGINE_TAKER_FEE_BPS");
        deploymentConfig.requiredClaimReserveFloor = VM.envUint("REQUIRED_CLAIM_RESERVE_FLOOR");
        deploymentConfig.requiredBuybackReserveFloor = VM.envUint("REQUIRED_BUYBACK_RESERVE_FLOOR");
        deploymentConfig.minimumClaimReserveCoverageBps = VM.envUint("MIN_CLAIM_RESERVE_COVERAGE_BPS");
        deploymentConfig.minimumBuybackReserveCoverageBps = VM.envUint("MIN_BUYBACK_RESERVE_COVERAGE_BPS");
        deploymentConfig.maxReportingDefaults = VM.envUint("MAX_REPORTING_DEFAULTS");
        deploymentConfig.distressCurePeriod = VM.envUint("DISTRESS_CURE_PERIOD");

        require(deploymentConfig.settlementTokenAddress != address(0), "settlement token=0");
        require(deploymentConfig.treasuryAddress != address(0), "treasury=0");
        require(deploymentConfig.proceedsRecipient != address(0), "proceeds recipient=0");
        require(deploymentConfig.revenueOperator != address(0), "revenue operator=0");
        require(deploymentConfig.residualRevenueRecipient != address(0), "residual recipient=0");
        require(deploymentConfig.matchingEngineFeeRecipient != address(0), "fee recipient=0");
        require(deploymentConfig.tokenInitialSupply != 0, "token supply=0");
        require(deploymentConfig.saleInventory <= deploymentConfig.tokenInitialSupply, "sale inventory too large");
        require(deploymentConfig.tokenPrice != 0, "token price=0");
        require(bytes(deploymentConfig.assetReference).length != 0, "asset reference empty");
        require(bytes(deploymentConfig.contractUri).length != 0, "contract uri empty");
        require(bytes(deploymentConfig.assetDocumentUri).length != 0, "asset document uri empty");
        require(bytes(deploymentConfig.policyUri).length != 0, "policy uri empty");
        require(bytes(deploymentConfig.transferVenuePolicyUri).length != 0, "transfer venue policy uri empty");
        require(bytes(deploymentConfig.marketPolicyUri).length != 0, "market policy uri empty");
        require(deploymentConfig.minimumClaimReserveCoverageBps <= 10_000, "claim coverage too high");
        require(deploymentConfig.minimumBuybackReserveCoverageBps <= 10_000, "buyback coverage too high");
        require(deploymentConfig.distressCurePeriod > 0, "cure period=0");
        if (
            deploymentConfig.matchingEngineMakerFeeBps > 0 || deploymentConfig.matchingEngineTakerFeeBps > 0
        ) {
            require(deploymentConfig.matchingEngineFeeRecipient != address(0), "fee recipient=0");
        }
    }

    function _deployAndConfigureSystem(address deployer) internal returns (DeploymentAddresses memory deployed) {
        deployed.tokenAddress = address(_deployToken(deployer));
        deployed.poolAddress = address(
            _deployPool(deployer, deployed.tokenAddress, deploymentConfig.settlementTokenAddress)
        );
        deployed.distributorAddress = address(
            _deployDistributor(
                deployer, deployed.tokenAddress, deployed.poolAddress, deploymentConfig.settlementTokenAddress
            )
        );
        deployed.vaultAddress = address(
            _deployBuybackVault(deployer, deployed.tokenAddress, deploymentConfig.settlementTokenAddress)
        );
        deployed.venueRegistryAddress = address(
            _deployVenueRegistry(
                deployer,
                deployed.tokenAddress,
                deployed.distributorAddress,
                deployed.vaultAddress,
                deploymentConfig.settlementTokenAddress
            )
        );
        deployed.secondaryVenueAddress = address(
            _deploySecondaryVenue(deployer, deployed.tokenAddress, deploymentConfig.settlementTokenAddress)
        );
        deployed.emergencyControllerAddress = address(
            _deployEmergencyController(
                deployer,
                deployed.tokenAddress,
                deployed.poolAddress,
                deployed.distributorAddress,
                deployed.vaultAddress,
                deployed.secondaryVenueAddress
            )
        );
        deployed.signedOrderBookAddress = address(_deploySignedOrderBook(deployer));
        deployed.marketRiskControlsAddress = address(
            _deployMarketRiskControls(deployer, deploymentConfig.settlementTokenAddress)
        );
        deployed.settlementRouterAddress = address(_deploySettlementRouter(deployer));
        deployed.matchingEngineAddress = address(
            _deployMatchingEngine(
                deployer,
                deployed.signedOrderBookAddress,
                deployed.settlementRouterAddress,
                deployed.marketRiskControlsAddress
            )
        );
        deployed.analyticsAddress = address(
            _deployAnalytics(
                deployed.tokenAddress, deployed.poolAddress, deployed.distributorAddress, deployed.vaultAddress
            )
        );

        _configureTransferVenues(
            SteamRevenueToken(deployed.tokenAddress),
            RevenueDistributor(deployed.distributorAddress),
            TransferVenueRegistry(deployed.venueRegistryAddress),
            SecondaryTradingVenue(deployed.secondaryVenueAddress),
            MatchingEngine(deployed.matchingEngineAddress),
            deploymentConfig.settlementTokenAddress,
            deploymentConfig.transferVenuePolicyUri,
            deploymentConfig.marketPolicyUri
        );
        _configureSignedOrderStack(
            SignedOrderBook(deployed.signedOrderBookAddress),
            MarketRiskControls(deployed.marketRiskControlsAddress),
            SettlementRouter(deployed.settlementRouterAddress),
            MatchingEngine(deployed.matchingEngineAddress)
        );
        _configureEmergencyController(
            SteamRevenueToken(deployed.tokenAddress),
            PrimaryIssuancePool(deployed.poolAddress),
            RevenueDistributor(deployed.distributorAddress),
            BuybackVault(deployed.vaultAddress),
            SecondaryTradingVenue(deployed.secondaryVenueAddress),
            MarketRiskControls(deployed.marketRiskControlsAddress),
            MatchingEngine(deployed.matchingEngineAddress),
            deployed.emergencyControllerAddress
        );

        if (deploymentConfig.saleInventory > 0 && deploymentConfig.treasuryAddress == deployer) {
            SteamRevenueToken(deployed.tokenAddress).releaseTreasuryInventory(
                deployed.poolAddress, deploymentConfig.saleInventory, "Initial primary sale tranche"
            );
        }
    }

    function _deployToken(address deployer) internal returns (SteamRevenueToken token) {
        token = new SteamRevenueToken(
            deployer,
            deploymentConfig.treasuryAddress,
            deploymentConfig.tokenInitialSupply,
            deploymentConfig.assetReference,
            deploymentConfig.contractUri,
            deploymentConfig.assetDocumentUri,
            deploymentConfig.policyUri
        );
    }

    function _deployPool(address deployer, address tokenAddress, address settlementToken)
        internal
        returns (PrimaryIssuancePool pool)
    {
        pool = new PrimaryIssuancePool(
            deployer, tokenAddress, settlementToken, deploymentConfig.proceedsRecipient, deploymentConfig.tokenPrice
        );
    }

    function _deployDistributor(
        address deployer,
        address tokenAddress,
        address poolAddress,
        address settlementToken
    ) internal returns (RevenueDistributor distributor) {
        distributor = new RevenueDistributor(
            deployer,
            tokenAddress,
            poolAddress,
            settlementToken,
            deploymentConfig.revenueOperator,
            deploymentConfig.residualRevenueRecipient
        );
    }

    function _deployBuybackVault(address deployer, address tokenAddress, address settlementToken)
        internal
        returns (BuybackVault vault)
    {
        vault = new BuybackVault(deployer, tokenAddress, settlementToken);
    }

    function _deployVenueRegistry(
        address deployer,
        address tokenAddress,
        address distributorAddress,
        address vaultAddress,
        address settlementToken
    ) internal returns (TransferVenueRegistry venueRegistry) {
        venueRegistry = new TransferVenueRegistry(
            deployer,
            tokenAddress,
            distributorAddress,
            vaultAddress,
            settlementToken,
            deploymentConfig.transferVenuePolicyUri
        );
    }

    function _deploySecondaryVenue(address deployer, address tokenAddress, address settlementToken)
        internal
        returns (SecondaryTradingVenue secondaryVenue)
    {
        secondaryVenue = new SecondaryTradingVenue(deployer, tokenAddress, settlementToken);
    }

    function _deploySignedOrderBook(address deployer) internal returns (SignedOrderBook orderBook) {
        orderBook = new SignedOrderBook(deployer);
    }

    function _deployMarketRiskControls(address deployer, address settlementToken)
        internal
        returns (MarketRiskControls riskControls)
    {
        riskControls = new MarketRiskControls(deployer, settlementToken, deploymentConfig.marketPolicyUri);
    }

    function _deploySettlementRouter(address deployer) internal returns (SettlementRouter settlementRouter) {
        settlementRouter = new SettlementRouter(deployer);
    }

    function _deployMatchingEngine(
        address deployer,
        address orderBookAddress,
        address settlementRouterAddress,
        address riskControlsAddress
    ) internal returns (MatchingEngine matchingEngine) {
        matchingEngine = new MatchingEngine(
            deployer,
            orderBookAddress,
            settlementRouterAddress,
            riskControlsAddress,
            deploymentConfig.matchingEngineFeeRecipient
        );
    }

    function _deployEmergencyController(
        address deployer,
        address tokenAddress,
        address poolAddress,
        address distributorAddress,
        address vaultAddress,
        address secondaryVenueAddress
    ) internal returns (SystemEmergencyController emergencyController) {
        emergencyController = new SystemEmergencyController(
            deployer,
            tokenAddress,
            poolAddress,
            distributorAddress,
            vaultAddress,
            secondaryVenueAddress
        );
    }

    function _deployAnalytics(
        address tokenAddress,
        address poolAddress,
        address distributorAddress,
        address vaultAddress
    ) internal returns (SteamRevenueAnalytics analytics) {
        analytics = new SteamRevenueAnalytics(tokenAddress, poolAddress, distributorAddress, vaultAddress);
    }

    function _configureTransferVenues(
        SteamRevenueToken token,
        RevenueDistributor distributor,
        TransferVenueRegistry venueRegistry,
        SecondaryTradingVenue secondaryVenue,
        MatchingEngine matchingEngine,
        address settlementToken,
        string memory secondaryVenuePolicyUri,
        string memory matchingEnginePolicyUri
    ) internal {
        token.proposeRevenueDistributor(address(distributor));
        distributor.acceptTokenBinding();
        distributor.setVenueRegistryAdmin(address(venueRegistry));
        venueRegistry.registerVenue(
            address(secondaryVenue),
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            true,
            settlementToken,
            0,
            0,
            0,
            secondaryVenuePolicyUri
        );
        venueRegistry.registerVenue(
            address(matchingEngine),
            TransferVenueRegistry.VenueKind.ORDERBOOK,
            true,
            false,
            settlementToken,
            0,
            0,
            0,
            matchingEnginePolicyUri
        );
    }

    function _configureSignedOrderStack(
        SignedOrderBook orderBook,
        MarketRiskControls riskControls,
        SettlementRouter settlementRouter,
        MatchingEngine matchingEngine
    ) internal {
        orderBook.setMatchingEngine(address(matchingEngine));
        settlementRouter.setMatchingEngine(address(matchingEngine));
        riskControls.setSettlementAssetAllowed(deploymentConfig.settlementTokenAddress, true);
        matchingEngine.setFeeModel(
            deploymentConfig.matchingEngineMakerFeeBps, deploymentConfig.matchingEngineTakerFeeBps
        );
    }

    function _configureEmergencyController(
        SteamRevenueToken token,
        PrimaryIssuancePool pool,
        RevenueDistributor distributor,
        BuybackVault vault,
        SecondaryTradingVenue secondaryVenue,
        MarketRiskControls riskControls,
        MatchingEngine matchingEngine,
        address emergencyControllerAddress
    ) internal {
        token.setPauseGuardian(emergencyControllerAddress);
        pool.setEmergencyGuardian(emergencyControllerAddress);
        distributor.setEmergencyGuardian(emergencyControllerAddress);
        vault.setEmergencyGuardian(emergencyControllerAddress);
        secondaryVenue.setEmergencyGuardian(emergencyControllerAddress);
        riskControls.setEmergencyGuardian(emergencyControllerAddress);
        matchingEngine.setEmergencyGuardian(emergencyControllerAddress);
        token.setLifecycleController(emergencyControllerAddress);
        pool.setLifecycleController(emergencyControllerAddress);
        distributor.setLifecycleController(emergencyControllerAddress);
        vault.setLifecycleController(emergencyControllerAddress);
        secondaryVenue.setLifecycleController(emergencyControllerAddress);
        riskControls.setLifecycleController(emergencyControllerAddress);
        matchingEngine.setLifecycleController(emergencyControllerAddress);
        SystemEmergencyController(emergencyControllerAddress).setAdvancedMarketStack(
            address(matchingEngine), address(riskControls)
        );
        SystemEmergencyController(emergencyControllerAddress).setReserveObligations(
            deploymentConfig.requiredClaimReserveFloor, deploymentConfig.requiredBuybackReserveFloor
        );
        SystemEmergencyController(emergencyControllerAddress).setDistressThresholds(
            deploymentConfig.minimumClaimReserveCoverageBps,
            deploymentConfig.minimumBuybackReserveCoverageBps,
            deploymentConfig.maxReportingDefaults,
            deploymentConfig.distressCurePeriod
        );
    }
}
