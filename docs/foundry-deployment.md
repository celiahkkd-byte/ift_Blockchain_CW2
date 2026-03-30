# Foundry Supplementary Workflow

This guide is optional. It supports local verification and scripted deployment,
but it is not the primary coursework demonstration path. The recommended
submission flow remains Remix with MetaMask on Sepolia.

`SteamRevenueToken` is still the coursework product token deployed by the
project team. Any existing ERC-20 referenced in this workflow is only the
settlement asset used for testnet purchase and payout steps.

## 1. Prepare Metadata

Before deployment, replace the placeholder values in:

- `metadata/contract.json`
- `metadata/asset.json`
- `metadata/policy.json`
- `metadata/reports/2026-04.json`

Then upload the metadata files to IPFS and place the resulting URIs in `.env`.

## 2. Prepare Environment Variables

Copy:

```bash
cp .env.example .env
```

Populate the following values:

- `RPC_URL`
- `PRIVATE_KEY`
- `SETTLEMENT_TOKEN_ADDRESS`
- `TREASURY_ADDRESS`
- `PROCEEDS_RECIPIENT`
- final IPFS URIs for `CONTRACT_URI`, `ASSET_DOCUMENT_URI`, and `POLICY_URI`

## 3. Build and Test Locally

```bash
forge build
forge test -vv
```

## 4. Optional Scripted Deployment

Option A:

```bash
zsh script/deploy-testnet.sh
```

Option B:

```bash
set -a
source .env
set +a
forge script script/Deploy.s.sol:Deploy --rpc-url "$RPC_URL" --broadcast -vv
```

## 5. Post-Deployment Record

Record:

- settlement token contract address
- `SteamRevenueToken` contract address
- `PrimaryIssuancePool` contract address
- network name
- transaction hashes

These values should be recorded in the coursework report and repository README.

## 6. Optional Post-Deployment Validation Flow

1. Ensure the investor and issuer wallets both hold the selected ERC-20 settlement token.
2. Approve `PrimaryIssuancePool` to spend the investor's settlement token.
3. Purchase `SVT`.
4. Approve `SteamRevenueToken` to pull the settlement token from the issuer account.
5. Call `depositRevenue(amount, periodLabel, distributionMemo, reportURI, reportHash)` with a unique period label.
6. If you want to demonstrate a scheduled redemption window, configure `setMinimumBuybackNoticePeriod(...)` and `setBuybackWindow(...)` before activating buyback.
7. Verify `distributionAt(0)` and `claimRevenue()` in the block explorer or wallet interface.
