---
name: wowgallery-plugin-dev
description: Use when creating, updating, testing, or packaging WowGallery js-0.1 plugins (data-only sources, sources with declarative 2D independent UI surfaces, custom loopback proxy streams, or WebView-authenticated sources) using the zero-dependency Node.js 20+ CLI.
---

# WowGallery `js-0.1` Plugin Development (`wowgallery-plugin-dev`)

Build cross-platform WowGallery plugins running inside QuickJS (Android, 32 MiB heap) and JavaScriptCore (iOS) with zero external npm dependencies.

## Workflow (4 Steps)

1. **Select a template** from `templates/js-0.1/`:
   - `data-only-gallery`: Minimal Layer 1 (`search` / `detail` / `read`).
   - `declarative-surface-source`: Layer 1 + Layer 2 independent 2D pages (`home`, `ranking`, `creator`) with `filter_bar`, `masonry_grid`, cursor pagination, and `navigate_surface`.
   - `video-proxy-protocol`: 7 `host.*` groups, `host.cache` 16 MiB LRU + `responseCacheKey`, `sm3`, batch `aesCtrDecryptBatch`, and loopback `proxy()`.
   - `web-auth-source`: `domainSlots`, `open_web_auth` isolated WebView auth, `host.cookies`, and declarative `form`.

2. **Scaffold**:
   ```sh
   cd tooling/js-sdk
   npm run create -- --template declarative-surface-source \
     --id org.example.mysrc --name "My Source" \
     --origin https://api.example.com --out ../../.tmp/my-src
   ```

3. **Author `manifest.json` & `index.js`**:
   - Set `"runtime": "js-0.1"` in `manifest.json` and bundle with `index.js` (the host `SourcePackage.decode` & `PluginRuntime` natively decode and dispatch `js-0.1` alongside legacy `d4rt`).
   - Standard ECMAScript only (never use `fetch`, `window`, `document`, `Buffer`, `fs`, `process`).
   - Declare exact `https://` origins in `permissions.network.origins` (or `domains`).
   - Keep declarative surfaces strictly 2D using whitelisted nodes and semantic tones (`default | accent | muted | danger`), `maxNodes <= 500`, `maxDepth <= 8`.
   - Follow Host Unified Template conventions:
     - Top bar uses the unified search bar across Library, Creators, Downloads, Host Settings, and Source Settings (Source Settings supports inline filtering without jumping pages).
     - Settings groups are separated cleanly (`account`, `search`, `connection`, `content`/`download`/`plugin`, `display`/`reader`/`sharing`/`video`).
     - Compact 2–4 option remote single-select filters (`type: "select"`) are auto-promoted into the `SourceBrowser` inline quick-filter pill rail; use `placement: "sheet"` only when a filter must stay inside the secondary filter sheet.
     - Source switching lives in the edge-docking Floating Source Orb (never draw a custom top-bar source switcher); image search uses embedded host engines only.
     - **Hero & Shared-Element Continuity**: Always emit stable, list-unique `itemId` / `creator.id` and accurate `cover.aspectRatio` (or media dimensions) so host Hero (`WowSearchHero`, creator avatar Hero) and shared-element transitions (`GalleryDetailTransition`, `GalleryViewerLink`, Surface `navigate_surface` / `open_detail`) fly smoothly without duplicate-tag collisions or aspect-ratio jumps. Prefer Layer 1 host templates to inherit all host Hero transitions automatically; in Layer 2 surfaces, use `search_header`, `media_card`, and `hero_header` cleanly without duplicating native chrome or adding custom animations.
   - Read `references/api-cheatsheet.md` and `references/surface-ui-catalog.md` for exact field tables.

4. **Validate, Smoke Test & Pack**:
   ```sh
   npm run validate -- ../../.tmp/my-src
   npm run smoke -- ../../.tmp/my-src --query=demo --surface=home
   npm run pack -- ../../.tmp/my-src
   ```
