# Remix Deployment Guide

This project is structured to compile directly in Remix without external package
dependencies.

This document covers the manual Remix route for classroom demonstration and
submission evidence. It mirrors the current owner-led full-stack deployment
shape in `script/Deploy.s.sol`, while Foundry remains the authoritative
scripted deployment and validation toolchain.

For coursework purposes, the deployer should be described consistently as the
`SPV issuer`.

For clean attachment to already deployed contracts in Remix, use the dedicated
interface-only files in `contracts/remix/` together with
[docs/remix-interface-layer.md](/Users/celiawong/Desktop/BH_007blockchain_CW2/docs/remix-interface-layer.md).

## 1. Illustrative Parameters

- Settlement token decimals: `6`
- Settlement token address for Sepolia demonstration: `0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238`
- SVT fixed supply: `1000000000000000000000000`
- Example sale price: `1000000`

The example price above means `1.0` settlement-token units for `1` SVT when the
settlement asset has `6` decimals.

The sequence below matches the current 12-module owner-led full-stack when the
optional registry, signed-order market stack, emergency controller, and
analytics helper are all deployed.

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

For production-style behaviour, the settlement asset should be a standard
ERC-20 with stable transfer semantics. Fee-on-transfer or rebasing settlement
tokens are intentionally unsupported by the current implementation.

### Step 3. Deploy `SteamRevenueToken`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `treasuryAddress`: wallet that should initially hold the fixed SVT supply
- `initialSupply`: `1000000000000000000000000`
- `assetReference`: `Steam Network Revenue Pool - Park A`
- `contractURI`: `ipfs://bafkreidr4xovktt3lsxsr7cdgdocagblsipfbltejdnkg2fjnttu2fsk6m`
- `assetDocumentURI`: `ipfs://bafkreibu4nwrob5cwtjz6ybneb6im7cnezlm2g6vx7xpqmervcstojrbwa`
- `policyURI`: `ipfs://bafkreidfbmgpobysdlinihvz3kjfr5jbgg62to6x3u7o54m73x3wuctw7a`

### Step 4. Deploy `PrimaryIssuancePool`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `saleTokenAddress`: deployed `SteamRevenueToken` address
- `paymentTokenAddress`: selected ERC-20 settlement token address
- `initialProceedsRecipient`: SPV proceeds wallet
- `initialPricePerToken`: `1000000`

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

### Step 7. Deploy `SecondaryTradingVenue`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `productTokenAddress`: deployed `SteamRevenueToken` address
- `settlementTokenAddress`: selected ERC-20 settlement token address

This contract is the deployable secondary-market execution venue. It supports:

- escrowed holder listings,
- partial or full secondary purchases,
- direct routing of settlement-token proceeds to the seller,
- explicit accounting of listed inventory.

### Step 8. Optional: Deploy `TransferVenueRegistry`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `tokenAddress`: deployed `SteamRevenueToken` address
- `revenueDistributorAddress`: deployed `RevenueDistributor` address
- `buybackVaultAddress`: deployed `BuybackVault` address
- `settlementTokenAddress`: selected ERC-20 settlement token address
- `transferVenuePolicyURI`: `ipfs://bafkreigugdwi2dlxwtsuumqgazbm6s44oaebhforeiiwofepxewumlboqe`

This optional layer can:

- register supported on-chain venues,
- whitelist supported settlement assets,
- store AMM-style venue parameters,
- mark supported AMM or LP addresses as excluded from claimable supply,
- deprecate a supported venue while retaining an on-chain policy trail,
- expose a reference AMM range anchored to the buyback floor if one exists.

### Step 8A. Optional: Deploy the Signed-Order Market Stack

Deploy, in order:

- `SignedOrderBook(initialOwner)`
- `MarketRiskControls(initialOwner, settlementTokenAddress, marketPolicyURI)`
- `SettlementRouter(initialOwner)`
- `MatchingEngine(initialOwner, signedOrderBookAddress, settlementRouterAddress, marketRiskControlsAddress, feeRecipient)`

Use the same policy URI currently wired in `.env.example` for both venue and
signed-order policy unless you intentionally publish split disclosures:

- `marketPolicyURI`: `ipfs://bafkreigugdwi2dlxwtsuumqgazbm6s44oaebhforeiiwofepxewumlboqe`

Then connect the stack by calling:

- `setMatchingEngine(matchingEngineAddress)` on `SignedOrderBook`
- `setMatchingEngine(matchingEngineAddress)` on `SettlementRouter`
- `setSettlementAssetAllowed(settlementTokenAddress, true)` on `MarketRiskControls`
- `setFeeModel(100, 50)` on `MatchingEngine` if you are mirroring the current
  owner-led `.env.example` defaults

This path provides EIP-712 orders, nonce cancellation, partial fills,
maker/taker fee logic, and non-custodial settlement routing.

### Step 9. Deploy `SystemEmergencyController`

Constructor inputs:

- `initialOwner`: SPV issuer wallet address
- `tokenAddress`
- `primarySalePoolAddress`
- `revenueDistributorAddress`
- `buybackVaultAddress`
- `secondaryTradingVenueAddress`

This optional coordination layer can activate named emergency postures without
mixing emergency logic into the token, distributor, buyback, or venue modules.

### Step 10. Optional: Deploy `SteamRevenueAnalytics`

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

### Step 11. Bind the Token to the Revenue Layer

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

### Step 12. Delegate Emergency and Lifecycle Control

If `SystemEmergencyController` is deployed, assign it as:

- `pauseGuardian` on `SteamRevenueToken`
- `emergencyGuardian` on `PrimaryIssuancePool`
- `emergencyGuardian` on `RevenueDistributor`
- `emergencyGuardian` on `BuybackVault`
- `emergencyGuardian` on `SecondaryTradingVenue`
- `lifecycleController` on `SteamRevenueToken`
- `lifecycleController` on `PrimaryIssuancePool`
- `lifecycleController` on `RevenueDistributor`
- `lifecycleController` on `BuybackVault`
- `lifecycleController` on `SecondaryTradingVenue`

This gives the system a coherent emergency posture during a settlement-token or
venue incident.

If the signed-order stack is also deployed, additionally assign:

- `emergencyGuardian` on `MarketRiskControls`
- `emergencyGuardian` on `MatchingEngine`
- `lifecycleController` on `MarketRiskControls`
- `lifecycleController` on `MatchingEngine`
- `setAdvancedMarketStack(matchingEngineAddress, marketRiskControlsAddress)` on
  `SystemEmergencyController`

Then mirror the current scripted threshold setup by calling:

- `setReserveObligations(250000000, 100000000)` on
  `SystemEmergencyController`
- `setDistressThresholds(10000, 10000, 1, 604800)` on
  `SystemEmergencyController`

### Step 13. Delegate Secondary-Market Venue Control

From the owner wallet call:

- `setVenueRegistryAdmin(transferVenueRegistryAddress)` on `RevenueDistributor`

Then register the deployable orderbook venue:

- `registerVenue(secondaryTradingVenueAddress, ORDERBOOK, true, true, settlementTokenAddress, 0, 0, 0, transferVenuePolicyURI)` on `TransferVenueRegistry`

If the signed-order stack is deployed, also register:

- `registerVenue(matchingEngineAddress, ORDERBOOK, true, false, settlementTokenAddress, 0, 0, 0, marketPolicyURI)` on `TransferVenueRegistry`

This gives the registry contract authority to update venue exclusions without
giving it broader distribution-policy powers.

### Step 14. Load Sale Inventory

From the treasury wallet, call:

- `releaseTreasuryInventory(primaryIssuancePoolAddress, 100000000000000000000000, "Initial primary sale tranche")`

This keeps the financing path consistent with the fixed-supply design. The
inventory comes from treasury, not from minting.

If treasury rotation is needed later, first migrate the actual token inventory
out of the previous treasury wallet. Only then should the owner call
`setTreasury(newTreasury)`.

For a hand-operated Sepolia demonstration, governance delay may be reduced to
the minimum supported value, but not below it. The current implementation keeps
`1 hours` as the minimum governance delay, so queued policy changes remain
structurally visible even in a faster demo.

For a fully governed live rollout, `CoreTimelock`, `RoleManager`, and
`MigrationCoordinator` should be deployed first and the owner-only module
configuration should then be completed in later transactions through the
timelock.

## 3. Demonstration Flow

### Step 15. Execute an Investor Purchase

From the investor wallet:

- call `approve(primaryIssuancePool, 100000000)` on the settlement token
- call `purchase(100000000, investor)` on `PrimaryIssuancePool`

You can also use:

- `purchaseExactTokens(100000000000000000000, investor)`

### Step 16. Demonstrate a Secondary-Market Listing and Purchase

From a holder wallet:

- approve `SecondaryTradingVenue` to spend a chosen amount of `SVT`
- call `createListing(tokenAmount, unitPrice, expiry, proceedsRecipient)`

From a second investor wallet:

- approve `SecondaryTradingVenue` to spend the settlement token
- call `purchase(listingId, tokenAmount, recipient)`

Because `SecondaryTradingVenue` is configured as a claim-excluded venue, listed
inventory does not accrue holder revenue while escrowed in the venue. Once the
purchase settles and the buyer receives the tokens, that inventory returns to
circulating claimable supply.

### Step 16A. Optional: Demonstrate a Signed-Order Match

If the signed-order stack is deployed:

- approve `SettlementRouter` from the maker wallet for the asset it is offering
- approve `SettlementRouter` from the taker wallet for the counter-asset leg
- sign the maker order off-chain against `SignedOrderBook`
- call `MatchingEngine.executeOrder(...)` from the taker wallet

This demonstrates the non-custodial path where inventory does not sit in venue
escrow while the order is resting.

### Step 17. Deposit Revenue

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

### Step 18. Claim Revenue

From the holder wallet:

- call `withdrawableRevenueOf(holder)` on `RevenueDistributor`
- call `claimRevenue()` on `RevenueDistributor`

### Step 19. Optional: Register an Additional Supported AMM Venue

If a Sepolia AMM or other supported venue contract address exists, the issuer
may call `registerVenue(...)` on `TransferVenueRegistry` to:

- record the paired asset and fee tier,
- record a reference AMM price band,
- mark the venue as excluded from claimable supply.

This allows the repo to demonstrate both a deployable orderbook-style
secondary market and an optional AMM policy layer without forcing router logic
into the core product contracts.

### Step 20. Optional: Demonstrate Buyback Redemption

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

### Step 21. Optional: Demonstrate an Emergency Posture

If `SystemEmergencyController` is deployed, one controlled demo can call:

- `activateSecondaryVenueIncidentPosture()` for a venue-only freeze, or
- `activateSettlementTokenIncidentPosture()` for a broader settlement freeze

Then confirm the expected module states before explaining how normal operation
would later resume under issuer governance.

### Step 22. Optional: Inspect Lifecycle State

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
- `TransferVenueRegistry` deployment if used
- `SignedOrderBook`, `MatchingEngine`, `SettlementRouter`, and
  `MarketRiskControls` deployment if used
- treasury `releaseTreasuryInventory(...)`
- investor `purchase(...)`
- issuer or operator `depositRevenue(...)`
- issuer or operator `depositGrossRevenue(...)` if used
- holder `claimRevenue()`
- issuer `fundBuybackReserve(...)` if used
- holder `redeemToBuyback(...)` if used
