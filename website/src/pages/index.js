import clsx from "clsx";
import Layout from "@theme/Layout";
import Link from "@docusaurus/Link";
import styles from "./index.module.css";

const pathways = [
  {
    title: "Product / Asset Design",
    description: "Why steam-network revenue rights are suitable for tokenisation, what holders receive, and how the product is structured.",
    to: "/docs/product/asset-design"
  },
  {
    title: "Lifecycle",
    description: "Creation, treasury release, issuance, reporting, claims, distress, liquidation, closure, and redemption paths in one chain.",
    to: "/docs/lifecycle/product-lifecycle"
  },
  {
    title: "Architecture",
    description: "Module boundaries across token, issuance, distribution, buyback, venue, market, governance, migration, and emergency control.",
    to: "/docs/architecture/system-architecture"
  },
  {
    title: "Contracts / API",
    description: "Auto-generated Solidity reference pages produced from the latest NatSpec and source code, grouped by protocol layer.",
    to: "/docs/contracts/contracts-api"
  },
  {
    title: "Deployment and Validation",
    description: "Foundry-led deployment, governed bootstrap, Sepolia validation, and the role of Remix as an inspection layer.",
    to: "/docs/deployment/deployment-and-validation"
  },
  {
    title: "Tooling Guide",
    description: "How Foundry, Remix, MetaMask, Pinata/IPFS, and Etherscan fit together in the operational and presentation workflow.",
    to: "/docs/tooling/tooling-and-interaction-guide"
  }
];

const highlights = [
  {label: "Token Model", value: "Fixed-supply ERC-20"},
  {label: "Economic Right", value: "Steam revenue claims"},
  {label: "Lifecycle", value: "Normal -> Distress -> Liquidation -> Closed"},
  {label: "Deployment Path", value: "Foundry with governed bootstrap"}
];

export default function Home() {
  return (
    <Layout
      title="SVT Protocol"
      description="Professional documentation portal for the Steam Revenue Token protocol."
    >
      <main className={styles.page}>
        <section className={styles.hero}>
          <div className={styles.heroBackdrop} />
          <div className={styles.heroContent}>
            <div className={styles.heroCopy}>
              <p className={styles.eyebrow}>SVT Protocol Documentation</p>
              <h1>Tokenised revenue-right infrastructure for an industrial steam-network revenue pool.</h1>
              <p className={styles.lead}>
                SVT packages ring-fenced industrial steam-network revenue rights into a fixed-supply ERC-20 system with staged issuance, formal reporting obligations, revenue claims, optional buyback, secondary-market paths, and governed distress handling.
              </p>
              <div className={styles.actions}>
                <Link className="button button--primary button--lg" to="/docs/overview/protocol-overview">
                  Explore the protocol
                </Link>
                <Link className={clsx("button button--secondary button--lg", styles.secondaryButton)} to="/docs/contracts/contracts-api">
                  Open the contract reference
                </Link>
              </div>
            </div>
            <div className={styles.heroPanel}>
              <div className={styles.panelHeader}>What this site contains</div>
              <ul className={styles.panelList}>
                <li>Curated explanation of the product, lifecycle, architecture, and validation path.</li>
                <li>Auto-generated Solidity reference pages built from the latest source and NatSpec.</li>
                <li>Operational guidance for Foundry, Remix, MetaMask, Pinata/IPFS, and Etherscan.</li>
              </ul>
            </div>
          </div>
        </section>

        <section className={styles.metrics}>
          {highlights.map((item) => (
            <div key={item.label} className={styles.metricCard}>
              <span className={styles.metricLabel}>{item.label}</span>
              <strong className={styles.metricValue}>{item.value}</strong>
            </div>
          ))}
        </section>

        <section className={styles.section}>
          <div className={styles.sectionIntro}>
            <p className={styles.sectionKicker}>Primary sections</p>
            <h2>The documentation portal is split between a narrative layer and a generated contract layer.</h2>
            <p>
              The manual pages explain the product logic, operational boundaries, and deployment story. The contracts section is regenerated from Solidity so the API surface stays tied to the latest implementation rather than drifting into stale prose.
            </p>
          </div>
          <div className={styles.cardGrid}>
            {pathways.map((item) => (
              <Link key={item.title} className={styles.pathCard} to={item.to}>
                <h3>{item.title}</h3>
                <p>{item.description}</p>
                <span>Open section</span>
              </Link>
            ))}
          </div>
        </section>

        <section className={styles.band}>
          <div>
            <p className={styles.sectionKicker}>Design premise</p>
            <h2>SVT tokenises the economic product layer — a defined revenue-right structure.</h2>
          </div>
          <p>
            Holders receive a divisible claim on an identified revenue pool. The supply model, disclosure model, reporting obligations, and lifecycle design are all shaped by the nature of this economic right. The product, its rules, and its terminal states are managed on-chain through the protocol documented across this site.
          </p>
        </section>
      </main>
    </Layout>
  );
}
