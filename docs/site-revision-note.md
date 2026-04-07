# Site Revision Note

Date: 2026-04-05

## Summary

This note records the content revisions made to the SVT project website and related documentation as part of the documentation alignment and quality revision pass.

---

## Files Changed

### 1. `website/docs/product/asset-design.md` — Major rewrite

**Why:** The previous "Why This Asset Is Suitable For Tokenisation" section was a generic list of tokenisation benefits that could apply to almost any asset. It did not analyse the specific characteristics of the steam-network revenue-right itself.

**What changed:**
- Rewrote the tokenisation rationale as a structured 3-step analysis: (1) asset characteristics, (2) why those characteristics make the asset suitable, (3) resulting specific benefits
- Removed the defensive section heading "Why This Is Not An NFT Model" and replaced it with a positive framing: "Why The Protocol Uses An ERC-20 Fungible Token Structure"
- Removed the phrase "The protocol does not claim to tokenise the physical steam network itself" — the positive explanation of what is tokenised makes the scope clear without requiring a negative disclaimer
- Renamed the "Limitations And Realism" section to "Design Boundaries" and removed "production-aware prototype" framing; the boundaries are now stated factually
- Updated the page description frontmatter to reflect the new structure

---

### 2. `website/docs/lifecycle/product-lifecycle.md` — Intro paragraph rewritten

**Why:** The opening sentence "It is not a full operating model for the physical steam-network asset" is a prominent negative statement at the beginning of the lifecycle explanation.

**What changed:**
- Replaced with a positive statement of what the lifecycle covers: issuance, transfer, reporting, claims, distress, liquidation, closure, and redemption
- The scope boundary (protocol governs the token layer, physical business is off-chain) is now stated as a factual structural description rather than a disclaimer

---

### 3. `website/docs/architecture/system-architecture.md` — Final section minor edit

**Why:** The "Why The Architecture Matters" section said "the product reads like a coherent protocol rather than a classroom ERC-20 example" — defensive framing that implies insufficiency rather than explaining the design's actual strengths.

**What changed:**
- Replaced with a positive statement of the modular design's goals: inspectable layers, independent reasoning per module, and full lifecycle coverage

---

### 4. `website/src/pages/index.js` — Hero headline updated

**Why:** The hero headline "presented as a protocol site rather than a coursework file tree" is self-referential and defensive.

**What changed:**
- Replaced with: "Tokenised revenue-right infrastructure for an industrial steam-network revenue pool." — a direct, positive description of what the project is

---

### 5. `website/docs/tooling/foundry-deployment-path.md` — Substantial expansion

**Why:** The previous page explained why Foundry is used and what it covers, but contained no actual deployment steps. A non-specialist reader could not follow the deployment process from this page alone.

**What changed:**
- Added a full step-by-step workflow: metadata URI preparation, `.env` population with a reference table of all required variables, local build and test, owner-led and governed deployment commands, bootstrap queue and execute sequence, deployed address extraction, post-deployment validation, and an explanation of why protocol upgrades require redeployment
- The content is derived from `docs/foundry-deployment.md` and presented in a reader-facing format

---

### 6. `website/docs/tooling/remix-inspection-layer.md` — Substantially expanded

**Why:** The previous page listed steps at a high level without enough detail for a non-specialist to follow.

**What changed:**
- Added a full workflow: how to load interface files from `contracts/remix/`, how to compile, how to switch MetaMask to Sepolia, how to switch the Remix environment to Injected Provider, and how to attach using `At Address`
- Added a complete table mapping each interface file to its deployed contract
- Added a specific list of inspection targets with function names grouped by module
- Clarified the demo workflow: Foundry → Remix → Etherscan

---

### 7. `website/docs/tooling/metamask-wallet-interaction.md` — Substantially expanded

**Why:** The previous page explained what MetaMask is used for but did not give steps for switching networks, importing tokens, or using MetaMask in the demo context.

**What changed:**
- Added step-by-step instructions for switching to Sepolia (including manual network configuration)
- Added step-by-step instructions for importing SVT as a custom ERC-20 token by contract address
- Added a description of what a signed interaction looks like from MetaMask's perspective
- Added a table showing how MetaMask, Remix, Foundry, and Etherscan divide responsibilities
- Expanded the explanation of why ERC-20 tokens do not render as NFT image cards

---

### 8. `website/docs/tooling/pinata-ipfs-and-contract-metadata.md` — Substantially expanded

**Why:** The previous page explained the role of each metadata file but did not explain how to actually publish them or how the CIDs flow into deployment.

**What changed:**
- Added step-by-step workflow: edit source files → upload to Pinata → paste CIDs into `.env` → deploy (URIs wired on-chain automatically)
- Added explanation of the image-first upload order (image CID must be in `contract.json` before that file is uploaded)
- Added a verification procedure: call `contractURI()` on-chain, retrieve the IPFS content, compute the CID locally, confirm match
- Clarified why this metadata layer exists in an ERC-20 project as a disclosure function rather than an NFT display function

---

### 9. `website/docs/tooling/etherscan-verification.md` — Substantially expanded

**Why:** The previous page described what Etherscan shows and which transactions matter, but did not give a step-by-step inspection workflow.

**What changed:**
- Added a step-by-step workflow: finding a contract page, reading contract state through the Read Contract tab, inspecting a transaction hash (status, logs, decoded input, internal transactions)
- Added a reference table of specific read functions and which contracts to call them on
- Added a table of the key transaction categories and why each matters for the demonstration record
- Added the `forge verify-contract` command for source verification
- Added a four-tool summary table clarifying how Foundry, Remix, MetaMask, and Etherscan divide evidence responsibilities
- Added explanation of why Etherscan is more authoritative than wallet displays for multi-contract interactions

---

### 10. `docs/foundry-deployment.md` — Opening paragraphs updated

**Why:** The file opened with "This guide is optional. It supports local verification and scripted deployment, but it is not the primary coursework demonstration path. The recommended submission flow remains Remix with MetaMask on Sepolia." This framing is outdated: the current project position is that Foundry is the authoritative deployment path and Remix is the inspection layer.

**What changed:**
- Updated the title from "Foundry Supplementary Workflow" to "Foundry Deployment Workflow"
- Replaced the "optional / Remix-first" opening with a clear statement that Foundry is the authoritative deployment and validation toolchain, and that the Remix interface files serve post-deployment inspection

---

### 11. Additional negative-framing and rendering fixes (second pass)

**What changed:**
- `website/docs/appendix/faq.md` — removed backticks around Normal/Distress/Liquidation/Closed state names to fix broken inline rendering; changed "if Remix is documented" to "when Remix is also used" for clarity
- `website/docs/overview/protocol-overview.md` — removed "The project does not claim to move a physical steam network on-chain" and "It replaces the older experience of jumping between scattered Markdown notes"; removed "includes more than a minimal token-sale demo"
- `website/docs/deployment/deployment-and-validation.md` — removed "not Remix" contrast, renamed "Why Remix Still Exists" to "How Remix Fits The Workflow", removed "rather than a reduced subset" and "stronger engineering narrative" self-comparison
- `website/docs/tooling/tooling-and-interaction-guide.md` — removed "SVT is not only a codebase" and "has moved beyond a code-only submission"
- `website/src/pages/index.js` — updated product card description ("where the realism limits sit" → "how the product is structured"); rewrote design premise band heading and paragraph to remove "not the physical steam-network asset itself" and "They do not receive legal title"
- `website/docs/tooling/pinata-ipfs-and-contract-metadata.md` — renamed "What This Does Not Do" section to "How Wallets Display The Metadata"
- `website/docs/tooling/metamask-wallet-interaction.md` — renamed "Why SVT Does Not Appear As An NFT Image Card" section to "How MetaMask Renders ERC-20 Tokens"

---

## What Was Not Changed

- Visual design and CSS
- Sidebar navigation structure (existing structure is consistent with the revised content)
- Auto-generated contract API reference pages (these are regenerated from Solidity source)
- Appendix files other than FAQ (glossary, validation references, metadata references, maintainer note)
- `docs/architecture.md`, `docs/product-spec.md`, and other root-level design documents (these are source-of-truth design references; the website pages draw from them)
- Contract source files
- Deployment scripts

---

## Consistency Review Notes

The following observations were made during the review pass:

1. **Code alignment**: the website content is consistent with the current contract interfaces. No contract names, function names, or event names were found to be obsolete.

2. **Lifecycle model**: the four-state lifecycle (Normal → Distress → Liquidation → Closed) and the trigger families described in the website match `SystemEmergencyController.sol` and `docs/protocol-distress-design.md`.

3. **Inventory states**: the four inventory states (treasury, sale-pool, circulating, burned) described in the website match the token contract model.

4. **Metadata URIs**: the five on-chain URI fields (`contractURI`, `assetDocumentURI`, `policyURI`, `transferVenuePolicyURI`, `marketPolicyURI`) and their mapping to the four metadata files are consistent between the website, `docs/foundry-deployment.md`, and the metadata JSON files.

5. **Governed bootstrap**: the bootstrap sequence described in the expanded Foundry tooling page matches the scripts in `script/` and the description in `docs/foundry-deployment.md`.
