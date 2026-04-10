# SVT Protocol Website

This directory contains the Docusaurus documentation site for the SVT protocol.

## What Lives Here

- `docs/`: curated narrative pages
- `docs/contracts/api/`: generated Solidity reference pages
- `docs/_diagrams/`: editable `*.drawio` source files plus exported `*.svg` assets
- `static/img/diagrams/`: the actual website-facing SVG assets referenced by the docs pages
- `scripts/generate-contract-docs.mjs`: turns `forge doc` output into Docusaurus-ready contract pages
- `scripts/sync-site-assets.mjs`: copies shared metadata assets into `static/` before local preview and production builds
- `src/`: homepage and theme overrides

## Normal Workflow

```bash
cd website
npm install
npm run docs:generate
npm run build
```

Local builds default to `baseUrl=/`, so the generated site can be previewed
directly without a GitHub Pages subpath. The GitHub Pages workflow overrides the
site origin and subpath explicitly through:

```bash
DOCUSAURUS_URL=https://celiahkkd-byte.github.io
DOCUSAURUS_BASE_URL=/ift_Blockchain_CW2/
```

If you need to preview the Pages-style build locally, pass those environment
variables when running `npm run build`.

The generated contract pages should not be edited directly. Improve NatSpec in `../contracts/` instead, then regenerate.

## Cover Image Workflow

The project cover graphic now has one source of truth:

- edit `../metadata/svt-system-cover.svg`
- do not manually edit `static/img/svt-system-cover.svg`
- `npm start`, `npm run build`, and `npm run serve` automatically sync the metadata copy into the Docusaurus static directory

That means the metadata upload flow and the website shell both use the same maintained source image without requiring manual double edits.

When `npm start` is running, changes to `../metadata/svt-system-cover.svg` are watched and copied into `static/img/svt-system-cover.svg` automatically. In normal local development, Docusaurus should then hot-refresh the updated image.

## Diagram Workflow

The protocol diagrams now use a paired source/export workflow:

- `docs/_diagrams/*.drawio` is the editable source file for diagrams.net / draw.io
- `docs/_diagrams/*.svg` is the exported diagram file kept alongside the source
- `static/img/diagrams/*.svg` is the website-facing asset path used by the docs pages

This means the authoritative editable source now exists in-repo for every
diagram, while the website still displays the matching SVG export.

Recommended edit flow:

```text
1. Open draw.io / diagrams.net
2. Import the target *.drawio file from website/docs/_diagrams/
3. Adjust the diagram
4. Export as SVG
5. Enable "Include a copy of my diagram" if you want the SVG export itself to remain reopenable
6. Save the export back to the matching `docs/_diagrams/*.svg` path
7. Copy the updated SVG into `static/img/diagrams/` so the site renders the new version
```

Example:

- edit `docs/_diagrams/architecture-system-map.drawio`
- export to `docs/_diagrams/architecture-system-map.svg`
- copy to `static/img/diagrams/architecture-system-map.svg`

After exporting over the matching SVG file, refresh the docs site and the
updated diagram will appear immediately.
