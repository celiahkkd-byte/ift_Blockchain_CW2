---
title: Pinata / IPFS and Contract Metadata
description: Why metadata exists in this FT project, what each file does, how to publish through Pinata, and how the metadata chain is linked on-chain and verified.
---

# Pinata / IPFS and Contract Metadata

Pinata and IPFS are used in SVT to publish disclosure artifacts and the product's visual identity file in a content-addressed form. Their role in an ERC-20 project is different from their role in an NFT project: the metadata is not used to drive per-token wallet card rendering. It is used to make the product's off-chain disclosure documents permanently linkable from on-chain state.

## Why This Matters In An ERC-20 Project

A tokenised revenue-right product requires product-level disclosure: what the token represents, what the issuer's obligations are, what the transfer venue policy is, and what governance applies. In a conventional instrument, these would be documents filed with a counterparty or custodian. In this protocol, they are JSON files published through IPFS and referenced on-chain through `contractURI`, `assetDocumentURI`, `policyURI`, `transferVenuePolicyURI`, and `marketPolicyURI`.

Publishing through Pinata and IPFS means:

- each document has a stable, content-addressed identifier (CID)
- the content can be verified: if the CID matches the file, the file has not been changed
- the on-chain URIs link directly to the published documents
- anyone can retrieve the disclosure material without relying on the issuer's server

This makes the metadata chain an auditable disclosure layer, not a cosmetic feature.

## The Metadata Files

| File | Purpose |
| --- | --- |
| `metadata/contract.json` | Contract-level identity: name, token standard, asset reference, primary issuance model, attributes, and linked documents |
| `metadata/asset.json` | Asset-level disclosure: revenue scope, excluded rights, token rights, cash-flow waterfall, issuer obligation framework, and risk factors |
| `metadata/policy.json` | Governance and issuance policy: distribution rules, period obligations, financing discipline, market infrastructure, and buyback policy |
| `metadata/market-access.json` | Venue and market access policy: supported venue kinds, settlement asset approval, and signed-order market rules |

The `image` field in `contract.json` points to the published SVT system cover graphic (`metadata/svt-system-cover.svg`). This provides visual contract identity for the product without implying per-token NFT card rendering.

## Step 1: Edit The Source Files

The JSON files in `metadata/` are the authoritative source. Before publishing, review and edit:

- `metadata/contract.json` — confirm the `name`, `token_name`, `token_symbol`, and `asset_reference` fields match the intended deployment
- `metadata/asset.json` — confirm revenue scope, excluded rights, and risk factor descriptions are accurate
- `metadata/policy.json` — confirm period obligation rules, governance model, and buyback policy match the deployment configuration
- `metadata/market-access.json` — confirm venue kinds and settlement asset rules match the planned venue configuration

For the report metadata, also review `metadata/reports/2026-04.json` if a sample period report is to be published.

## Step 2: Upload To Pinata

Using the Pinata web interface or the Pinata CLI:

1. Log in to [pinata.cloud](https://pinata.cloud)
2. Click **Upload** and select the file (e.g. `contract.json`)
3. After upload, copy the IPFS CID from the file listing (the format is `Qm...` or `bafy...`)
4. The content-addressed URI is `ipfs://<CID>`

Repeat for each of the four metadata JSON files and for the `metadata/svt-system-cover.svg` image file.

The image CID should be placed as the `image` value inside `contract.json` before that file is uploaded. The order matters: publish the image first, update the `image` field in `contract.json`, then publish `contract.json`.

## Step 3: Paste CIDs Into The Environment File

After uploading all files, populate the URI fields in `.env`:

```
CONTRACT_URI=ipfs://<contract.json CID>
ASSET_DOCUMENT_URI=ipfs://<asset.json CID>
POLICY_URI=ipfs://<policy.json CID>
TRANSFER_VENUE_POLICY_URI=ipfs://<market-access.json CID>
MARKET_POLICY_URI=ipfs://<market-access.json CID>
```

The deployment scripts read these values and pass them as constructor arguments to the relevant contracts. The `TRANSFER_VENUE_POLICY_URI` and `MARKET_POLICY_URI` values currently point to the same file; a split can be introduced later if separate market and venue disclosures are needed.

## Step 4: Deploy — The URIs Are Wired On-Chain

When deployment runs, the URIs flow into the contracts:

- `SteamRevenueToken` stores `contractURI`, `assetDocumentURI`, and `policyURI`
- `TransferVenueRegistry` stores `transferVenuePolicyURI`
- `MarketRiskControls` stores `marketPolicyURI`

At that point, anyone can call `contractURI()` on the token contract, retrieve the IPFS content, and verify it matches the source file.

## How To Verify The Metadata Chain

To confirm the disclosure layer is intact:

1. Call `contractURI()` on `SteamRevenueToken` in Remix or Etherscan — the returned value should be the `ipfs://` URI
2. Open the IPFS URI in a browser or via the IPFS gateway — the JSON content should match `metadata/contract.json` in the repository
3. Verify the CID: compute `ipfs add --only-hash metadata/contract.json` locally and confirm it matches the on-chain URI
4. Repeat for `assetDocumentURI()` and `policyURI()`
5. Check that the `image` field in `contract.json` resolves to the published cover graphic

That chain — source file → published CID → on-chain URI → retrievable content — is the professional evidence of metadata integrity for this project.

## How Wallets Display The Metadata

SVT is an ERC-20. Wallets that display token balances will show the symbol and amount. The contract cover image and metadata serve contract identity and disclosure functions — they are retrievable through the IPFS URI chain, but wallets render ERC-20 tokens as a symbol and a balance. That is the expected behaviour for a fungible revenue-right instrument.
