# Owner-Led Deployment Quick-Start

This is the shortest execution-oriented runbook for the **owner-led** (single-wallet)
deployment path using Foundry. For the governed (timelock + multisig) path, see
[governed-operator-guide.md](governed-operator-guide.md).

## Prerequisites

- `zsh`, `forge`, `cast`, and `curl` installed
- A funded wallet on Ethereum Sepolia (or local Anvil)
- An existing ERC-20 settlement token on the target network

## 1. Prepare Metadata

Edit the JSON files in `metadata/`:

| File                        | Maps to `.env` variable         |
|-----------------------------|----------------------------------|
| `metadata/contract.json`    | `CONTRACT_URI`                   |
| `metadata/asset.json`       | `ASSET_DOCUMENT_URI`             |
| `metadata/policy.json`      | `POLICY_URI`                     |
| `metadata/market-access.json` | `TRANSFER_VENUE_POLICY_URI` and `MARKET_POLICY_URI` |

Upload to IPFS (or any content-addressed store), then paste the resulting URIs
into `.env`.

`.env.example` includes example published URIs for the current demo metadata
package. If you revise the metadata or want a fresh deployment package, upload
the edited source files and replace those URIs before deployment.

If a previous deployment failed after any on-chain activity started, prefer a
clean redeployment over patching the old run. The shortest restart sequence is
documented in [`redeployment-checklist.md`](redeployment-checklist.md).

## 2. Configure Environment

```bash
cp .env.example .env
```

Fill in at minimum:

| Variable                  | What it is                                       |
|---------------------------|--------------------------------------------------|
| `RPC_URL`                 | Testnet RPC endpoint                             |
| `PRIVATE_KEY`             | Deployer wallet private key (0x-prefixed, 64 hex)|
| `SETTLEMENT_TOKEN_ADDRESS`| Existing ERC-20 on the target network            |
| `TREASURY_ADDRESS`        | Wallet that holds initial SVT inventory           |
| `PROCEEDS_RECIPIENT`      | Wallet that receives primary-sale proceeds        |
| `REVENUE_OPERATOR`        | Address allowed to deposit revenue                |
| `RESIDUAL_REVENUE_RECIPIENT` | Address that receives the residual revenue share |
| `TOKEN_INITIAL_SUPPLY`    | Fixed supply in smallest unit (e.g. 1e24)        |
| `SALE_INVENTORY`          | Inventory released to PrimaryIssuancePool        |
| `TOKEN_PRICE`             | Price per token in settlement-token smallest unit|
| `REQUIRED_CLAIM_RESERVE_FLOOR` | Claim-support floor used by distress logic |
| `REQUIRED_BUYBACK_RESERVE_FLOOR` | Buyback-support floor used by distress logic |
| `MIN_CLAIM_RESERVE_COVERAGE_BPS` | Minimum claim coverage ratio before Distress |
| `MIN_BUYBACK_RESERVE_COVERAGE_BPS` | Minimum buyback coverage ratio before Distress |
| `MAX_REPORTING_DEFAULTS`  | Number of defaulted periods tolerated before Distress |
| `DISTRESS_CURE_PERIOD`    | Seconds allowed to cure Distress before Liquidation |
| `CONTRACT_URI`            | IPFS URI for contract.json                       |
| `ASSET_DOCUMENT_URI`      | IPFS URI for asset.json                          |
| `POLICY_URI`              | IPFS URI for policy.json                         |
| `TRANSFER_VENUE_POLICY_URI` | IPFS URI for market-access.json                |
| `MARKET_POLICY_URI`       | Same as above unless split                       |

## 3. Validate

`PRIVATE_KEY` must keep the `0x` prefix in this repository. The owner-led
deploy script and the preflight helpers pass it directly into Foundry / `cast`
as a hex private key, so the expected format is:

```env
PRIVATE_KEY=0x<64_hex_characters>
```

```bash
zsh script/preflight-owner-led-testnet.sh
```

This checks:

- `zsh`, `forge`, `cast`, and `curl`
- `.env` completeness and placeholder rejection
- RPC reachability
- settlement-token contract code presence on the selected network
- deployer native balance
- optional settlement-token balance threshold
- local build and full test suite
- distress/liquidation threshold configuration completeness

Fix any failures before deploying.

## 4. Deploy

```bash
zsh script/deploy-testnet.sh
```

This now runs the same preflight first, then broadcasts `script/Deploy.s.sol`
to the configured RPC using `--slow --broadcast -vv`. On success, the console
prints a clean address summary and the broadcast record path.

This lifecycle/distress upgrade should be treated as a fresh deployment. If an
older Sepolia rollout exists, prefer redeploying the full module suite rather
than trying to retrofit only the controller parameters.

## 5. Verify

After deployment, confirm:

- Token name, symbol, and total supply match expectations.
- Treasury holds the expected inventory.
- PrimaryIssuancePool is funded with `SALE_INVENTORY`.
- RevenueDistributor is bound to the token
  (`proposeRevenueDistributor` + `acceptTokenBinding`).
- Settlement token address is correct on all modules.
- Metadata URIs are set on the token contract.
- `SystemEmergencyController` is the lifecycle controller for the token, pool,
  distributor, buyback vault, secondary venue, market risk controls, and
  matching engine.
- Distress thresholds on `SystemEmergencyController` match the values in `.env`.

## 6. Operate

| Action                     | How                                                 |
|----------------------------|-----------------------------------------------------|
| Purchase SVT               | Buyer approves settlement token, calls `pool.purchase(...)` |
| Deposit revenue            | Operator calls `distributor.depositRevenue(...)`     |
| File obligation/report     | Operator calls `distributor.schedulePeriodObligation(...)` then `distributor.filePeriodReport(...)` |
| Claim revenue              | Holder calls `distributor.claimRevenue()`            |
| Create secondary listing   | Holder approves venue, calls `venue.createListing(...)` |
| Fund buyback               | Owner calls `vault.fundBuybackReserve(...)`          |
| Open buyback window        | Owner calls `vault.setBuybackWindow(...)`            |
| Redeem via buyback         | Holder calls `vault.redeemToBuyback(...)`            |

## Where to Look When Something Fails

| Symptom                        | Check                                         |
|--------------------------------|-----------------------------------------------|
| `forge build` fails            | Solidity version, import paths                |
| `forge test` fails             | Test output, `forge test -vvv --offline` for traces; use `--offline` first on constrained macOS runners |
| Deploy script fails at env     | `.env` completeness, placeholder detection    |
| Deploy reverts on-chain        | RPC URL, wallet balance, constructor args     |
| Revenue claim returns 0        | Distributor binding, eligible supply > 0      |
| Buyback reverts                | Reserve balance, window timing, notice period |
