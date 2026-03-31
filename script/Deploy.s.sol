// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BuybackVault} from "../contracts/BuybackVault.sol";
import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {RevenueDistributor} from "../contracts/RevenueDistributor.sol";
import {SecondaryMarketManager} from "../contracts/SecondaryMarketManager.sol";
import {SecondaryTradingVenue} from "../contracts/SecondaryTradingVenue.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";
import {SystemEmergencyController} from "../contracts/SystemEmergencyController.sol";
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
        string marketAccessUri;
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
        address secondaryMarketManager,
        address secondaryTradingVenue,
        address systemEmergencyController,
        address analytics,
        address deployer
    );

    function run() external {
        uint256 privateKey = VM.envUint("PRIVATE_KEY");
        address deployer = VM.addr(privateKey);
        _loadConfig();
        address settlementToken = deploymentConfig.settlementTokenAddress;
        address tokenAddress;
        address poolAddress;
        address distributorAddress;
        address vaultAddress;
        address marketManagerAddress;
        address secondaryVenueAddress;
        address emergencyControllerAddress;
        address analyticsAddress;

        VM.startBroadcast(privateKey);

        {
            tokenAddress = address(_deployToken(deployer));
            poolAddress = address(_deployPool(deployer, tokenAddress, settlementToken));
            distributorAddress = address(_deployDistributor(deployer, tokenAddress, poolAddress, settlementToken));
            vaultAddress = address(_deployBuybackVault(deployer, tokenAddress, settlementToken));
            marketManagerAddress =
                address(_deployMarketManager(deployer, tokenAddress, distributorAddress, vaultAddress, settlementToken));
            secondaryVenueAddress = address(_deploySecondaryVenue(deployer, tokenAddress, settlementToken));
            emergencyControllerAddress =
                address(_deployEmergencyController(deployer, tokenAddress, poolAddress, distributorAddress, vaultAddress, secondaryVenueAddress));
            analyticsAddress = address(_deployAnalytics(tokenAddress, poolAddress, distributorAddress, vaultAddress));

            _configureSecondaryMarket(
                SteamRevenueToken(tokenAddress),
                RevenueDistributor(distributorAddress),
                SecondaryMarketManager(marketManagerAddress),
                SecondaryTradingVenue(secondaryVenueAddress),
                settlementToken
            );
            _configureEmergencyController(
                SteamRevenueToken(tokenAddress),
                PrimaryIssuancePool(poolAddress),
                RevenueDistributor(distributorAddress),
                BuybackVault(vaultAddress),
                SecondaryTradingVenue(secondaryVenueAddress),
                emergencyControllerAddress
            );

            if (deploymentConfig.saleInventory > 0 && deploymentConfig.treasuryAddress == deployer) {
                SteamRevenueToken(tokenAddress).releaseTreasuryInventory(
                    poolAddress, deploymentConfig.saleInventory, "Initial primary sale tranche"
                );
            }
        }

        VM.stopBroadcast();

        emit DeploymentSummaryCore(settlementToken, tokenAddress, poolAddress, distributorAddress, deployer);
        emit DeploymentSummaryAux(
            vaultAddress,
            marketManagerAddress,
            secondaryVenueAddress,
            emergencyControllerAddress,
            analyticsAddress,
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
        deploymentConfig.marketAccessUri = VM.envString("MARKET_ACCESS_URI");

        require(deploymentConfig.settlementTokenAddress != address(0), "settlement token=0");
        require(deploymentConfig.treasuryAddress != address(0), "treasury=0");
        require(deploymentConfig.proceedsRecipient != address(0), "proceeds recipient=0");
        require(deploymentConfig.residualRevenueRecipient != address(0), "residual recipient=0");
        require(deploymentConfig.saleInventory <= deploymentConfig.tokenInitialSupply, "sale inventory too large");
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

    function _deployMarketManager(
        address deployer,
        address tokenAddress,
        address distributorAddress,
        address vaultAddress,
        address settlementToken
    ) internal returns (SecondaryMarketManager marketManager) {
        marketManager = new SecondaryMarketManager(
            deployer,
            tokenAddress,
            distributorAddress,
            vaultAddress,
            settlementToken,
            deploymentConfig.marketAccessUri
        );
    }

    function _deploySecondaryVenue(address deployer, address tokenAddress, address settlementToken)
        internal
        returns (SecondaryTradingVenue secondaryVenue)
    {
        secondaryVenue = new SecondaryTradingVenue(deployer, tokenAddress, settlementToken);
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

    function _configureSecondaryMarket(
        SteamRevenueToken token,
        RevenueDistributor distributor,
        SecondaryMarketManager marketManager,
        SecondaryTradingVenue secondaryVenue,
        address settlementToken
    ) internal {
        token.proposeRevenueDistributor(address(distributor));
        distributor.acceptTokenBinding();
        distributor.setSecondaryMarketAdmin(address(marketManager));
        marketManager.configureVenue(
            address(secondaryVenue),
            SecondaryMarketManager.VenueKind.ORDERBOOK,
            true,
            true,
            settlementToken,
            0,
            0,
            0
        );
    }

    function _configureEmergencyController(
        SteamRevenueToken token,
        PrimaryIssuancePool pool,
        RevenueDistributor distributor,
        BuybackVault vault,
        SecondaryTradingVenue secondaryVenue,
        address emergencyControllerAddress
    ) internal {
        token.setPauseGuardian(emergencyControllerAddress);
        pool.setEmergencyGuardian(emergencyControllerAddress);
        distributor.setEmergencyGuardian(emergencyControllerAddress);
        vault.setEmergencyGuardian(emergencyControllerAddress);
        secondaryVenue.setEmergencyGuardian(emergencyControllerAddress);
    }
}
