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
