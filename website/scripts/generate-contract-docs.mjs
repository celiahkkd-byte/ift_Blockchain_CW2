import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {execFileSync} from "node:child_process";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const siteRoot = path.resolve(__dirname, "..");
const repoRoot = path.resolve(siteRoot, "..");
const outputDir = path.join(siteRoot, "docs", "contracts", "api");

const modules = [
  {
    title: "SteamRevenueToken",
    slug: "steam-revenue-token",
    source: "contracts/SteamRevenueToken.sol",
    kind: "contract",
    section: "Core Product Layer",
    summary: "ERC-20 representation, treasury inventory release, metadata anchoring, and lifecycle-aware transfer controls."
  },
  {
    title: "PrimaryIssuancePool",
    slug: "primary-issuance-pool",
    source: "contracts/PrimaryIssuancePool.sol",
    kind: "contract",
    section: "Core Product Layer",
    summary: "Primary issuance inventory custody, pricing, purchase flow, and sale-state controls."
  },
  {
    title: "RevenueDistributor",
    slug: "revenue-distributor",
    source: "contracts/RevenueDistributor.sol",
    kind: "contract",
    section: "Core Product Layer",
    summary: "Revenue deposits, formal period obligations, claims accounting, liquidation proceeds, and holder payout logic."
  },
  {
    title: "BuybackVault",
    slug: "buyback-vault",
    source: "contracts/BuybackVault.sol",
    kind: "contract",
    section: "Core Product Layer",
    summary: "Optional reserve-backed buyback and redemption path with notice windows and migration freezes."
  },
  {
    title: "SecondaryTradingVenue",
    slug: "secondary-trading-venue",
    source: "contracts/SecondaryTradingVenue.sol",
    kind: "contract",
    section: "Market Layer",
    summary: "Custodial escrow-based listing venue for secondary trades and explicit venue inventory accounting."
  },
  {
    title: "SignedOrderBook",
    slug: "signed-order-book",
    source: "contracts/SignedOrderBook.sol",
    kind: "contract",
    section: "Market Layer",
    summary: "EIP-712 order hashing, maker signature validation, nonce invalidation, and partial-fill tracking."
  },
  {
    title: "MatchingEngine",
    slug: "matching-engine",
    source: "contracts/MatchingEngine.sol",
    kind: "contract",
    section: "Market Layer",
    summary: "Maker-taker trade execution, fee policy enforcement, and lifecycle-aware market controls."
  },
  {
    title: "SettlementRouter",
    slug: "settlement-router",
    source: "contracts/SettlementRouter.sol",
    kind: "contract",
    section: "Market Layer",
    summary: "Non-custodial token and settlement transfers for matched signed-order executions."
  },
  {
    title: "MarketRiskControls",
    slug: "market-risk-controls",
    source: "contracts/MarketRiskControls.sol",
    kind: "contract",
    section: "Market Layer",
    summary: "Settlement-asset allowlist, invalid order-class policy, fee ceilings, and market halts."
  },
  {
    title: "TransferVenueRegistry",
    slug: "transfer-venue-registry",
    source: "contracts/TransferVenueRegistry.sol",
    kind: "contract",
    section: "Market Layer",
    summary: "Venue governance, claim-exclusion policy, settlement-asset approval, and reference AMM configuration."
  },
  {
    title: "CoreTimelock",
    slug: "core-timelock",
    source: "contracts/CoreTimelock.sol",
    kind: "contract",
    section: "Governance and Operations",
    summary: "Delayed governance execution for high-risk configuration and ownership actions."
  },
  {
    title: "RoleManager",
    slug: "role-manager",
    source: "contracts/RoleManager.sol",
    kind: "contract",
    section: "Governance and Operations",
    summary: "Central role registry for admins, guardians, operators, allowlist users, and emergency delegates."
  },
  {
    title: "MigrationCoordinator",
    slug: "migration-coordinator",
    source: "contracts/MigrationCoordinator.sol",
    kind: "contract",
    section: "Governance and Operations",
    summary: "Module deprecation, successor activation, cut-off signalling, and migration freeze coordination."
  },
  {
    title: "SystemEmergencyController",
    slug: "system-emergency-controller",
    source: "contracts/SystemEmergencyController.sol",
    kind: "contract",
    section: "Governance and Operations",
    summary: "Cross-module emergency posture controller and threshold-based distress, liquidation, and closure logic."
  },
  {
    title: "SteamRevenueAnalytics",
    slug: "steam-revenue-analytics",
    source: "contracts/analytics/SteamRevenueAnalytics.sol",
    kind: "contract",
    section: "Governance and Operations",
    summary: "Read-only analytics layer for inventory, reserve coverage, policy posture, and lifecycle inspection."
  }
];

const linkMap = new Map(
  modules.map((module) => [
    `/${module.source}/${module.kind}.${module.title}.md`,
    `/docs/contracts/api/${module.slug}`
  ])
);

function rewriteLinks(markdown) {
  return markdown
    .replace(/^\[Git Source\]\((.+)\)\s*$/m, "> Source: [$1]($1)")
    .replace(/\*\*Inherits:\*\*\s*([\s\S]*?)\n\n/m, (_match, inherits) => {
      const plain = inherits.replace(/\[([^\]]+)\]\([^)]+\)/g, "`$1`");
      return `**Inherits:** ${plain}\n\n`;
    })
    .replace(/\]\((\/contracts\/[^)]+)\)/g, (full, target) => {
      const replacement = linkMap.get(target);
      return replacement ? `](${replacement})` : full.replace(target, "#");
    });
}

async function main() {
  await fs.rm(outputDir, {recursive: true, force: true});
  await fs.mkdir(outputDir, {recursive: true});

  const tmpRoot = await fs.mkdtemp(path.join(os.tmpdir(), "svt-forge-docs-"));

  try {
    execFileSync("forge", ["doc", "--out", tmpRoot, "--md"], {
      cwd: repoRoot,
      stdio: "pipe"
    });
  } catch (error) {
    const detail = error.stderr?.toString() || error.message;
    throw new Error(`forge doc failed while generating contract docs:\n${detail}`);
  }

  for (const module of modules) {
    const generatedPath = path.join(tmpRoot, "src", module.source, `${module.kind}.${module.title}.md`);
    const markdown = await fs.readFile(generatedPath, "utf8");
    const transformed = rewriteLinks(markdown).trim();
    const frontMatter = [
      "---",
      `title: ${module.title}`,
      `description: ${module.summary}`,
      `slug: /contracts/api/${module.slug}`,
      "---",
      "",
      "> Generated from the latest Solidity source via `forge doc`. Do not edit this page directly.",
      "",
      `**Module Area:** ${module.section}`,
      "",
      transformed,
      ""
    ].join("\n");

    await fs.writeFile(path.join(outputDir, `${module.slug}.md`), frontMatter);
  }
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exit(1);
});
