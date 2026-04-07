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

The reason is operational and grounded in current code constraints:

- the owner-led path already deploys the same 12-module product and market
  stack used for full lifecycle demonstration, so governance infrastructure is
  not required to demonstrate the protocol surface itself
- the governed path is not a single-phase deployment in the current repo: after
  `DeployGovernedSystem.s.sol`, the system still requires a separate bootstrap
  sequence before role wiring, venue registration, emergency wiring, and
  threshold configuration reach their intended governed state
- the governed path requires `TIMELOCK_OWNER` to be a contract address with
  deployed code, not a plain EOA, so it depends on an external multisig or
  equivalent smart-wallet setup existing before deployment begins
- the governed path also enforces a minimum timelock delay of `1 hours`, so it
  cannot be reduced to an immediate single-step default rollout
- after bootstrap, `CoreTimelock.disableOwnerBypass()` must still be executed
  separately before the intended final governance posture is reached

For those reasons, the governed path is implemented here as a production-style
or governance-focused rollout, but it is not the default deployment path for
the repository.

The governed full-stack path is still implemented and documented in this
repository. It is preserved for production-oriented or governance-focused
demonstrations, but it is not the default operator path in the current repo
state.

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
[docs/protocol-distress-design.md](/Users/celiawong/Desktop/BH_007blockchain_CW2/docs/protocol-distress-design.md).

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

For attachment-only inspection in Remix, use the dedicated interface layer in
`contracts/remix/`; usage and module mapping are documented in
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

## Demonstration Path (Remix + MetaMask + Sepolia)

1. Deploy `SteamRevenueToken`, `PrimaryIssuancePool`, `RevenueDistributor`,
   `BuybackVault`, `SecondaryTradingVenue`, `SystemEmergencyController`.
2. Optionally deploy `TransferVenueRegistry`, signed-order stack, analytics.
3. Bind distributor to token (`proposeRevenueDistributor` + `acceptTokenBinding`).
4. Assign `SystemEmergencyController` as pause/emergency guardian.
5. Release treasury tranche into `PrimaryIssuancePool`.
6. Execute investor purchase.
7. Create secondary listing or fill a signed order.
8. Deposit revenue with disclosure metadata.
9. Claim revenue from holder wallets.
10. Optionally fund buyback, open window, and redeem.

Detailed step-by-step: [docs/remix-deployment.md](docs/remix-deployment.md).

## Submission Evidence

| Item                            | Value                                 |
|---------------------------------|---------------------------------------|
| Testnet                         | Sepolia                               |
| Product token address           | *to be inserted after deployment*     |
| Primary sale address            | *to be inserted after deployment*     |
| Revenue distributor address     | *to be inserted after deployment*     |
| Buyback vault address           | *to be inserted after deployment*     |
| Secondary venue address         | *to be inserted after deployment*     |
| Settlement token                | Sepolia USDC or equivalent            |
| Demo flow                       | deploy → fund → purchase → list → trade → deposit → claim → buyback |

---

## Documentation Map

| Document                                     | Purpose                                      |
|----------------------------------------------|----------------------------------------------|
| [docs/product-spec.md](docs/product-spec.md) | Full product design, tokenomics, and risks   |
| [docs/architecture.md](docs/architecture.md) | Module boundaries, fund flows, lifecycle     |
| [docs/owner-led-quickstart.md](docs/owner-led-quickstart.md) | Owner-led deployment runbook |
| [docs/governed-operator-guide.md](docs/governed-operator-guide.md) | Governed deployment runbook |
| [docs/remix-deployment.md](docs/remix-deployment.md) | Remix deployment steps        |
| [docs/foundry-deployment.md](docs/foundry-deployment.md) | Foundry supplementary workflow |
| [docs/governance-posture.md](docs/governance-posture.md) | Governance baseline and recovery |
| [docs/secondary-market.md](docs/secondary-market.md) | Market design and venue policy |
| [docs/migration-playbook.md](docs/migration-playbook.md) | Module migration procedure   |
| [docs/settlement-token-policy.md](docs/settlement-token-policy.md) | Settlement-asset policy |
| [docs/emergency-matrix.md](docs/emergency-matrix.md) | Emergency posture matrix     |
| [docs/validation-checklist.md](docs/validation-checklist.md) | Self-review checklist    |
