---
title: Etherscan Verification and Evidence
description: How to use transaction hashes and contract pages to inspect the SVT deployment, what Etherscan shows, and why it is a more authoritative record than wallet activity displays.
---

# Etherscan Verification and Evidence

Etherscan is the public evidence layer for the SVT Sepolia deployment. It gives any reviewer a neutral, chain-indexed view of every deployed contract and every transaction — without needing to run Foundry locally or connect a wallet. For a protocol that makes claims about what was deployed and what was demonstrated, Etherscan provides the verifiable chain record.

## Why Etherscan Is More Authoritative Than Wallet Displays

MetaMask and wallet interfaces show a simplified view of transaction history, typically filtered by the active account. They can omit internal transactions, show generic descriptions, or misrepresent what function was called.

Etherscan shows:

- the raw transaction data, input calldata, and decoded function arguments
- the contract source code if verified
- all events emitted in a transaction
- every internal call within a transaction
- every token transfer associated with a transaction

For a modular protocol where a single interaction may involve multiple contracts (e.g. a signed-order execution that routes through `MatchingEngine`, `SettlementRouter`, and `SteamRevenueToken` in one call), Etherscan's full internal call trace is the correct evidence record.

## Step 1: Find A Contract Page

Given the deployed address of any SVT module:

1. Go to `https://sepolia.etherscan.io`
2. Paste the contract address into the search bar
3. The contract page shows:
   - the deployed bytecode and, if verified, the source code
   - the creation transaction hash
   - the current ETH balance (typically zero for protocol contracts)
   - the **Read Contract** and **Write Contract** tabs (visible after source verification)
   - the transaction history

For the SVT deployment, the most important pages are `SteamRevenueToken`, `PrimaryIssuancePool`, `RevenueDistributor`, `BuybackVault`, and `SystemEmergencyController`.

## Step 2: Read Contract State Through Etherscan

If the contract source is verified on Etherscan, the **Read Contract** tab allows read-only function calls directly in the browser without needing Remix or MetaMask.

Useful reads for the SVT system:

| What to check | Function | Contract |
| --- | --- | --- |
| Token name and supply | `name()`, `totalSupply()` | `SteamRevenueToken` |
| On-chain metadata URI | `contractURI()`, `assetDocumentURI()` | `SteamRevenueToken` |
| Lifecycle state | `protocolState()` | `SystemEmergencyController` |
| Primary sale price | `pricePerToken()` | `PrimaryIssuancePool` |
| Revenue records | `getDistributionRecord(index)` | `RevenueDistributor` |
| Holder claim balance | `claimableRevenue(address)` | `RevenueDistributor` |
| Buyback window | `buybackWindowStart()`, `buybackWindowEnd()` | `BuybackVault` |

## Step 3: Inspect A Transaction Hash

Each significant protocol action produces a transaction hash. To inspect it:

1. Paste the hash into the Etherscan search bar
2. The transaction detail page shows:
   - **Status** (success or fail)
   - **Block** and timestamp
   - **From** (the initiating wallet) and **To** (the contract called)
   - **Input data** decoded against the ABI (shows which function was called and with what arguments)
   - **Logs** tab — all events emitted (the most important evidence of what happened)
   - **Internal transactions** — shows calls from the top-level contract to other contracts

### Key transaction hashes to record

For the demonstration record, the following transaction categories produce the most significant evidence:

| Event | Why it matters |
| --- | --- |
| Contract deployment transactions | Evidence that each module was deployed at a specific block |
| Token-to-distributor binding (`acceptTokenBinding`) | Evidence that the revenue distribution path is wired |
| Treasury inventory release (`releaseTreasuryInventory`) | Evidence that primary sale inventory was moved |
| Primary purchase (`buyTokens`) | Evidence of investor acquisition |
| Revenue deposit (`depositRevenue` or `depositGrossRevenue`) | Evidence of a revenue period being funded |
| Holder claim (`claimRevenue`) | Evidence of a holder receiving their distribution |
| Secondary venue listing or purchase | Evidence of secondary market activity |
| Buyback redemption (`redeemToBuyback`) | Evidence of reserve-backed redemption |
| Lifecycle transition | Evidence of distress or closure if demonstrated |

## Step 4: Verify Source Code

Foundry can submit the verified source to Etherscan using:

```bash
forge verify-contract <address> <ContractName> \
  --chain-id 11155111 \
  --etherscan-api-key $ETHERSCAN_API_KEY
```

After verification, the **Contract** tab on Etherscan shows the source code alongside the bytecode. Reviewers can confirm:

- the deployed contract matches the repository source
- constructor arguments are visible as ABI-encoded data below the source
- the NatSpec documentation is visible inline

Verification is not strictly required for the protocol to function, but it provides the strongest form of evidence that the deployed code matches the reviewed source.

## How Etherscan Complements Remix And MetaMask

| Tool | What it contributes |
| --- | --- |
| Foundry | Deployment and validation scripts — the authoritative engineering record |
| Remix | Live read and write interaction — the reviewable demo layer |
| MetaMask | Transaction signing — the wallet confirmation layer |
| Etherscan | Public chain record — the neutral, permanent evidence layer |

None of these tools alone is sufficient. Together, they let the project demonstrate both that the protocol was deployed correctly and that the claimed interactions actually occurred on-chain.
