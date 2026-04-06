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

## Step 1: Load The Interface Files

The repository includes interface-only attachment files in `contracts/remix/`. These define the full ABI of each deployed contract without including implementation code. Using them means Remix does not need to recompile the full implementation stack.

To load a file:

1. Open [remix.ethereum.org](https://remix.ethereum.org) in a browser where MetaMask is installed
2. In the File Explorer, click the folder icon to open a workspace
3. Upload or paste the relevant interface file from `contracts/remix/` — for example, `ISteamRevenueTokenFull.sol` for the token contract

The available interface files cover every deployed module:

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

The contract's full read and write function list will appear below the Deploy panel. The contract is now attached — calls go to the live deployed contract, not to a local simulation.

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
