---
title: Protocol Overview
description: Orientation page for the SVT protocol site and its information architecture.
---

# Protocol Overview

SVT is a tokenised revenue-right protocol. It packages a defined share of steam-network cash flows into a fixed-supply ERC-20 structure and layers issuance, reporting obligations, revenue claims, optional buyback, secondary-market paths, governance, and lifecycle controls around that product.

This documentation portal is the primary human-readable presentation layer for the project, bringing together product explanation, architecture, lifecycle, deployment guidance, and contract reference in one place.

## What This Site Covers

- **Product / Asset Design** explains what the token represents, why the asset is suitable for tokenisation, why the model is fungible rather than NFT-based, and where the legal-economic boundaries sit.
- **Lifecycle** explains the chain from issuance preparation through claims, distress, liquidation, closure, and burn or redemption paths.
- **Architecture** explains the module map, responsibilities, and dependency boundaries across token, issuance, distribution, buyback, market, governance, migration, and emergency control layers.
- **Contracts / API Reference** is generated automatically from the latest Solidity source and NatSpec so the contract surface stays tied to the live codebase.
- **Deployment and Validation** explains the real Foundry deployment path, the governed bootstrap workflow, Sepolia validation, and the role of Remix as an interaction layer rather than the formal deployment source.
- **Tooling and Interaction Guide** explains how Foundry, Remix, MetaMask, Pinata/IPFS, and Etherscan fit together operationally.

## Source of Truth

The site is built around the current protocol implementation and maintained artifacts:

- Solidity source files in `contracts/`
- NatSpec comments in the latest contracts
- Maintained metadata and policy files in `metadata/`
- Deployment and validation scripts in `script/`
- Curated protocol pages in `website/docs/`

## Current Protocol Scope

The current protocol surface includes:

- fixed-supply ERC-20 token representation with treasury inventory control
- staged primary issuance
- revenue deposit, period obligations, report anchoring, and holder claims
- threshold-based Normal → Distress → Liquidation → Closed lifecycle control
- optional buyback and burn path
- custodial secondary venue and non-custodial signed-order market stack
- venue registration and claim-exclusion policy
- timelocked governance, role management, emergency control, analytics, and migration coordination

## Reading Strategy

If the goal is conceptual understanding, start with the Product, Lifecycle, and Architecture pages.

If the goal is deployment or demonstration, move next to Deployment and Tooling.

If the goal is contract inspection, open Contracts / API Reference. Those pages are generated from Solidity and should be treated as the authoritative contract-level reference layer.
