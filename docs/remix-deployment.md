# Remix Deployment Guide

This project is structured to compile directly in Remix without external
package dependencies.

This document is the primary deployment route for coursework demonstration and
submission evidence.

`SteamRevenueToken` remains the self-issued product token deployed by the
project team. References below to an existing ERC-20 concern only the
settlement asset used in the Sepolia demonstration flow.

For coursework purposes, the deployer should be described consistently as the
`SPV issuer` that has the right to structure the tokenised product.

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

- `initialOwner`: SPV issuer wallet address
- `treasury`: wallet that should initially hold the fixed SVT supply
- `payoutTokenAddress`: selected ERC-20 settlement token address for the Sepolia demonstration
- `initialSupply`: `1000000000000000000000000`
- `assetReference`: `Steam Network Revenue Pool - Park A`
- `contractURI`: `ipfs://steam/contract.json`
- `assetDocumentURI`: `ipfs://steam/asset.json`
- `policyURI`: `ipfs://steam/policy.json`

### 4. Deploy `PrimaryIssuancePool`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `saleTokenAddress`: deployed `SteamRevenueToken` address
- `paymentTokenAddress`: selected ERC-20 settlement token address for the Sepolia demonstration
- `initialProceedsRecipient`: SPV treasury wallet
- `initialPricePerToken`: `2500000`

### 4A. Optional: Deploy `SteamRevenueAnalytics`

If you want a cleaner read-only inspection layer for the demonstration, deploy:

- `SteamRevenueAnalytics(tokenAddress, primaryIssuancePoolAddress)`

This contract is optional, but it provides useful summary views for:

- treasury inventory,
- sale-pool inventory,
- circulating supply,
- claim-liquidity coverage,
- buyback-liquidity coverage,
- and pool state.

### 5. Optional: Configure a Revenue Split Policy

If you want the token contract itself to apply a configurable gross-revenue
allocation rule, call these functions on `SteamRevenueToken` from the owner
wallet:

- `setHolderRevenueShareBps(7000)`
- `setResidualRevenueRecipient(spvTreasuryAddress)`

This means future calls to `depositGrossRevenue(...)` will allocate:

- `70%` of the gross amount to token holders,
- `30%` to the residual recipient.

If you do not need this logic for the demonstration, you can skip this step and
use `depositRevenue(...)` with the already-calculated holder amount instead.

### 6. Optional: Configure a Buyback Path

If you want to demonstrate an issuer-managed redemption or value-support
mechanism, configure these functions on `SteamRevenueToken`:

- `setBuybackPricePerToken(2200000)`
- optional: `setMinimumBuybackNoticePeriod(604800)` for a 7-day notice rule
- `setBuybackWindow(START_TIMESTAMP, END_TIMESTAMP)`
- approve the token contract to pull the settlement token reserve
- `fundBuybackReserve(500000000)`
- `setBuybackActive(true)`

Illustrative meaning:

- the issuer offers an optional redemption path at `2.2` settlement-token units
  per `1` SVT,
- the buyback window must be announced far enough in advance to satisfy the
  configured minimum notice period,
- redemptions can be limited to the configured time window if one is set,
- the reserve is pre-funded with `500` settlement-token units,
- redemptions are only available while reserve remains and the buyback path is
  active.

This should be explained as a funded buyback facility, not as a guarantee that
secondary-market price will always equal modelled value.

### 6A. Optional: Configure a Reference Oracle

If you want to show how external pricing infrastructure could be referenced
without making the core payout flow oracle-dependent, you may call:

- `setReferenceOracle(oracleAddress)`

This should be presented as a reference input for disclosure or future market
support logic, not as the source of truth for revenue claims.

### 7. Load Sale Inventory

From the treasury wallet, transfer part of the SVT supply to
`PrimaryIssuancePool`. Example:

- transfer `400000000000000000000000` SVT to the sale contract

If you want to show a more formal staged-release process, the treasury wallet
may instead call:

- `releaseTreasuryInventory(primaryIssuancePoolAddress, 400000000000000000000000, "Initial sale tranche")`

This records that the inventory came from the existing treasury allocation
rather than from new minting.

If the project later rotates its treasury wallet, first migrate any remaining
inventory out of the previous treasury address. Only then should the owner call
`setTreasury(newTreasury)` so that the on-chain treasury reference remains
aligned with the real inventory holder.

### 8. Fund the Relevant Wallets

Ensure that both the investor wallet and the issuer wallet hold sufficient
balances of the selected ERC-20 settlement token.

### 9. Execute an Illustrative Investor Purchase

From the investor wallet:

- call `approve(primaryIssuancePool, 250000000)` on the selected ERC-20 token
- call `purchase(250000000, investor)` on `PrimaryIssuancePool`

You can also use:

- `purchaseExactTokens(100000000000000000000, investor)`

With a price of `2.5` stablecoin units per token, the investor receives
`100 * 10^18` SVT.

### 10. Deposit Revenue

From the SPV issuer wallet:

Direct holder-only path:

- approve the token contract on the selected ERC-20 token
- call `depositRevenue(50000000, "2026-04", "April net cash flow", "ipfs://steam/reports/2026-04.json", 0x...)`

This deposits `50` stablecoin units into the token contract for pro-rata distribution.
Use a fresh accounting-period label each time, because the contract now rejects
re-use of the same formal period label.

Configurable gross-revenue split path:

- first ensure `holderRevenueShareBps` and `residualRevenueRecipient` have been configured
- approve the token contract on the selected ERC-20 token
- call `depositGrossRevenue(100000000, "2026-04", "April gross cash flow", "ipfs://steam/reports/2026-04.json", 0x...)`

With a `70/30` split:

- `70` stablecoin units are retained in the token contract for holders,
- `30` stablecoin units are immediately routed to the residual recipient,
- the distribution history stores the gross amount and the split breakdown.

### 11. Claim Revenue

From an investor wallet:

- call `withdrawableRevenueOf(investor)` on `SteamRevenueToken`
- call `claimRevenue()` on `SteamRevenueToken`

### 12. Optional: Demonstrate Buyback Redemption

From a holder wallet:

- call `quoteBuyback(50000000000000000000)` to preview the payout for `50` SVT
- call `redeemToBuyback(50000000000000000000)`

If the illustrative price is `2.2` stablecoin units per token:

- redeeming `50` SVT returns `110` settlement-token units,
- the holder's `SVT` balance decreases,
- `totalSupply` decreases because redeemed tokens are burned,
- the buyback reserve balance also decreases.

### 13. Optional: Transfer Ownership to a Multisig

If you want to describe a more production-like governance path after initial
deployment, you can use the existing two-step ownership transfer:

- `transferOwnership(multisigAddress)` from the current owner
- `acceptOwnership()` from the multisig wallet

This is safer than embedding custom multisig logic directly into the product
token for coursework purposes.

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
- if you use the split-policy variant, also retain the calls that configure
  `holderRevenueShareBps` and `residualRevenueRecipient`.
- if you use the buyback path, also retain the calls that configure buyback
  price, buyback window, fund the reserve, activate the buyback path, and
  execute redemption.

The most useful transaction hashes to retain are:

- `SteamRevenueToken` deployment
- `PrimaryIssuancePool` deployment
- treasury transfer of SVT sale inventory
- investor `purchase(...)`
- issuer `depositRevenue(...)`
- issuer `depositGrossRevenue(...)` if the split-policy path is used
- issuer `fundBuybackReserve(...)` if the buyback path is used
- holder `redeemToBuyback(...)` if the buyback path is used
- holder `claimRevenue()`
