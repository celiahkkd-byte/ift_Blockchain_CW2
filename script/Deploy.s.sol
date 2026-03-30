// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {PrimaryIssuancePool} from "../contracts/PrimaryIssuancePool.sol";
import {SteamRevenueToken} from "../contracts/SteamRevenueToken.sol";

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
        uint256 tokenInitialSupply;
        uint256 saleInventory;
        uint256 tokenPrice;
        string assetReference;
        string contractUri;
        string assetDocumentUri;
        string policyUri;
    }

    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    event DeploymentSummary(
        address settlementToken, address steamRevenueToken, address primaryIssuancePool, address deployer
    );

    function run() external returns (address settlementToken, SteamRevenueToken token, PrimaryIssuancePool pool) {
        uint256 privateKey = VM.envUint("PRIVATE_KEY");
        address deployer = VM.addr(privateKey);
        DeploymentConfig memory config = _loadConfig();
        settlementToken = config.settlementTokenAddress;

        VM.startBroadcast(privateKey);

        token = new SteamRevenueToken(
            deployer,
            config.treasuryAddress,
            settlementToken,
            config.tokenInitialSupply,
            config.assetReference,
            config.contractUri,
            config.assetDocumentUri,
            config.policyUri
        );

        pool = new PrimaryIssuancePool(
            deployer, address(token), settlementToken, config.proceedsRecipient, config.tokenPrice
        );

        require(token.transfer(address(pool), config.saleInventory), "inventory transfer failed");

        VM.stopBroadcast();

        emit DeploymentSummary(settlementToken, address(token), address(pool), deployer);
    }

    function _loadConfig() internal returns (DeploymentConfig memory config) {
        config.settlementTokenAddress = VM.envAddress("SETTLEMENT_TOKEN_ADDRESS");
        config.treasuryAddress = VM.envAddress("TREASURY_ADDRESS");
        config.proceedsRecipient = VM.envAddress("PROCEEDS_RECIPIENT");
        config.tokenInitialSupply = VM.envUint("TOKEN_INITIAL_SUPPLY");
        config.saleInventory = VM.envUint("SALE_INVENTORY");
        config.tokenPrice = VM.envUint("TOKEN_PRICE");
        config.assetReference = VM.envString("ASSET_REFERENCE");
        config.contractUri = VM.envString("CONTRACT_URI");
        config.assetDocumentUri = VM.envString("ASSET_DOCUMENT_URI");
        config.policyUri = VM.envString("POLICY_URI");

        require(config.settlementTokenAddress != address(0), "settlement token=0");
        require(config.treasuryAddress != address(0), "treasury=0");
        require(config.proceedsRecipient != address(0), "proceeds recipient=0");
        require(config.saleInventory <= config.tokenInitialSupply, "sale inventory too large");
    }
}
