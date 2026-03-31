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
- `SecondaryTradingVenue`
- `SecondaryMarketManager`
- `SystemEmergencyController`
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
- `SecondaryTradingVenue` contract address
- `SecondaryMarketManager` contract address
- `SystemEmergencyController` contract address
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
5. If `SystemEmergencyController` is deployed, confirm it has been assigned as
   the token pause guardian and the emergency guardian on the sale,
   distributor, buyback, and secondary-venue layers.
6. Optionally call `lockRevenueDistributor()` on the token after verification.
7. Release sale inventory from treasury into `PrimaryIssuancePool`.
8. Approve `PrimaryIssuancePool` to spend the investor settlement token.
9. Purchase `SVT`.
10. Approve `RevenueDistributor` to pull settlement tokens from the issuer or
   operator wallet.
11. Call `depositRevenue(...)` or `depositGrossRevenue(...)` with a unique period
    label.
12. The first successful revenue deposit auto-locks the distributor binding if
    it was not locked manually.
13. Configure `SecondaryTradingVenue` as a claim-excluded supported venue
    through `SecondaryMarketManager.configureVenue(...)`.
14. Approve `SecondaryTradingVenue` to escrow a holder listing and create a
    secondary listing.
15. Approve the settlement token to `SecondaryTradingVenue` from a second
    investor wallet and execute a secondary purchase.
16. Optionally configure an additional AMM venue through
    `SecondaryMarketManager.configureVenue(...)`.
17. Call `claimRevenue()` from a holder wallet.
18. If you want to demonstrate redemption, configure `BuybackVault`, fund the
    reserve, approve it to burn `SVT`, and call `redeemToBuyback(...)`.
19. Optional: trigger a controller posture such as
    `activateSettlementTokenIncidentPosture()` and verify the intended freeze
    pattern.
