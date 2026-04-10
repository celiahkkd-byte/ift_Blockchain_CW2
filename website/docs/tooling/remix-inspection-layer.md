---
title: Remix Inspection Layer
description: Why Remix is still used, how to attach to deployed contracts, what to inspect, and how it fits into the demonstration workflow.
---

# Remix Inspection Layer

Remix remains part of the SVT workflow even though Foundry is the formal deployment path. Its role is inspection, live interaction, and demonstration against already-deployed contracts. A reviewer who wants to see the protocol state directly — without running command-line scripts — can use Remix to read balances, query lifecycle state, check report metadata, or demonstrate a holder claim or a secondary purchase.

## Why Remix Is Still Useful

Even after Foundry handles deployment and validation, Remix provides a practical interaction layer because:

- it runs in a browser with no local setup required
- it connects directly to MetaMask, so signed transactions appear in the reviewer's wallet
- it makes contract state and function calls visible without needing to read raw output logs
- it is well-suited to live demonstrations where a reviewer can watch the interaction happen in real time

Remix is the readable presentation layer on top of the deployed system. Foundry handles the authoritative deployment and validation.

## When To Use The Lightweight Remix Files

If the contracts are already deployed, Remix does not need the full
implementation files again.

The repository includes lightweight interaction files in:

- `contracts/remix/`

They exist mainly to reduce the friction that can appear in Remix when the full
implementation stack is loaded, including contract-size and compilation
warnings.

Do not deploy the contracts again in Remix once the system has already been
deployed on-chain. Clicking **Deploy** in that situation will create fresh
contracts at fresh addresses, which is not what you want for inspection,
coursework screenshots, or post-deployment interaction.

If you want to perform a full deployment from scratch, use the repository's
default deployment path instead of Remix re-deployment:

- default full-stack path: Foundry owner-led deployment via `Deploy.s.sol`
- production-oriented path: Foundry governed deployment via `DeployGovernedSystem.s.sol`

The `contracts/remix/` files exist specifically to support this lighter
interaction path:

- reduce the friction and warnings that come from loading the full
  implementation stack into Remix
- expose only the ABI / function signatures needed for interaction
- attach to the contracts that are already live instead of deploying duplicates

Then follow this sequence:

1. Upload the relevant interaction file from `contracts/remix/`
2. Compile that interface file so Remix learns the ABI and function signatures
3. Open **Deploy & Run Transactions** and set **Environment** to `Injected Provider - MetaMask`
4. Do not click **Deploy**; use **At Address** to attach the already deployed contract

This is the intended Remix path for inspection, live interaction, and
coursework demonstration once deployment has already happened.

## Step 1: Load The Interface Files

The repository includes interface-only attachment files in `contracts/remix/`. These define the full ABI of each deployed contract without including implementation code. Using them means Remix does not need to recompile the full implementation stack.

To load a file:

1. Open [remix.ethereum.org](https://remix.ethereum.org) in a browser where MetaMask is installed
2. In the File Explorer, click the folder icon to open a workspace
3. Upload or paste the relevant interface file from `contracts/remix/` — for example, `ISteamRevenueTokenFull.sol` for the token contract

The available interface files cover every module used across the owner-led and
governed full-stack deployment paths:

| Interface file | Deployed contract |
| --- | --- |
| `ISteamRevenueTokenFull.sol` | `SteamRevenueToken` |
| `IPrimaryIssuancePoolFull.sol` | `PrimaryIssuancePool` |
| `IRevenueDistributorFull.sol` | `RevenueDistributor` |
| `IBuybackVaultFull.sol` | `BuybackVault` |
| `ISecondaryTradingVenueFull.sol` | `SecondaryTradingVenue` |
| `ISignedOrderBookFull.sol` | `SignedOrderBook` |
| `IMatchingEngineFull.sol` | `MatchingEngine` |
| `ISettlementRouterFull.sol` | `SettlementRouter` |
| `IMarketRiskControlsFull.sol` | `MarketRiskControls` |
| `ITransferVenueRegistryFull.sol` | `TransferVenueRegistry` |
| `ICoreTimelockFull.sol` | `CoreTimelock` |
| `IRoleManagerFull.sol` | `RoleManager` |
| `IMigrationCoordinatorFull.sol` | `MigrationCoordinator` |
| `ISystemEmergencyControllerFull.sol` | `SystemEmergencyController` |
| `ISteamRevenueAnalyticsFull.sol` | `SteamRevenueAnalytics` |

## Full-Stack Address Quick Reference

For the 12-module owner-led full-stack, attach the deployed addresses to the
following Remix interface files:

| Deployment address label | Module | Remix file |
| --- | --- | --- |
| `STEAM_REVENUE_TOKEN_ADDRESS` | `SteamRevenueToken` | `contracts/remix/ISteamRevenueTokenFull.sol` |
| `PRIMARY_ISSUANCE_POOL_ADDRESS` | `PrimaryIssuancePool` | `contracts/remix/IPrimaryIssuancePoolFull.sol` |
| `REVENUE_DISTRIBUTOR_ADDRESS` | `RevenueDistributor` | `contracts/remix/IRevenueDistributorFull.sol` |
| `BUYBACK_VAULT_ADDRESS` | `BuybackVault` | `contracts/remix/IBuybackVaultFull.sol` |
| `TRANSFER_VENUE_REGISTRY_ADDRESS` | `TransferVenueRegistry` | `contracts/remix/ITransferVenueRegistryFull.sol` |
| `SECONDARY_TRADING_VENUE_ADDRESS` | `SecondaryTradingVenue` | `contracts/remix/ISecondaryTradingVenueFull.sol` |
| `SYSTEM_EMERGENCY_CONTROLLER_ADDRESS` | `SystemEmergencyController` | `contracts/remix/ISystemEmergencyControllerFull.sol` |
| `SIGNED_ORDER_BOOK_ADDRESS` | `SignedOrderBook` | `contracts/remix/ISignedOrderBookFull.sol` |
| `MARKET_RISK_CONTROLS_ADDRESS` | `MarketRiskControls` | `contracts/remix/IMarketRiskControlsFull.sol` |
| `SETTLEMENT_ROUTER_ADDRESS` | `SettlementRouter` | `contracts/remix/ISettlementRouterFull.sol` |
| `MATCHING_ENGINE_ADDRESS` | `MatchingEngine` | `contracts/remix/IMatchingEngineFull.sol` |
| `STEAM_REVENUE_ANALYTICS_ADDRESS` | `SteamRevenueAnalytics` | `contracts/remix/ISteamRevenueAnalyticsFull.sol` |

## Current Sepolia Owner-Led Address Book

The current owner-led full-stack deployment recorded in `.env` and
`.env.example` is:

| Module | Address | Remix file |
| --- | --- | --- |
| `Settlement token (USDC)` | `0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238` | n/a |
| `SteamRevenueToken` | `0xAce6e66Eafd6754a6882E3CB4d6f44a3c10Ce8d7` | `contracts/remix/ISteamRevenueTokenFull.sol` |
| `PrimaryIssuancePool` | `0xEf6F4B02e64256B072addA01282ea83A151314fc` | `contracts/remix/IPrimaryIssuancePoolFull.sol` |
| `RevenueDistributor` | `0xb4bF09e0D004c23AD9901e66f00D0C71683E69e0` | `contracts/remix/IRevenueDistributorFull.sol` |
| `BuybackVault` | `0x776fD84305814b65E547C0916816289b4Cbf49Da` | `contracts/remix/IBuybackVaultFull.sol` |
| `TransferVenueRegistry` | `0x91d16cb1C02beC431162EC497D23903754A5913E` | `contracts/remix/ITransferVenueRegistryFull.sol` |
| `SecondaryTradingVenue` | `0x32Ba6df0D68E89e8F5a3F9d02E9CEE1b04e93dB0` | `contracts/remix/ISecondaryTradingVenueFull.sol` |
| `SystemEmergencyController` | `0x799a103d3BA26eF7263cf0f43Ae96f7e090aa96b` | `contracts/remix/ISystemEmergencyControllerFull.sol` |
| `SignedOrderBook` | `0x1bA4015D529f8c4Cf4C41ce22Cda419C70E83188` | `contracts/remix/ISignedOrderBookFull.sol` |
| `MarketRiskControls` | `0x59bF596530a6d3EC2A0eA06E53456592e2749101` | `contracts/remix/IMarketRiskControlsFull.sol` |
| `SettlementRouter` | `0x3B94c5a53eCBa9A2cD97CF75C7A4F3a711d1e7a2` | `contracts/remix/ISettlementRouterFull.sol` |
| `MatchingEngine` | `0x7582db0900cA5d94B9fA16077EA8a6BbA7388E46` | `contracts/remix/IMatchingEngineFull.sol` |
| `SteamRevenueAnalytics` | `0x1a25Df0157A8dA2f82B2b0B35Be07D7D633D1b37` | `contracts/remix/ISteamRevenueAnalyticsFull.sol` |

## What To Compile In Owner-Led Full-Stack Mode

If the current deployment is the owner-led full-stack path, the recommended
approach is:

1. upload the whole `contracts/remix/` folder to Remix
2. compile only the 12 attach-target interface files listed below
3. use `At Address` with the already deployed full-stack addresses

Compile these interface files for the owner-led full-stack:

- `ISteamRevenueTokenFull.sol`
- `IPrimaryIssuancePoolFull.sol`
- `IRevenueDistributorFull.sol`
- `IBuybackVaultFull.sol`
- `ITransferVenueRegistryFull.sol`
- `ISecondaryTradingVenueFull.sol`
- `ISystemEmergencyControllerFull.sol`
- `ISignedOrderBookFull.sol`
- `IMarketRiskControlsFull.sol`
- `ISettlementRouterFull.sol`
- `IMatchingEngineFull.sol`
- `ISteamRevenueAnalyticsFull.sol`

These are the interfaces that match the 12 deployed modules in the owner-led
full-stack rollout.

## When The Other Remix Files Should Be Compiled

The remaining files in `contracts/remix/` exist for shared imports or for the
governed rollout path. They do not need to be compiled as standalone attach
targets during an owner-led full-stack demo.

Shared helper files:

- `IRemixCommon.sol`
- `IRemixSharedTypes.sol`

These should normally be uploaded because the main interface files import them,
but they are not contracts you attach to with `At Address`.

If the governed rollout is used later, the additional infrastructure mapping is:

| Deployment address label | Module | Remix file |
| --- | --- | --- |
| `TIMELOCK_ADDRESS` | `CoreTimelock` | `contracts/remix/ICoreTimelockFull.sol` |
| `ROLE_MANAGER_ADDRESS` | `RoleManager` | `contracts/remix/IRoleManagerFull.sol` |
| `MIGRATION_COORDINATOR_ADDRESS` | `MigrationCoordinator` | `contracts/remix/IMigrationCoordinatorFull.sol` |

Governed-only interface files to compile when those addresses exist:

- `ICoreTimelockFull.sol`
- `IRoleManagerFull.sol`
- `IMigrationCoordinatorFull.sol`

Compile those governed files only when:

- you deployed through the governed full-stack path, or
- you need to inspect timelock ownership, role assignments, or migration state in a later governed demonstration

## Step 2: Compile The Interface

In the Solidity Compiler tab, select the matching compiler version and click **Compile**. Interface files compile quickly because they contain no implementation logic.

## Step 3: Connect MetaMask To Sepolia

Before attaching to a deployed contract, ensure MetaMask is connected to **Ethereum Sepolia**:

1. Open MetaMask
2. Click the network selector at the top
3. Select **Sepolia test network** (or add it manually if not visible: chain ID `11155111`, RPC from a Sepolia node provider)

If the wallet is on the wrong network, Remix will read from or write to the wrong chain.

## Step 4: Switch Remix To Injected Provider

In the Deploy and Run Transactions tab:

1. Set **Environment** to `Injected Provider - MetaMask`
2. MetaMask will prompt to confirm the connection
3. The active account will appear in the Account field

## Step 5: Attach To The Deployed Contract

With the interface compiled and the correct wallet address selected:

1. In the **Contract** dropdown, select the interface you just compiled
2. Paste the deployed contract address into the **At Address** field
3. Click **At Address**

The contract's full read and write function list will appear below the Deploy panel. The contract is now attached — calls go to the live deployed contract, not to a local simulation. At this stage you should not be clicking **Deploy** for an already deployed module.

## What To Inspect

Typical inspection targets for the SVT demonstration include:

**Token state:**
- `name()`, `symbol()`, `decimals()`, `totalSupply()`
- `balanceOf(address)` — check the treasury, sale pool, and an investor wallet
- `contractURI()`, `assetDocumentURI()`, `policyURI()` — verify the metadata chain
- `paused()`, `transferRestrictionsEnabled()`

**Primary sale state:**
- `pricePerToken()`
- `saleClosed()`
- `totalTokensSold()`, `totalPaymentsCollected()`

**Revenue distributor state:**
- `getDistributionRecord(index)` — view a deposited period record
- `claimableRevenue(address)` — check the claimable balance for a holder
- `reportingDefaultCount()` — distress threshold monitoring

**Buyback vault state:**
- `buybackActive()`
- `buybackPricePerToken()`
- `buybackWindowStart()`, `buybackWindowEnd()`

**Lifecycle and emergency state:**
- `protocolState()` on `SystemEmergencyController` — Normal, Distress, Liquidation, or Closed
- `marketClosed()` on venue contracts

**Analytics summary:**
- Attach `ISteamRevenueAnalyticsFull.sol` at the `SteamRevenueAnalytics` address for a consolidated read-only view of inventory, reserve coverage, and lifecycle posture

## How Remix Fits The Demo Workflow

The intended sequence is:

1. Deploy and validate with Foundry
2. Record deployed contract addresses
3. Attach each relevant interface in Remix using `At Address`
4. Walk through selected reads or interactions with MetaMask confirmations visible
5. Use Etherscan to confirm the on-chain record matches what Remix shows

Remix acts as the interactive front end. Foundry provides the deployment record. Etherscan provides the public evidence.
