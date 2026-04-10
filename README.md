# Steam Revenue Token (SVT)

> Tokenised industrial steam-network revenue-right system — fixed-supply ERC-20
> with governed issuance, distribution, redemption, secondary-market layers,
> and an obligation/distress lifecycle.

<p align="center">
  <img src="metadata/svt-system-cover.svg" alt="SVT System Overview" width="800"/>
</p>

---

## Current Default Mode

The current default repository mode is **owner-led full-stack**.

This means the checked-in default runbook and `.env.example` are arranged for
the 12-module full-stack deployment through `Deploy.s.sol`, not for the
timelock-governed bootstrap path.

This default is operational rather than conceptual.

The owner-led path already deploys the same 12-module product and market stack
needed for full lifecycle demonstration. The governed path remains available,
but it is not the default because it is heavier to operate in practice:

- it usually consumes more Sepolia ETH and involves more transactions
- it depends on a pre-existing contract-based `TIMELOCK_OWNER`, such as a Safe
- it still requires bootstrap and timelock-controlled follow-up actions before
  the intended final governance posture is reached

The governed full-stack path is still implemented and documented for governance-focused demonstrations; it is simply not the
default operator path in the current repo state.

---

## Overview

This repository implements a professional ERC-20 prototype for tokenised
industrial steam-network cash-flow rights. The system is deliberately split into
representation, sale, revenue-distribution, buyback, market, and governance
layers so the product reads as a structured financial design rather than a single
monolithic token contract.

| Property          | Value                                        |
|-------------------|----------------------------------------------|
| Token             | Steam Revenue Token (`SVT`)                  |
| Standard          | ERC-20, fixed supply                         |
| Asset reference   | Steam Network Revenue Pool — Park A          |
| Issuer model      | SPV Issuer                                   |
| Settlement asset  | External ERC-20 (e.g. Sepolia USDC)          |
| Network           | Ethereum Sepolia (demonstration)             |
| Solidity          | 0.8.34 / Foundry                             |

The project should be positioned as a **production-aware prototype**, not as
finished institutional-grade market infrastructure. The repo hardens governance,
recovery, emergency, and accounting paths, but a real launch would still require
a multisig owner, a formal migration playbook, and an approved settlement-token
policy.

The current repository state includes a redeploy-required lifecycle upgrade
that adds formal issuer/operator reporting obligations and a threshold-based
`Normal -> Distress -> Liquidation -> Closed` lifecycle. The design note is at
[docs/protocol-distress-design.md](docs/protocol-distress-design.md).

---

## Documentation Site

The repository also includes a Docusaurus documentation site in `website/`.
It contains the narrative protocol pages, generated contract API reference
pages, diagrams, and the public-facing documentation homepage.

<p align="center">
  <img src="docs/screenshots/website-homepage.png" alt="SVT Protocol Documentation Site" width="900"/>
</p>

For a new computer that has just downloaded the repository, use this full
build-and-open flow:

```bash
cd /path/to/ift_Blockchain_CW2
cd website
npm install
npm run build
npm run serve
```

Requirements:

- Node.js `>=18 <23`
- `npm`

What these commands do:

- `npm install`: installs the website dependencies from `website/package.json`
- `npm run build`: rebuilds the static site and regenerates the contract API
  pages
- `npm run serve`: opens a local preview server for the generated site

After `npm run serve`, open the address shown in the terminal. Docusaurus will
usually serve the site at `http://localhost:3000/` if that port is available.

If you want a live-editing preview instead of a static build preview, run:

```bash
cd website
npm start
```

The generated contract API pages in `website/docs/contracts/api/` are rebuilt
automatically through `npm run build` and `npm start`; do not edit those
generated pages directly.

---

## System Modules

### Core Product Layer

| Module                    | Purpose                                              |
|---------------------------|------------------------------------------------------|
| `SteamRevenueToken`       | Token representation, pause, burn, treasury migration |
| `PrimaryIssuancePool`     | Primary-market sale with staged treasury release      |
| `RevenueDistributor`      | Revenue deposit, disclosure, snapshot, and claims     |
| `BuybackVault`            | Optional funded redemption with notice and window     |

### Market Layer

| Module                    | Purpose                                              |
|---------------------------|------------------------------------------------------|
| `SecondaryTradingVenue`    | Custodial escrow-and-purchase secondary listings     |
| `SignedOrderBook`          | EIP-712 hashing, signature validation, fill tracking |
| `MatchingEngine`           | Maker/taker execution, partial fills, fee checks     |
| `SettlementRouter`         | Non-custodial settlement transfer routing            |
| `MarketRiskControls`       | Settlement-asset whitelist, fee caps, trading halts  |
| `TransferVenueRegistry`   | Venue governance, claim-exclusion, AMM reference     |

### Governance and Operations Layer

| Module                        | Purpose                                          |
|-------------------------------|--------------------------------------------------|
| `CoreTimelock`                | Governed execution of high-risk owner actions    |
| `RoleManager`                 | Central admin, guardian, operator, and eligibility roles |
| `MigrationCoordinator`        | Deprecation, successor, cut-off, and freeze signalling |
| `SystemEmergencyController`   | Coordinated emergency postures across all modules |
| `SteamRevenueAnalytics`       | Optional read-only inspection helper             |

---

## What SVT Holders Receive

- Pro-rata claims on eligible net cash flows deposited into `RevenueDistributor`.
- ERC-20 transferability and wallet-based custody.
- Potential secondary-market exit if counterparties or venues exist.
- Optional access to a funded buyback / redemption path if the issuer activates
  `BuybackVault`.

## What SVT Holders Do Not Receive

- Direct legal ownership of boilers, pipes, land, or other physical assets.
- Governance control over day-to-day steam-network operations.
- Guaranteed liquidity or guaranteed future price appreciation.
- Automatic entitlement to unsold treasury inventory or sale-pool inventory.

---

## Quick Start

### Local Validation

```bash
forge build --offline
forge test -q --offline
zsh script/validate-clean.sh
```

### Deployment Paths

| Path                    | Guide                                              | When to use                                 |
|-------------------------|----------------------------------------------------|---------------------------------------------|
| **Owner-led full-stack**| [docs/owner-led-quickstart.md](docs/owner-led-quickstart.md) | Single-wallet 12-module demo or coursework  |
| **Governed full-stack** | [docs/governed-operator-guide.md](docs/governed-operator-guide.md) | Timelock + multisig rollout                 |
| **Remix**               | [docs/remix-deployment.md](docs/remix-deployment.md) | Classroom / MetaMask demo                   |

If Remix shows contract-size or full-compilation warnings when loading the
implementation contracts, the repository also provides lightweight interaction
files in `contracts/remix/`. They are useful for ABI-level inspection,
attachment, and demo flows in Remix; usage and module mapping are documented in
[docs/remix-interface-layer.md](docs/remix-interface-layer.md).

### Owner-Led Sepolia Runbook

The sequence below is the shortest owner-led full-stack deployment flow on
Sepolia. It clears old generated artifacts, rebuilds the contracts, loads `.env`
into the shell session, runs the preflight gate, broadcasts the deployment, and
then extracts the deployed contract addresses from the broadcast record.

1. Enter the repository and clear old generated deployment/build artifacts so
   the next run starts from a clean local record.

```bash
cd /Users/celiawong/Desktop/BH_007blockchain_CW2
rm -rf broadcast cache out
```

2. Rebuild the contracts before deployment.

```bash
forge build
```

3. Export `.env` into the current shell so Foundry and the wrapper scripts can
   read the deployment values.

```bash
set -a
source .env
set +a
```

4. Run the owner-led preflight checks. This validates runtime tools, required
   environment variables, RPC reachability, settlement-token visibility, wallet
   funding, and the local build/test gate.

```bash
zsh script/preflight-owner-led-testnet.sh
```

5. Run the owner-led broadcast wrapper. This executes the full deployment using
   `--broadcast --slow -vv` and then prints the address summary.

```bash
zsh script/deploy-testnet.sh
```

6. Inspect the Sepolia broadcast folder that Foundry created for `Deploy.s.sol`.

```bash
ls broadcast/Deploy.s.sol/11155111
```

7. Parse `run-latest.json` to print each created contract and its deployed
   address. `11155111` is the Sepolia chain id used in the default runbook.

```bash
python3 - <<'PY'
import json

path = "broadcast/Deploy.s.sol/11155111/run-latest.json"

with open(path, "r") as f:
    data = json.load(f)

for tx in data.get("transactions", []):
    if tx.get("transactionType") == "CREATE":
        name = tx.get("contractName", "UNKNOWN")
        addr = tx.get("contractAddress", "")
        if addr:
            print(f"{name}: {addr}")
PY
```

### Metadata and URI Mapping

The disclosure metadata source files live in `metadata/` and are intended to be
edited in-repo, uploaded to IPFS, and then wired into `.env`:

| Source file                  | `.env` variable              |
|------------------------------|------------------------------|
| `metadata/contract.json`     | `CONTRACT_URI`               |
| `metadata/asset.json`        | `ASSET_DOCUMENT_URI`         |
| `metadata/policy.json`       | `POLICY_URI`                 |
| `metadata/market-access.json`| `TRANSFER_VENUE_POLICY_URI`  |
| `metadata/market-access.json`| `MARKET_POLICY_URI`          |

The product image is at `metadata/svt-system-cover.svg`. Upload it alongside the
metadata and update the `image` field in `metadata/contract.json` with the
resulting URI.

---

## Why Tokenise This Asset

- Industrial steam-network cash-flow rights are difficult to divide into small,
  standardised units through traditional private contracting.
- Transfer and administration of this type of exposure are usually less
  efficient than wallet-based token transfer.
- Periodic revenue reporting and allocation can be opaque when handled only
  off-chain.
- Tokenisation converts the exposure into a more divisible, transferable, and
  auditable format without pretending that the physical asset itself has moved
  on-chain.

## Why This Is an FT

`SVT` is a fungible token because each unit represents the same economic claim
on the same pooled revenue stream. The product is therefore a divisible
revenue-right instrument rather than an NFT-style register of distinct assets.

---

## Core Mechanics

- Fixed supply at deployment, with no post-launch mint path.
- Explicit treasury inventory release for staged financing without changing
  `totalSupply`.
- Formal period obligations in `RevenueDistributor`, including due dates,
  report binding, compliance attestations, and default detection.
- Optional allowlist enforcement for both `SVT` transfers and primary-market
  purchases through the central `RoleManager`.
- Revenue distributions handled by a separate `RevenueDistributor`, not by the
  token contract itself.
- Buyback reserves held in a separate `BuybackVault`, not mixed with claim
  liquidity.
- Threshold-based lifecycle control for reserve coverage, reporting default,
  revenue shortfall, cure failure, and liquidation closure.
- High-risk owner actions routed through `CoreTimelock`.
- Period uniqueness, report URI / hash anchoring, and distribution snapshots in
  the revenue layer.
- Historical revenue claims remain with the pre-transfer holder.
- Two-step distributor binding: owner proposes, distributor accepts.
- Unsupported third-party token recovery uses a queued, delayed governance flow.
- `MigrationCoordinator` manages deprecation, successor, and freeze signalling.
- `SystemEmergencyController` coordinates venue, sale, distribution, buyback,
  and full-stop incident postures.
- Distress can close issuance and venue activity while preserving reporting,
  corrective deposits, and holder claims.
- Liquidation uses a dedicated liquidation-proceeds deposit and holder claim
  path rather than a borrower-collateral liquidation model.

## Inventory States

| State              | Description                                          |
|--------------------|------------------------------------------------------|
| Treasury inventory | Unreleased fixed-supply inventory held by the treasury |
| Sale-pool inventory| Tokens in `PrimaryIssuancePool`, not yet sold         |
| Circulating supply | Investor-held inventory participating in claims       |
| Burned supply      | Permanently removed through `burn` or buyback         |

## Secondary Market

Three secondary-market paths are supported:

1. **SecondaryTradingVenue** — custodial listing venue with escrow and partial fills.
2. **Signed-order stack** — `SignedOrderBook` + `MatchingEngine` + `SettlementRouter`
   + `MarketRiskControls` for non-custodial maker/taker execution.
3. **External venue support** — AMM or LP venues registered in `TransferVenueRegistry`
   with claim-exclusion so venue inventory does not absorb holder distributions.

---

## Role Assumption

The default role assumption is that the product is issued by an **SPV issuer**.

| Role                  | Responsibility                                    |
|-----------------------|---------------------------------------------------|
| `CoreTimelock`        | Owns core product modules in governed deployment  |
| `RoleManager`         | Admin, guardian, operator, bypass, eligibility     |
| `treasury`            | Holds unreleased inventory, releases sale tranches |
| `revenueOperator`     | Deposits revenue with disclosure metadata          |
| Investors             | Hold SVT, claim distributions, transfer, redeem    |

For production, the timelock owner should be a multisig or equivalent governed
wallet rather than a single EOA.

---

## Main Risks

- Off-chain enforceability risk.
- Customer concentration and operating-performance risk.
- Input-cost volatility and distributable-cash-flow risk.
- Liquidity risk and price/value divergence risk.
- Smart-contract, wallet, and operational-governance risk.
- Infrastructure risk (Ethereum, RPC, settlement tokens).
- Settlement-token compatibility risk (fee-on-transfer, rebasing, blacklist).
- Governance centralisation risk unless `owner` is a multisig.

---

## Test Suite

The Foundry test suite covers all modules:

```
forge build --offline          # compilation
forge test -q --offline        # full suite
zsh script/validate-clean.sh   # clean validation wrapper
```

`--offline` is the repository default for local validation because it avoids
unnecessary external lookups during test runs. In constrained macOS runners
such as sandboxed Codex sessions, plain `forge test` can compile successfully
and then panic inside Rust's `system-configuration` crate after emitting an
`evm::traces::external` warning. The contracts are not failing in that case;
the workaround is to rerun with `--offline`. Outside the sandbox, plain
`forge test` is expected to work normally.

If you also see:

```text
failed to flush signature cache ... ~/.foundry/cache/signatures: Operation not permitted
```

that indicates the runner cannot write to the global Foundry cache directory.
It does not mean the repository or contract code is broken. In a normal local
shell where `~/.foundry` is writable, the warning should disappear.

Test organisation:

- Token, sale, distributor, buyback, analytics, venue, signed-order, and
  emergency module tests.
- `ProductionArchitecture.t.sol` — timelock-owned deployment, role assignments,
  allowlist enforcement, migration, and emergency control.
- `SystemLifecycle.t.sol` — end-to-end lifecycle across all modules.
- `StatefulLifecycleInvariant.t.sol` — Foundry invariant tests (24 invariants).
- `AdversarialAbuse.t.sol` — governance race, halt boundary, migration cross,
  and settlement policy abuse cases.
- Fuzz coverage for inventory conservation, venue exclusion, and signed-order fills.

---

## Demonstration Path (Owner-Led Full-Stack + Remix + MetaMask + Sepolia)

1. Deploy the full 12-module owner-led stack through `Deploy.s.sol` /
   `script/deploy-testnet.sh`, then use that live deployment as the Remix
   demonstration target.
2. If Remix warns about file size or full implementation compilation friction,
   upload the lightweight interaction files from `contracts/remix/`, compile
   the required interfaces, choose **Injected Provider - MetaMask**, and use
   **At Address** to attach the already deployed contracts.
3. Confirm the live wiring: token-distributor binding, emergency-controller
   assignment, settlement-asset allowance, venue registration, and treasury
   inventory release into the primary sale pool.
4. Execute primary issuance through the primary issuance pool.
5. Demonstrate secondary transferability through the custodial venue or
   through the signed-order path, with venue-registry and market-risk checks
   still active.
6. Deposit revenue with disclosure metadata through the revenue distributor and
   claim from holder wallets.
7. Optionally fund the buyback vault, open a buyback window, redeem tokens,
   and inspect analytics or lifecycle posture through the analytics and
   emergency-controller layers.

Key module mapping for this demo flow:

- token representation and inventory control: `SteamRevenueToken`
- primary sale and treasury release: `PrimaryIssuancePool`
- revenue deposit, reporting, and holder claims: `RevenueDistributor`
- buyback / redemption path: `BuybackVault`
- custodial secondary trading: `SecondaryTradingVenue`
- signed-order secondary trading: `SignedOrderBook`, `SettlementRouter`, and `MatchingEngine`
- venue and market policy controls: `TransferVenueRegistry` and `MarketRiskControls`
- lifecycle and emergency control: `SystemEmergencyController`
- read-only posture and aggregate inspection: `SteamRevenueAnalytics`

Detailed step-by-step: [docs/remix-deployment.md](docs/remix-deployment.md).

## Submission Evidence

Current owner-led full-stack Sepolia deployment:

| Item                            | Value |
|---------------------------------|-------|
| Testnet                         | Sepolia |
| Settlement token                | Sepolia USDC `0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238` |
| SteamRevenueToken               | `0xAce6e66Eafd6754a6882E3CB4d6f44a3c10Ce8d7` |
| PrimaryIssuancePool             | `0xEf6F4B02e64256B072addA01282ea83A151314fc` |
| RevenueDistributor              | `0xb4bF09e0D004c23AD9901e66f00D0C71683E69e0` |
| BuybackVault                    | `0x776fD84305814b65E547C0916816289b4Cbf49Da` |
| TransferVenueRegistry           | `0x91d16cb1C02beC431162EC497D23903754A5913E` |
| SecondaryTradingVenue           | `0x32Ba6df0D68E89e8F5a3F9d02E9CEE1b04e93dB0` |
| SystemEmergencyController       | `0x799a103d3BA26eF7263cf0f43Ae96f7e090aa96b` |
| SignedOrderBook                 | `0x1bA4015D529f8c4Cf4C41ce22Cda419C70E83188` |
| MarketRiskControls              | `0x59bF596530a6d3EC2A0eA06E53456592e2749101` |
| SettlementRouter                | `0x3B94c5a53eCBa9A2cD97CF75C7A4F3a711d1e7a2` |
| MatchingEngine                  | `0x7582db0900cA5d94B9fA16077EA8a6BbA7388E46` |
| SteamRevenueAnalytics           | `0x1a25Df0157A8dA2f82B2b0B35Be07D7D633D1b37` |
| Demo flow                       | deploy → attach in Remix → purchase → list / fill → trade → deposit → claim → buyback / redemption |

---

## Documentation Map

| Document                                     | Purpose                                      |
|----------------------------------------------|----------------------------------------------|
| [docs/product-spec.md](docs/product-spec.md) | Full product design, tokenomics, and risks   |
| [docs/architecture.md](docs/architecture.md) | Module boundaries, fund flows, lifecycle     |
| [docs/owner-led-quickstart.md](docs/owner-led-quickstart.md) | Owner-led deployment runbook |
| [docs/governed-operator-guide.md](docs/governed-operator-guide.md) | Governed deployment runbook |
| [docs/remix-deployment.md](docs/remix-deployment.md) | Remix demo / interaction steps |
| [docs/foundry-deployment.md](docs/foundry-deployment.md) | Foundry supplementary workflow |
| [docs/governance-posture.md](docs/governance-posture.md) | Governance baseline and recovery |
| [docs/secondary-market.md](docs/secondary-market.md) | Market design and venue policy |
| [docs/migration-playbook.md](docs/migration-playbook.md) | Module migration procedure   |
| [docs/settlement-token-policy.md](docs/settlement-token-policy.md) | Settlement-asset policy |
| [docs/emergency-matrix.md](docs/emergency-matrix.md) | Emergency posture matrix     |
| [docs/validation-checklist.md](docs/validation-checklist.md) | Self-review checklist    |
