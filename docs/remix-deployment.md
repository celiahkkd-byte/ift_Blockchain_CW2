# Remix Deployment Guide

This project is structured to compile directly in Remix without external
package dependencies.

This document is the primary deployment route for coursework demonstration and
submission evidence.

`SteamRevenueToken` remains the self-issued product token deployed by the
project team. References below to an existing ERC-20 concern only the
settlement asset used in the Sepolia demonstration flow.

## Illustrative Parameters

- Settlement token decimals: `6`
- Settlement token address for Sepolia demonstration: `0x...`
- SVT fixed supply: `1,000,000 * 10^18`
- Example sale price: `2,500,000`

The example price above means `2.5` units of the 6-decimal stablecoin for `1`
SVT. The price is stored in the payment token's smallest units.

## Deployment Order

### 1. Connect MetaMask to Ethereum Sepolia

Open Remix, switch the deployment environment to `Injected Provider -
MetaMask`, and confirm that the connected wallet is using the Ethereum Sepolia
network.

### 2. Select an Existing ERC-20 Settlement Token

Choose an ERC-20 token already deployed on the target testnet. The same token
address will be used for both primary issuance payments and revenue
distributions.

### 3. Deploy `SteamRevenueToken`

Constructor inputs:

- `initialOwner`: SPV or admin wallet address
- `treasury`: wallet that should initially hold the fixed SVT supply
- `payoutTokenAddress`: selected ERC-20 settlement token address for the Sepolia demonstration
- `initialSupply`: `1000000000000000000000000`
- `assetReference`: `Steam Network Revenue Pool - Park A`
- `contractURI`: `ipfs://steam/contract.json`
- `assetDocumentURI`: `ipfs://steam/asset.json`

### 4. Deploy `PrimaryIssuancePool`

Constructor inputs:

- `initialOwner`: SPV or admin wallet address
- `saleTokenAddress`: deployed `SteamRevenueToken` address
- `paymentTokenAddress`: selected ERC-20 settlement token address for the Sepolia demonstration
- `initialProceedsRecipient`: SPV treasury wallet
- `initialPricePerToken`: `2500000`

### 5. Load Sale Inventory

From the treasury wallet, transfer part of the SVT supply to
`PrimaryIssuancePool`. Example:

- transfer `400000000000000000000000` SVT to the sale contract

### 6. Fund the Relevant Wallets

Ensure that both the investor wallet and the issuer wallet hold sufficient
balances of the selected ERC-20 settlement token.

### 7. Execute an Illustrative Investor Purchase

From the investor wallet:

- call `approve(primaryIssuancePool, 250000000)` on the selected ERC-20 token
- call `purchase(250000000, investor)` on `PrimaryIssuancePool`

You can also use:

- `purchaseExactTokens(100000000000000000000, investor)`

With a price of `2.5` stablecoin units per token, the investor receives
`100 * 10^18` SVT.

### 8. Deposit Revenue

From the SPV or admin wallet:

- approve the token contract on the selected ERC-20 token
- call `depositRevenue(50000000, "2026-04", "April net cash flow", "ipfs://steam/reports/2026-04.json", 0x...)` on
  `SteamRevenueToken`

This deposits `50` stablecoin units into the token contract for pro-rata
distribution.

### 9. Claim Revenue

From an investor wallet:

- call `withdrawableRevenueOf(investor)` on `SteamRevenueToken`
- call `claimRevenue()` on `SteamRevenueToken`

## Testnet Submission Checklist

For the final coursework submission:

- use an existing testnet ERC-20 as the settlement asset,
- perform the visible deployment and interaction steps in Remix,
- deploy all contracts on a public testnet,
- record the final contract addresses in the report,
- include screenshots of issuance and claim transactions from Remix or a block
  explorer,
- store the disclosure JSON and monthly report JSON files on IPFS so the token
  metadata and distribution reports are externally verifiable.

The most useful transaction hashes to retain are:

- `SteamRevenueToken` deployment
- `PrimaryIssuancePool` deployment
- treasury transfer of SVT sale inventory
- investor `purchase(...)`
- issuer `depositRevenue(...)`
- holder `claimRevenue()`
