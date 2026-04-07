const major = Number.parseInt(process.versions.node.split(".")[0], 10);

// Docusaurus 3.x is reliable on Node 18/20/22 LTS. Node 23+ can break webpack SSR internals.
if (!Number.isFinite(major) || major < 18 || major >= 23) {
  console.error(
    [
      "",
      "Unsupported Node.js version for this website.",
      `Current: v${process.versions.node}`,
      "Required: v18, v20, or v22 (LTS).",
      "",
      "Example:",
      "  nvm install 22",
      "  nvm use 22",
      ""
    ].join("\n")
  );
  process.exit(1);
}
