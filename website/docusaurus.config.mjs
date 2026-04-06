const isDev = process.env.NODE_ENV === "development";

const config = {
  title: "SVT Protocol",
  tagline: "Tokenised steam-network revenue rights with governed issuance, lifecycle controls, and auditable distribution.",
  favicon: "img/favicon.svg",

  url: isDev ? "http://localhost:3000" : "https://celiahkkd-byte.github.io",
  baseUrl: isDev ? "/" : "/ift_Blockchain_CW2/",
  trailingSlash: false,

  organizationName: "celiahkkd-byte",
  projectName: "ift_Blockchain_CW2",

  onBrokenLinks: "throw",
  onDuplicateRoutes: "throw",
  markdown: {
    hooks: {
      onBrokenMarkdownLinks: "throw"
    }
  },

  i18n: {
    defaultLocale: "en",
    locales: ["en"]
  },

  presets: [
    [
      "classic",
      {
        docs: {
          path: "docs",
          routeBasePath: "docs",
          sidebarPath: "./sidebars.mjs",
          editUrl: "https://github.com/celiahkkd-byte/ift_Blockchain_CW2/tree/main/website/"
        },
        blog: false,
        theme: {
          customCss: "./src/css/custom.css"
        }
      }
    ]
  ],

  themeConfig: {
    image: "img/svt-system-cover.svg",
    colorMode: {
      defaultMode: "light",
      disableSwitch: true,
      respectPrefersColorScheme: false
    },
    navbar: {
      title: "SVT Protocol",
      logo: {
        alt: "SVT Protocol",
        src: "img/favicon.svg"
      },
      items: [
        {to: "/", label: "Home", position: "left"},
        {type: "doc", docId: "overview/protocol-overview", label: "Overview", position: "left"},
        {type: "doc", docId: "product/asset-design", label: "Product", position: "left"},
        {type: "doc", docId: "lifecycle/product-lifecycle", label: "Lifecycle", position: "left"},
        {type: "doc", docId: "architecture/system-architecture", label: "Architecture", position: "left"},
        {type: "doc", docId: "contracts/contracts-api", label: "Contracts", position: "left"},
        {type: "doc", docId: "deployment/deployment-and-validation", label: "Deployment", position: "left"},
        {type: "doc", docId: "tooling/tooling-and-interaction-guide", label: "Tooling", position: "left"},
        {
          href: "https://github.com/celiahkkd-byte/ift_Blockchain_CW2",
          label: "GitHub",
          position: "right"
        }
      ]
    },
    footer: {
      style: "dark",
      links: [
        {
          title: "Protocol",
          items: [
            {label: "Product / Asset Design", to: "/docs/product/asset-design"},
            {label: "Lifecycle", to: "/docs/lifecycle/product-lifecycle"},
            {label: "Architecture", to: "/docs/architecture/system-architecture"}
          ]
        },
        {
          title: "Reference",
          items: [
            {label: "Contracts / API", to: "/docs/contracts/contracts-api"},
            {label: "Deployment and Validation", to: "/docs/deployment/deployment-and-validation"},
            {label: "Maintainer Note", to: "/docs/appendix/maintainer-note"}
          ]
        },
        {
          title: "Repository",
          items: [
            {label: "Foundry Project", href: "https://github.com/celiahkkd-byte/ift_Blockchain_CW2"},
            {label: "Metadata Sources", href: "https://github.com/celiahkkd-byte/ift_Blockchain_CW2/tree/main/metadata"},
            {label: "Deployment Scripts", href: "https://github.com/celiahkkd-byte/ift_Blockchain_CW2/tree/main/script"}
          ]
        }
      ],
      copyright: `Copyright ${new Date().getFullYear()} SVT Protocol Documentation`
    },
    prism: {
      additionalLanguages: ["solidity", "bash", "json"]
    }
  }
};

export default config;
