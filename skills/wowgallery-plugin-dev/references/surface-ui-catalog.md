# WowGallery Declarative Surface UI Catalog (ViewSpec v1 · 2D Only)

- Limits enforced by host `SurfaceSpecValidator`: `schemaVersion === 1`, `maxNodes <= 500`, `maxDepth <= 8`.
- Semantic tones (no raw hex colors): `default | accent | muted | danger`.

## Whitelisted Nodes
- **Headers (`layout.header`)**: `filter_bar`, `search_header`, `tabs`.
- **Containers**: `section` (`title`, `moreLabel?`, `moreAction?`, `child`), `horizontal_rail`, `grid`, `masonry_grid`, `list`, `banner_carousel` (2D).
- **Display**: `media_card`, `hero_header`, `stat_row`, `tag_cloud`, `markdown_block`, `notice_banner`.
- **Forms**: `form` containing `text_input`, `select`, `switch`, `submit_button`.

## Whitelisted Actions (`ActionSpec`)
- `open_detail` / `open_reader` / `open_player` (`itemId`)
- `navigate_surface` (`surfaceId`, `params?`)
- `dispatch` (`event`, `payload?`) -> invokes `onAction()` returning `{ view?, appendItems?, patchState?, action? }`
- `open_web_auth` (`url: https://...`, `cookieOrigins?`) -> isolated host WebView login + auto surface reload
- `toast` (`message`, `tone?`)
- `confirm` (`title`, `message`, `onConfirm`)

## Host Unified Template Conventions
- **Top Search & Chrome**: Host pages (Library, Creators, Downloads, Host Settings, Source Settings, Gallery History/Blocking) render the unified pill search bar directly in the top bar; source switching is handled globally by the edge-docking Floating Source Orb.
- **Inline Quick Filters**: In `SourceBrowser`, compact 2–4 option remote `select` filters are automatically promoted into the inline pill rail below the top bar (set `placement: "sheet"` to keep a filter inside the secondary sheet).
- **Settings Grouping**: `SourceSettings` filters fields/entries inline from the top bar and groups declared settings cleanly into `account`, `search`, `connection`, `content`/`download`/`plugin`, and `display`/`reader`/`sharing`/`video`.
- **Image Search**: Embedded image-search plugins only (`category: "image_search"` with structured results); never emit external web-link redirects.
- **Hero & Shared-Element Continuity**:
  - `media_card`: Emit a stable, unique `itemId` within the surface and explicit `cover.aspectRatio` so `open_detail` / `navigate_surface` transitions avoid duplicate-tag collisions and aspect-ratio jumps.
  - `hero_header`: Bind a stable entity target for `navigate_surface` continuity (e.g., creator/collection pages).
  - `search_header`: Aligns semantically with the host `WowSearchHero` capsule morph; do not draw a competing top-bar search box or custom animation chrome.
  - Strictly 2D only and compliant with `MediaQuery.disableAnimationsOf(context)` (reduced motion).
