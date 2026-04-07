---
title: Maintainer Note
description: How the documentation system is structured and regenerated.
---

# Maintainer Note

This website is the primary human-readable documentation layer for the repository.

## Structure

- `website/docs/` holds curated narrative pages.
- `website/docs/contracts/api/` is generated automatically.
- `website/scripts/generate-contract-docs.mjs` runs `forge doc`, transforms the generated markdown, and emits the Docusaurus-ready contract pages.
- `website/sidebars.js` defines the information architecture.

## Normal Maintenance Flow

1. Update Solidity and NatSpec in `contracts/`.
2. Update curated narrative pages in `website/docs/` when the product explanation changes.
3. From `website/`, run:

```bash
npm install
npm run docs:generate
npm run build
```

## Rule For Generated Pages

Do not edit the generated contract pages directly. Treat them as build artifacts derived from Solidity.

If a generated page reads poorly, improve the NatSpec in the source contract instead.
