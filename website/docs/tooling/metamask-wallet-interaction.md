---
title: MetaMask Wallet Interaction
description: What MetaMask does in this project, how to switch to Sepolia, how to import SVT, how the wallet displays ERC-20 tokens, and how it fits into the demonstration workflow.
---

# MetaMask Wallet Interaction

MetaMask is the wallet interaction surface for the SVT project. It provides account identity, network selection, transaction signing, and ERC-20 token import. It is the mechanism through which a user signs and confirms every on-chain interaction — whether that is a primary token purchase, a revenue claim, a secondary market trade, or a buyback redemption.

## What MetaMask Is Used For In This Project

MetaMask handles:

- **Account identity** — the deployer, treasury, operator, and investor wallets are each identified by their MetaMask account address
- **Network selection** — switching to Sepolia to interact with the Sepolia deployment
- **Transaction signing** — every write operation in Remix (purchases, revenue deposits, claims, etc.) is confirmed through MetaMask before it is broadcast
- **ERC-20 allowance approvals** — token spend approvals (e.g. approving `PrimaryIssuancePool` to spend the settlement token) are signed through MetaMask
- **Token display** — once imported, MetaMask can show the SVT balance for the active account

## Step 1: Switch To Sepolia

For the Sepolia deployment, MetaMask must be connected to the Ethereum Sepolia test network:

1. Open MetaMask and click the **network selector** at the top of the extension
2. If Sepolia is already in the list, click it to switch
3. If Sepolia is not visible, click **Add network** and enter manually:
   - Network name: `Sepolia`
   - RPC URL: a Sepolia-compatible endpoint (e.g. from Alchemy, Infura, or a public Sepolia RPC)
   - Chain ID: `11155111`
   - Currency symbol: `ETH`
   - Block explorer URL: `https://sepolia.etherscan.io`

Confirm that the network indicator shows **Sepolia** before interacting with any contract. If the wallet is on the wrong network, Remix and Etherscan interactions will not correspond to the intended deployment.

## Step 2: Fund The Wallets

Before the demonstration workflow, each participating wallet needs Sepolia ETH to pay gas, and a sufficient balance of the configured settlement token (typically a mock stablecoin deployed as part of the system) to make purchases.

Sepolia ETH can be obtained from public faucets. Settlement token balances are funded through the `MockStablecoin` mint function if using the test stablecoin from the repository.

## Step 3: Import SVT As A Custom ERC-20 Token

Because SVT is an ERC-20 token, MetaMask does not detect it automatically. To see the SVT balance:

1. In MetaMask, go to the **Tokens** tab
2. Scroll to the bottom and click **Import tokens**
3. Paste the deployed `SteamRevenueToken` contract address
4. MetaMask will retrieve the token name (`Steam Revenue Token`) and symbol (`SVT`) automatically
5. Click **Add custom token**, then **Import tokens**

Once imported, the SVT balance for the active account will appear in the Tokens tab.

## Step 4: Use MetaMask For Remix Interactions

When Remix is connected via `Injected Provider - MetaMask` and a write function is called:

1. Remix constructs the transaction
2. MetaMask pops up a confirmation window showing the target contract, estimated gas, and the function being called
3. Click **Confirm** to broadcast the transaction
4. After confirmation, the transaction hash appears in Remix and on Etherscan

Typical signed interactions in the demo include:
- approving the settlement token spend for `PrimaryIssuancePool`
- calling `buyTokens(amount)` on `PrimaryIssuancePool`
- calling `claimRevenue()` on `RevenueDistributor`
- approving and calling `redeemToBuyback(amount)` if demonstrating buyback

## What MetaMask Shows For SVT

SVT is an ERC-20 revenue-right token. MetaMask displays:

- the token symbol (`SVT`) and the balance for the active account
- transaction confirmations for each signed interaction

MetaMask does not display:

- the holder's claim balance from `RevenueDistributor`
- the protocol lifecycle state
- revenue period metadata or report URIs
- the product narrative or rights explanation

This is normal behaviour for an ERC-20. The full protocol state is visible in Remix using the interface attachment files, and the on-chain record is visible in Etherscan. MetaMask's role is transaction signing, not protocol explanation.

## How MetaMask Renders ERC-20 Tokens

The project publishes `contractURI` metadata through IPFS including an image field. This serves a disclosure and contract identity function. MetaMask renders ERC-20 tokens as a symbol and a balance — the visual identity material and disclosure metadata are accessible through the on-chain URI chain, the documentation site, and the `metadata/` files in the repository.

## How MetaMask Fits The Demo Workflow

MetaMask sits between the user and the chain at every interactive step:

| What happens | Which tool handles it |
| --- | --- |
| Deploy and validate | Foundry (scripts) |
| Inspect contract state | Remix (read calls, no signature needed) |
| Sign a write transaction | MetaMask confirmation |
| Confirm on-chain evidence | Etherscan |

MetaMask does not replace any of the other tools. It signs and sends the transactions that the other tools prepare.
