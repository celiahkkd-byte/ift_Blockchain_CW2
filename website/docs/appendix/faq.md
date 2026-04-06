---
title: FAQ
description: Short answers to likely reviewer and maintainer questions.
---

# FAQ

## Is SVT tokenising the physical steam asset?

No. It tokenises a defined economic claim on a revenue pool associated with that asset.

## Why is the token an ERC-20 instead of an NFT?

Because each unit represents the same pooled revenue-right exposure. The economics are fungible rather than individually unique.

## Why are IPFS metadata files used if this is not an NFT project?

To publish contract-level and policy disclosures in a content-addressed form, not to create NFT-style wallet rendering.

## Why is Foundry the formal deployment path when Remix is also used?

Because the protocol requires scripted deployment, bootstrap wiring, and validation across fourteen contracts. Remix is retained as a live inspection and demonstration layer, not as the deployment mechanism.

## Are the contract reference pages handwritten?

No. They are regenerated from the latest Solidity source and NatSpec.

## Does the protocol support failure states explicitly?

Yes. The lifecycle defines four protocol states — Normal, Distress, Liquidation, and Closed — with threshold-based transitions and dedicated liquidation accounting.
