---
title: Deployment and Validation
description: Engineering narrative for Foundry deployment, governed bootstrap, Sepolia validation, and Remix-based demonstration.
---

# Deployment and Validation

The formal deployment path for SVT is **Foundry**. The project is a governed, multi-module protocol with bootstrap wiring, validation gates, and lifecycle thresholds that need to be applied repeatably.

## Foundry Is The Real Deployment Toolchain

The repository includes scripted deployment and bootstrap flows in `script/`:

- owner-led Sepolia or local deployment through `Deploy.s.sol`
- governed deployment through `DeployGovernedSystem.s.sol`
- governed queue and execute flows for timelock bootstrap
- governance posture verification
- bootstrap consistency validation
- release-readiness summary scripts

This matters because a multi-module protocol deployment needs repeatable state wiring across all contracts.

## How Remix Fits The Workflow

Remix serves as an **inspection and demo layer**:

- attach to deployed contracts
- inspect state and view functions
- demonstrate user or admin flows live
- provide classroom-friendly interaction evidence

The formal deploy-and-validate posture still comes from Foundry scripts and tests.

## Governed Rollout Narrative

The governed path expresses the project's intended production posture:

- `CoreTimelock` owns the core modules from genesis
- `RoleManager` centralises roles instead of duplicating them per contract
- `MigrationCoordinator` and venue policy modules are wired during bootstrap
- `SystemEmergencyController` is assigned as lifecycle controller and emergency guardian where relevant
- timelock owner-bypass is expected to be disabled after bootstrap

That makes governance part of the deployed architecture rather than a footnote.

## Sepolia Validation Flow

The repository's validation story is built around several layers:

### 1. Local Validation

- `forge build --offline`
- `forge test -q --offline`
- `zsh script/validate-clean.sh`

`--offline` is the repository default for local validation. It avoids
unnecessary external lookups during test runs and keeps the validation path
stable in constrained macOS runners. If a sandboxed runner compiles
successfully and then panics inside Rust's `system-configuration` crate after
an `evm::traces::external` warning, that is an environment-level tooling issue
rather than a Solidity failure; re-run with `--offline` first.

### 2. Governed Release Gates

- governance posture verifier
- governed bootstrap validator
- readiness summary
- dedicated workflow tests for governed bootstrap and lifecycle interactions

### 3. Demonstration Validation

On Sepolia or in a classroom-style demo, the project demonstrates:

- deployment of the major module stack
- deployment through owner-led or governed paths depending on the demonstration objective
- token-to-distributor binding
- treasury inventory release into sale inventory
- primary purchase flow
- revenue reporting and deposit
- holder claims
- optional secondary listing or signed-order trading path
- optional buyback reserve funding and redemption
- lifecycle-aware emergency or distress posture if included in scope

## What Has Been Tested Successfully

The maintained Foundry suite covers the full protocol surface. The tests exercise:

- token supply, treasury, pause, burn, and allowlist-adjacent controls
- primary issuance pricing and proceeds flow
- revenue deposits, reports, claims, and supply exclusions
- buyback reserve logic and redemption windows
- venue registration and secondary-market flows
- signed-order validation, matching, and settlement routing
- governance posture, timelock execution, and governed bootstrap
- migration coordination
- threshold-based distress, liquidation, closure, and stateful lifecycle invariants

## Validation Positioning

The project's deployment and validation posture:

- Foundry-based protocol deployment and scripted bootstrap
- demonstrated on Sepolia
- inspectable in Remix through interface attachment files
- evidenced through scripts, contract state, transactions, and validation workflows
