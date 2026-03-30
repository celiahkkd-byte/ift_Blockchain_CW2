# Remix Deployment Guide

This project is structured to compile directly in Remix without external package
dependencies.

This document is the primary deployment route for coursework demonstration and
submission evidence.

For coursework purposes, the deployer should be described consistently as the
`SPV issuer`.

## 1. Illustrative Parameters

- Settlement token decimals: `6`
- Settlement token address for Sepolia demonstration: `0x...`
- SVT fixed supply: `1000000000000000000000000`
- Example sale price: `2500000`

The example price above means `2.5` settlement-token units for `1` SVT when the
settlement asset has `6` decimals.

## 2. Deployment Order

### Step 1. Connect MetaMask to Ethereum Sepolia

Open Remix, switch the deployment environment to `Injected Provider -
MetaMask`, and confirm that the connected wallet uses Ethereum Sepolia.

### Step 2. Select an Existing ERC-20 Settlement Token

Choose an ERC-20 token already deployed on the target testnet. The same token
address may be used for:

- primary issuance payments,
- revenue distributions,
- optional buyback funding.

### Step 3. Deploy `SteamRevenueToken`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `treasuryAddress`: wallet that should initially hold the fixed SVT supply
- `initialSupply`: `1000000000000000000000000`
- `assetReference`: `Steam Network Revenue Pool - Park A`
- `contractURI`: `ipfs://steam/contract.json`
- `assetDocumentURI`: `ipfs://steam/asset.json`
- `policyURI`: `ipfs://steam/policy.json`

### Step 4. Deploy `PrimaryIssuancePool`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `saleTokenAddress`: deployed `SteamRevenueToken` address
- `paymentTokenAddress`: selected ERC-20 settlement token address
- `initialProceedsRecipient`: SPV proceeds wallet
- `initialPricePerToken`: `2500000`

### Step 5. Deploy `RevenueDistributor`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `tokenAddress`: deployed `SteamRevenueToken` address
- `primarySalePoolAddress`: deployed `PrimaryIssuancePool` address
- `settlementTokenAddress`: selected ERC-20 settlement token address
- `initialRevenueOperator`: wallet allowed to deposit revenue and attach reports
- `initialResidualRevenueRecipient`: wallet that receives the non-holder share if
  `depositGrossRevenue(...)` is used

### Step 6. Deploy `BuybackVault`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `tokenAddress`: deployed `SteamRevenueToken` address
- `settlementTokenAddress`: selected ERC-20 settlement token address

### Step 7. Optional: Deploy `SecondaryMarketManager`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `tokenAddress`: deployed `SteamRevenueToken` address
- `revenueDistributorAddress`: deployed `RevenueDistributor` address
- `buybackVaultAddress`: deployed `BuybackVault` address
- `settlementTokenAddress`: selected ERC-20 settlement token address
- `marketAccessURI`: `ipfs://steam/market-access.json`

This optional layer can:

- register supported on-chain venues,
- store AMM-style venue parameters,
- mark supported AMM or LP addresses as excluded from claimable supply,
- expose a reference AMM range anchored to the buyback floor if one exists.

### Step 8. Optional: Deploy `SteamRevenueAnalytics`

Constructor inputs:

- `tokenAddress`
- `primarySalePoolAddress`
- `revenueDistributorAddress`
- `buybackVaultAddress`

This read-only layer is optional, but useful for demonstrating:

- treasury inventory,
- sale-pool inventory,
- circulating supply,
- claim-liquidity coverage,
- buyback-liquidity coverage,
- and lifecycle state.

### Step 9. Bind the Token to the Revenue Layer

From the owner wallet, call:

- `proposeRevenueDistributor(revenueDistributorAddress)` on `SteamRevenueToken`

Then, from the owner of the deployed `RevenueDistributor`, call:

- `acceptTokenBinding()` on `RevenueDistributor`

This keeps the binding editable during the pre-live stage while reducing the
risk of binding the token to a mistyped address, an EOA, or an undeployed
contract.

Optional but recommended after verification:

- `lockRevenueDistributor()` on `SteamRevenueToken`

If you do not manually lock the binding, the first successful formal revenue
deposit will auto-lock it.

### Step 10. Optional: Delegate Secondary-Market Venue Control

If `SecondaryMarketManager` is deployed, from the owner wallet call:

- `setSecondaryMarketAdmin(secondaryMarketManagerAddress)` on
  `RevenueDistributor`

This gives the manager contract authority to update AMM or venue exclusions
without giving it broader distribution-policy powers.

### Step 11. Load Sale Inventory

From the treasury wallet, call:

- `releaseTreasuryInventory(primaryIssuancePoolAddress, 400000000000000000000000, "Initial primary sale tranche")`

This keeps the financing path consistent with the fixed-supply design. The
inventory comes from treasury, not from minting.

If treasury rotation is needed later, first migrate the actual token inventory
out of the previous treasury wallet. Only then should the owner call
`setTreasury(newTreasury)`.

For a hand-operated Sepolia demonstration, the owner may optionally call
`setGovernanceDelay(0)` on `RevenueDistributor` and `BuybackVault` immediately
after deployment. The production-oriented default should remain a positive
delay.

## 3. Demonstration Flow

### Step 12. Execute an Investor Purchase

From the investor wallet:

- call `approve(primaryIssuancePool, 250000000)` on the settlement token
- call `purchase(250000000, investor)` on `PrimaryIssuancePool`

You can also use:

- `purchaseExactTokens(100000000000000000000, investor)`

### Step 13. Deposit Revenue

From the owner or revenue-operator wallet:

Direct holder-only path:

- approve `RevenueDistributor` to pull the settlement token
- call `depositRevenue(50000000, "2026-04", "April net cash flow", "ipfs://steam/reports/2026-04.json", 0x...)`

Configurable gross-split path:

- first queue `setHolderRevenueShareBps(...)` and, if needed,
  `setResidualRevenueRecipient(...)`
- if `governanceDelay > 0`, wait until the queued delay expires
- execute `executeHolderRevenueShareBpsUpdate()` and, if relevant,
  `executeResidualRevenueRecipientUpdate()`
- approve `RevenueDistributor` to pull the settlement token
- call `depositGrossRevenue(100000000, "2026-04", "April gross cash flow", "ipfs://steam/reports/2026-04.json", 0x...)`

The first successful revenue deposit locks the distributor binding if it was not
manually locked earlier.

### Step 14. Claim Revenue

From the holder wallet:

- call `withdrawableRevenueOf(holder)` on `RevenueDistributor`
- call `claimRevenue()` on `RevenueDistributor`

### Step 15. Optional: Register a Supported Secondary-Market Venue

If a Sepolia AMM or supported venue contract address exists, the issuer may
call `configureVenue(...)` on `SecondaryMarketManager` to:

- record the paired asset and fee tier,
- record a reference AMM price band,
- mark the venue as excluded from claimable supply.

This allows the repo to demonstrate a deployable secondary-market layer without
forcing AMM router logic into the core product contracts.

### Step 16. Optional: Demonstrate Buyback Redemption

From the owner wallet:

- `setBuybackPricePerToken(2200000)`
- optional: `setMinimumBuybackNoticePeriod(604800)`
- `setBuybackWindow(START_TIMESTAMP, END_TIMESTAMP)`
- if `governanceDelay > 0`, wait until the queued delay expires
- execute `executeBuybackPricePerTokenUpdate()`
- if queued, execute `executeMinimumBuybackNoticePeriodUpdate()`
- execute `executeBuybackWindowUpdate()`
- approve `BuybackVault` to pull settlement-token reserve
- `fundBuybackReserve(500000000)`
- `setBuybackActive(true)`

From the holder wallet:

- approve `BuybackVault` to burn `SVT`
- call `quoteBuyback(50000000000000000000)`
- call `redeemToBuyback(50000000000000000000)`

This should be presented as an optional funded value-support mechanism, not as a
guarantee that market price always equals modelled value.

### Step 17. Optional: Inspect Lifecycle State

If `SteamRevenueAnalytics` is deployed, inspect:

- `inventoryState()`
- `revenueState()`
- `buybackState()`
- `poolState()`
- `policyState()`
- `operationalState()`
- `governanceDelayState()`

## 4. Testnet Submission Checklist

For the final coursework submission:

- use an existing testnet ERC-20 as the settlement asset,
- deploy the contracts on a public testnet,
- record the final contract addresses in the report,
- keep screenshots of the major Remix interactions,
- store disclosure JSON and report JSON files on IPFS.

The most useful transaction hashes to retain are:

- `SteamRevenueToken` deployment
- `PrimaryIssuancePool` deployment
- `RevenueDistributor` deployment
- `BuybackVault` deployment
- `SecondaryMarketManager` deployment if used
- treasury `releaseTreasuryInventory(...)`
- investor `purchase(...)`
- issuer or operator `depositRevenue(...)`
- issuer or operator `depositGrossRevenue(...)` if used
- holder `claimRevenue()`
- issuer `fundBuybackReserve(...)` if used
- holder `redeemToBuyback(...)` if used
