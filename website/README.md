# SVT Protocol Website

This directory contains the Docusaurus documentation site for the SVT protocol.

## What Lives Here

- `docs/`: curated narrative pages
- `docs/contracts/api/`: generated Solidity reference pages
- `docs/_diagrams/`: protocol diagrams stored as `*.drawio.svg` so the same file can be displayed by Docusaurus and re-opened in draw.io/diagrams.net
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

The protocol diagrams now use a single-file workflow:

- each diagram is stored in `docs/_diagrams/` as `*.drawio.svg`
- Docusaurus displays that exact file directly
- you should edit that exact file in draw.io / diagrams.net instead of maintaining a separate source copy

Important:

- the current files were produced in-repo as SVG diagrams and then moved into the `*.drawio.svg` workflow
- after you open one in draw.io and re-save it as SVG with "Include a copy of my diagram" enabled, it becomes a true editable draw.io SVG source file
- from that point onward, the same file is both the source and the displayed website asset

Recommended edit flow:

```text
1. Open draw.io / diagrams.net
2. Import the target *.drawio.svg file from website/docs/_diagrams/
3. Adjust the diagram
4. Export as SVG
5. Enable "Include a copy of my diagram"
6. Save back to the same *.drawio.svg path
```

After saving over the same file, refresh the docs site and the updated diagram will appear immediately. There is no second SVG file to overwrite elsewhere.
