// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../contracts/BuybackVault.sol";
import {CoreTimelock} from "../contracts/CoreTimelock.sol";
import {MarketRiskControls} from "../contracts/MarketRiskControls.sol";
import {MatchingEngine} from "../contracts/MatchingEngine.sol";
import {MigrationCoordinator} from "../contracts/MigrationCoordinator.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {RoleManager} from "../contracts/RoleManager.sol";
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

contract DeployGovernedSystem {
    uint256 internal constant MINIMUM_TIMELOCK_DELAY = 1 hours;

    struct GovernanceConfig {
        address timelockOwner;
        uint256 timelockDelay;
        address timelockProposer;
        address timelockExecutor;
        address timelockCanceller;
    }

    struct DeploymentConfig {
        address settlementTokenAddress;
        address treasuryAddress;
        address proceedsRecipient;
        address revenueOperator;
        address residualRevenueRecipient;
        uint256 tokenInitialSupply;
        uint256 tokenPrice;
        string assetReference;
        string contractUri;
        string assetDocumentUri;
        string policyUri;
        string transferVenuePolicyUri;
        string marketPolicyUri;
        address matchingEngineFeeRecipient;
    }

    struct DeploymentAddresses {
        address timelockAddress;
        address roleManagerAddress;
        address migrationCoordinatorAddress;
        address tokenAddress;
        address poolAddress;
        address distributorAddress;
        address vaultAddress;
        address venueRegistryAddress;
        address secondaryVenueAddress;
        address emergencyControllerAddress;
        address signedOrderBookAddress;
        address marketRiskControlsAddress;
        address settlementRouterAddress;
        address matchingEngineAddress;
        address analyticsAddress;
    }

    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    GovernanceConfig private governanceConfig;
    DeploymentConfig private deploymentConfig;

    event GovernedGovernanceLayerDeployed(
        address timelock,
        address roleManager,
        address migrationCoordinator,
        address deployer
    );
    event GovernedModulesDeployed(
        address token,
        address pool,
        address distributor,
        address vault,
        address venueRegistry,
        address secondaryVenue,
        address emergencyController,
        address signedOrderBook,
        address marketRiskControls,
        address settlementRouter,
        address matchingEngine,
        address analytics,
        address deployer
    );

    function run() external {
        uint256 privateKey = VM.envUint("PRIVATE_KEY");
        address deployer = VM.addr(privateKey);
        _loadGovernanceConfig();
        _loadDeploymentConfig();

        VM.startBroadcast(privateKey);
        DeploymentAddresses memory deployed = _deployGovernedSystem();
        VM.stopBroadcast();

        emit GovernedGovernanceLayerDeployed(
            deployed.timelockAddress, deployed.roleManagerAddress, deployed.migrationCoordinatorAddress, deployer
        );
        emit GovernedModulesDeployed(
            deployed.tokenAddress,
            deployed.poolAddress,
            deployed.distributorAddress,
            deployed.vaultAddress,
            deployed.venueRegistryAddress,
            deployed.secondaryVenueAddress,
            deployed.emergencyControllerAddress,
            deployed.signedOrderBookAddress,
            deployed.marketRiskControlsAddress,
            deployed.settlementRouterAddress,
            deployed.matchingEngineAddress,
            deployed.analyticsAddress,
            deployer
        );
    }

    function _loadGovernanceConfig() internal {
        governanceConfig.timelockOwner = VM.envAddress("TIMELOCK_OWNER");
        governanceConfig.timelockDelay = VM.envUint("TIMELOCK_DELAY");
        governanceConfig.timelockProposer = VM.envAddress("TIMELOCK_PROPOSER");
        governanceConfig.timelockExecutor = VM.envAddress("TIMELOCK_EXECUTOR");
        governanceConfig.timelockCanceller = VM.envAddress("TIMELOCK_CANCELLER");

        require(governanceConfig.timelockOwner != address(0), "timelock owner=0");
        require(governanceConfig.timelockOwner.code.length > 0, "timelock owner must be contract");
        require(governanceConfig.timelockDelay >= MINIMUM_TIMELOCK_DELAY, "timelock delay too short");
        require(governanceConfig.timelockProposer != address(0), "timelock proposer=0");
        require(governanceConfig.timelockExecutor != address(0), "timelock executor=0");
        require(governanceConfig.timelockCanceller != address(0), "timelock canceller=0");
    }

    function _loadDeploymentConfig() internal {
        deploymentConfig.settlementTokenAddress = VM.envAddress("SETTLEMENT_TOKEN_ADDRESS");
        deploymentConfig.treasuryAddress = VM.envAddress("TREASURY_ADDRESS");
        deploymentConfig.proceedsRecipient = VM.envAddress("PROCEEDS_RECIPIENT");
        deploymentConfig.revenueOperator = VM.envAddress("REVENUE_OPERATOR");
        deploymentConfig.residualRevenueRecipient = VM.envAddress("RESIDUAL_REVENUE_RECIPIENT");
        deploymentConfig.tokenInitialSupply = VM.envUint("TOKEN_INITIAL_SUPPLY");
        deploymentConfig.tokenPrice = VM.envUint("TOKEN_PRICE");
        deploymentConfig.assetReference = VM.envString("ASSET_REFERENCE");
        deploymentConfig.contractUri = VM.envString("CONTRACT_URI");
        deploymentConfig.assetDocumentUri = VM.envString("ASSET_DOCUMENT_URI");
        deploymentConfig.policyUri = VM.envString("POLICY_URI");
        deploymentConfig.transferVenuePolicyUri = VM.envString("TRANSFER_VENUE_POLICY_URI");
        deploymentConfig.marketPolicyUri = VM.envString("MARKET_POLICY_URI");
        deploymentConfig.matchingEngineFeeRecipient = VM.envAddress("MATCHING_ENGINE_FEE_RECIPIENT");

        require(deploymentConfig.settlementTokenAddress != address(0), "settlement token=0");
        require(deploymentConfig.treasuryAddress != address(0), "treasury=0");
        require(deploymentConfig.proceedsRecipient != address(0), "proceeds recipient=0");
        require(deploymentConfig.revenueOperator != address(0), "revenue operator=0");
        require(deploymentConfig.residualRevenueRecipient != address(0), "residual recipient=0");
        require(deploymentConfig.matchingEngineFeeRecipient != address(0), "fee recipient=0");
        require(deploymentConfig.tokenInitialSupply != 0, "token supply=0");
        require(deploymentConfig.tokenPrice != 0, "token price=0");
        require(bytes(deploymentConfig.assetReference).length != 0, "asset reference empty");
        require(bytes(deploymentConfig.contractUri).length != 0, "contract uri empty");
        require(bytes(deploymentConfig.assetDocumentUri).length != 0, "asset document uri empty");
        require(bytes(deploymentConfig.policyUri).length != 0, "policy uri empty");
        require(bytes(deploymentConfig.transferVenuePolicyUri).length != 0, "transfer venue policy uri empty");
        require(bytes(deploymentConfig.marketPolicyUri).length != 0, "market policy uri empty");
    }

    function _deployGovernedSystem() internal returns (DeploymentAddresses memory deployed) {
        deployed.timelockAddress = address(
            new CoreTimelock(
                governanceConfig.timelockOwner,
                governanceConfig.timelockDelay,
                governanceConfig.timelockProposer,
                governanceConfig.timelockExecutor,
                governanceConfig.timelockCanceller
            )
        );
        deployed.roleManagerAddress = address(new RoleManager(deployed.timelockAddress));
        deployed.migrationCoordinatorAddress = address(new MigrationCoordinator(deployed.timelockAddress));

        deployed.tokenAddress = address(
            new SteamRevenueToken(
                deployed.timelockAddress,
                deploymentConfig.treasuryAddress,
                deploymentConfig.tokenInitialSupply,
                deploymentConfig.assetReference,
                deploymentConfig.contractUri,
                deploymentConfig.assetDocumentUri,
                deploymentConfig.policyUri
            )
        );
        deployed.poolAddress = address(
            new PrimaryIssuancePool(
                deployed.timelockAddress,
                deployed.tokenAddress,
                deploymentConfig.settlementTokenAddress,
                deploymentConfig.proceedsRecipient,
                deploymentConfig.tokenPrice
            )
        );
        deployed.distributorAddress = address(
            new RevenueDistributor(
                deployed.timelockAddress,
                deployed.tokenAddress,
                deployed.poolAddress,
                deploymentConfig.settlementTokenAddress,
                deploymentConfig.revenueOperator,
                deploymentConfig.residualRevenueRecipient
            )
        );
        deployed.vaultAddress = address(
            new BuybackVault(
                deployed.timelockAddress, deployed.tokenAddress, deploymentConfig.settlementTokenAddress
            )
        );
        deployed.venueRegistryAddress = address(
            new TransferVenueRegistry(
                deployed.timelockAddress,
                deployed.tokenAddress,
                deployed.distributorAddress,
                deployed.vaultAddress,
                deploymentConfig.settlementTokenAddress,
                deploymentConfig.transferVenuePolicyUri
            )
        );
        deployed.secondaryVenueAddress =
            address(new SecondaryTradingVenue(deployed.timelockAddress, deployed.tokenAddress, deploymentConfig.settlementTokenAddress));
        deployed.emergencyControllerAddress = address(
            new SystemEmergencyController(
                deployed.timelockAddress,
                deployed.tokenAddress,
                deployed.poolAddress,
                deployed.distributorAddress,
                deployed.vaultAddress,
                deployed.secondaryVenueAddress
            )
        );
        deployed.signedOrderBookAddress = address(new SignedOrderBook(deployed.timelockAddress));
        deployed.marketRiskControlsAddress = address(
            new MarketRiskControls(
                deployed.timelockAddress, deploymentConfig.settlementTokenAddress, deploymentConfig.marketPolicyUri
            )
        );
        deployed.settlementRouterAddress = address(new SettlementRouter(deployed.timelockAddress));
        deployed.matchingEngineAddress = address(
            new MatchingEngine(
                deployed.timelockAddress,
                deployed.signedOrderBookAddress,
                deployed.settlementRouterAddress,
                deployed.marketRiskControlsAddress,
                deploymentConfig.matchingEngineFeeRecipient
            )
        );
        deployed.analyticsAddress = address(
            new SteamRevenueAnalytics(
                deployed.tokenAddress, deployed.poolAddress, deployed.distributorAddress, deployed.vaultAddress
            )
        );
    }
}
