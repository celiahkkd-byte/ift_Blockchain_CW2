const sidebars = {
  docsSidebar: [
    "overview/protocol-overview",
    "product/asset-design",
    "lifecycle/product-lifecycle",
    "architecture/system-architecture",
    {
      type: "category",
      label: "Contracts / API Reference",
      link: {
        type: "doc",
        id: "contracts/contracts-api"
      },
      items: [
        {
          type: "category",
          label: "Core Product Layer",
          items: [
            "contracts/api/steam-revenue-token",
            "contracts/api/primary-issuance-pool",
            "contracts/api/revenue-distributor",
            "contracts/api/buyback-vault"
          ]
        },
        {
          type: "category",
          label: "Market Layer",
          items: [
            "contracts/api/secondary-trading-venue",
            "contracts/api/signed-order-book",
            "contracts/api/matching-engine",
            "contracts/api/settlement-router",
            "contracts/api/market-risk-controls",
            "contracts/api/transfer-venue-registry"
          ]
        },
        {
          type: "category",
          label: "Governance and Operations",
          items: [
            "contracts/api/core-timelock",
            "contracts/api/role-manager",
            "contracts/api/migration-coordinator",
            "contracts/api/system-emergency-controller",
            "contracts/api/steam-revenue-analytics"
          ]
        }
      ]
    },
    "deployment/deployment-and-validation",
    {
      type: "category",
      label: "Tooling and Interaction Guide",
      link: {
        type: "doc",
        id: "tooling/tooling-and-interaction-guide"
      },
      items: [
        "tooling/foundry-deployment-path",
        "tooling/remix-inspection-layer",
        "tooling/metamask-wallet-interaction",
        "tooling/pinata-ipfs-and-contract-metadata",
        "tooling/etherscan-verification"
      ]
    },
    {
      type: "category",
      label: "Appendix / Reference",
      items: [
        "appendix/glossary",
        "appendix/metadata-and-policy-references",
        "appendix/validation-references",
        "appendix/faq",
        "appendix/maintainer-note"
      ]
    }
  ]
};

export default sidebars;
