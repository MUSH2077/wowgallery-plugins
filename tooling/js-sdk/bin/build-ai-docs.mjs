#!/usr/bin/env node
/**
 * Single-source-of-truth generator for docs/llms.txt and docs/llms-full.txt.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');

const read = (rel) => fs.readFileSync(path.join(REPO_ROOT, rel), 'utf8').trim();

const manifestSchema = read('schemas/manifest.js-0.1.schema.json');
const surfaceSchema = read('schemas/surface.schema.json');
const pluginTypes = read('sdk/wowgallery-plugin.d.ts');
const surfaceTypes = read('sdk/surface.d.ts');
const surfaceTemplateJs = read('templates/js-0.1/declarative-surface-source/index.js');
const proxyTemplateJs = read('templates/js-0.1/video-proxy-protocol/index.js');

const llmsTxt = `# WowGallery Plugin SDK (js-0.1 + Declarative Surface v1)

> Dual-layer plugin contract for WowGallery:
> - Layer 1 (Required): Core data methods (search / detail / read or resolve) for unified global search, library, reader, and dual-engine player.
> - Layer 2 (Optional): Declarative 2D Independent UI Surfaces (renderSurface / onAction) rendered natively by the Flutter host with theme tokens and 2D glass shaders.

## Quickstart for AI Agents
1. Read \`docs/llms-full.txt\` or install \`skills/wowgallery-plugin-dev/SKILL.md\`.
2. Scaffold from \`tooling/js-sdk\`:
   \`npm run create -- --template declarative-surface-source --id org.example.mysrc --name "My Source" --origin https://api.example.com --out /tmp/my-src\`
3. Validate & smoke test offline with zero npm dependencies (Node.js 20+):
   \`npm run validate -- /tmp/my-src\`
   \`npm run smoke -- /tmp/my-src --query=demo --surface=home\`
4. Package:
   \`npm run pack -- /tmp/my-src\`

## Key Files
- Full single-file specification: \`docs/llms-full.txt\`
- Agent Skill: \`skills/wowgallery-plugin-dev/SKILL.md\`
- Manifest JSON Schema: \`schemas/manifest.js-0.1.schema.json\`
- Declarative Surface JSON Schema: \`schemas/surface.schema.json\`
- TypeScript Contract: \`sdk/wowgallery-plugin.d.ts\` & \`sdk/surface.d.ts\`
- Official Templates: \`templates/js-0.1/\` (data-only-gallery, declarative-surface-source, video-proxy-protocol, web-auth-source)
`;

const llmsFullTxt = `# WowGallery JS-0.1 Plugin Contract — Complete Single-File Reference

Generated from single-source schemas, TypeScript definitions, and golden templates.
Runtime: QuickJS on Android (32 MiB heap limit, timeout interrupt) & JavaScriptCore on iOS.
Rules: Standard ECMAScript only (NO window, document, fetch, XMLHttpRequest, Buffer, fs, process, or external npm packages).

---

## 1. Architecture: Data-First + Optional Declarative Surface (2D Only)
- Every data-source plugin MUST implement Layer 1 (\`search\`, \`detail\`, and \`read\` or \`resolve\`).
- Plugins MAY declare up to 12 independent 2D surfaces under \`manifest.capabilities.surfaces\` and implement \`renderSurface()\` + \`onAction()\`.
- Surfaces NEVER return HTML or raw styles; they return validated JSON ViewSpecs using semantic tones (\`default | accent | muted | danger\`), rendered natively by the Flutter host \`SurfaceRenderer\` (maxNodes <= 500, maxDepth <= 8).
- Dual-track packaging: \`.wgp\` archives with \`manifest.json\` (\`"runtime": "js-0.1"\`) + \`index.js\` are natively decoded by \`SourcePackage.decode\` and dispatched by \`PluginRuntime\` through \`JsPluginEngine\` (QuickJS on Android / JSC on iOS).
- Host unified templates:
  - Top bar renders the unified search bar across Library, Creators, Downloads, Host Settings, Source Settings (inline filter, no page jump), and Gallery History/Blocking.
  - Settings groups are cleanly separated into \`account\`, \`search\`, \`connection\`, \`content\`/\`download\`/\`plugin\`, and \`display\`/\`reader\`/\`sharing\`/\`video\`.
  - Compact 2–4 option remote \`select\` filters are auto-promoted into the \`SourceBrowser\` inline quick-filter pill rail (use \`placement: "sheet"\` to opt out).
  - Source switching uses the global edge-docking Floating Source Orb; image search uses embedded engines only.
  - **Hero & Shared-Element Continuity**: Always emit stable, list-unique \`itemId\` / \`creator.id\` and accurate \`cover.aspectRatio\` (or media dimensions) so host Hero (\`WowSearchHero\`, creator avatar Hero) and shared-element transitions (\`GalleryDetailTransition\`, \`GalleryViewerLink\`, Surface \`navigate_surface\` / \`open_detail\`) stay smooth without duplicate-tag collisions or aspect-ratio jumps. Prefer Layer 1 host templates to inherit host Hero transitions automatically; in Layer 2 surfaces, use \`search_header\`, \`media_card\`, and \`hero_header\` cleanly without duplicating native chrome or adding custom animations.

---

## 2. TypeScript Contract: \`sdk/wowgallery-plugin.d.ts\`
\`\`\`ts
${pluginTypes}
\`\`\`

---

## 3. Declarative Surface Types: \`sdk/surface.d.ts\`
\`\`\`ts
${surfaceTypes}
\`\`\`

---

## 4. Manifest JSON Schema (\`schemas/manifest.js-0.1.schema.json\`)
\`\`\`json
${manifestSchema}
\`\`\`

---

## 5. Declarative Surface JSON Schema (\`schemas/surface.schema.json\`)
\`\`\`json
${surfaceSchema}
\`\`\`

---

## 6. Golden Example A: Data Source with Declarative Independent Surfaces
\`\`\`js
${surfaceTemplateJs}
\`\`\`

---

## 7. Golden Example B: Custom Video Protocol with \`host.cache\`, SM3, Batch AES-CTR & \`proxy()\`
\`\`\`js
${proxyTemplateJs}
\`\`\`
`;

const docsDir = path.join(REPO_ROOT, 'docs');
fs.mkdirSync(docsDir, { recursive: true });
fs.writeFileSync(path.join(docsDir, 'llms.txt'), llmsTxt, 'utf8');
fs.writeFileSync(path.join(docsDir, 'llms-full.txt'), llmsFullTxt, 'utf8');

console.log(`Generated docs/llms.txt (${llmsTxt.length} chars) and docs/llms-full.txt (${llmsFullTxt.length} chars)`);
