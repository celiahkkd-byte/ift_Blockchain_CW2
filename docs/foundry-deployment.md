# Foundry Supplementary Workflow

This guide is optional. It supports local verification and scripted deployment,
but it is not the primary coursework demonstration path. The recommended
submission flow remains Remix with MetaMask on Sepolia.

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

Populate:

- `RPC_URL`
- `PRIVATE_KEY`
- `SETTLEMENT_TOKEN_ADDRESS`
- `TREASURY_ADDRESS`
- `PROCEEDS_RECIPIENT`
- `REVENUE_OPERATOR`
- `RESIDUAL_REVENUE_RECIPIENT`
- final IPFS URIs for `CONTRACT_URI`, `ASSET_DOCUMENT_URI`, `POLICY_URI`, and
  `MARKET_ACCESS_URI`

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

The scripted deployment now creates:

- `SteamRevenueToken`
- `PrimaryIssuancePool`
- `RevenueDistributor`
- `BuybackVault`
- `SecondaryMarketManager`
- `SteamRevenueAnalytics`

Note: the script only auto-releases sale inventory if `TREASURY_ADDRESS` is the
same wallet as the broadcast deployer. Otherwise the designated treasury wallet
must later call `releaseTreasuryInventory(...)` directly.

## 5. Post-Deployment Record

Record:

- settlement token contract address
- `SteamRevenueToken` contract address
- `PrimaryIssuancePool` contract address
- `RevenueDistributor` contract address
- `BuybackVault` contract address
- `SecondaryMarketManager` contract address
- `SteamRevenueAnalytics` contract address
- network name
- transaction hashes

## 6. Optional Post-Deployment Validation Flow

1. Ensure the investor and issuer wallets both hold the selected settlement
   token.
2. Call `proposeRevenueDistributor(...)` on the token.
3. Call `acceptTokenBinding()` on the distributor.
4. Optionally set `RevenueDistributor.secondaryMarketAdmin` to the deployed
   `SecondaryMarketManager` if you want the manager contract to control venue
   exclusions.
5. Optionally call `lockRevenueDistributor()` on the token after verification.
6. Release sale inventory from treasury into `PrimaryIssuancePool`.
7. Approve `PrimaryIssuancePool` to spend the investor settlement token.
8. Purchase `SVT`.
9. Approve `RevenueDistributor` to pull settlement tokens from the issuer or
   operator wallet.
10. Call `depositRevenue(...)` or `depositGrossRevenue(...)` with a unique period
   label.
11. The first successful revenue deposit auto-locks the distributor binding if
    it was not locked manually.
12. Optionally configure a supported AMM or venue through
    `SecondaryMarketManager.configureVenue(...)`.
13. Call `claimRevenue()` from a holder wallet.
14. If you want to demonstrate redemption, configure `BuybackVault`, fund the
    reserve, approve it to burn `SVT`, and call `redeemToBuyback(...)`.
