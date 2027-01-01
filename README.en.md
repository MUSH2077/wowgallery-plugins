<p align="center">
  <a href="https://github.com/MUSH2077/wowgallery-app"><img src="https://raw.githubusercontent.com/MUSH2077/wowgallery-app/main/client/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="96" height="96" alt="WowGallery"></a>
</p>
<h1 align="center">WowGallery Plugins</h1>
<p align="center">Source code and tools for sandboxed site adapters, reverse image search engines, and dual-track <code>js-0.1</code> / <code>d4rt</code> plugin development.</p>

<p align="center">
  <a href="PLUGIN_CONTRACT.md"><img alt="Plugin SDK 1.25.0" src="https://img.shields.io/badge/Plugin%20SDK-1.25.0-1464e5?style=flat-square"></a>
  <a href="docs/llms.txt"><img alt="Runtime d4rt + js-0.1" src="https://img.shields.io/badge/Runtime-d4rt%20%2B%20js--0.1-0d9488?style=flat-square"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugin-repo"><img alt="Signed catalog" src="https://img.shields.io/badge/Catalog-Signed-365288?style=flat-square"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugins/actions/workflows/verify.yml"><img alt="Verify" src="https://img.shields.io/github/actions/workflow/status/MUSH2077/wowgallery-plugins/verify.yml?branch=main&amp;style=flat-square&amp;label=Verify"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache--2.0-2673c9?style=flat-square"></a>
</p>

<p align="center">
  <a href="https://github.com/MUSH2077/wowgallery-app/releases/latest"><strong>Download latest stable</strong></a> &nbsp;·&nbsp;
  <a href="plugins/catalog.json"><strong>Source list</strong></a> &nbsp;·&nbsp;
  <a href="PLUGIN_CONTRACT.md"><strong>Plugin contract</strong></a> &nbsp;·&nbsp;
  <a href="docs/llms-full.txt"><strong>AI / JS-0.1 Docs</strong></a>
</p>
<p align="center"><a href="README.md">简体中文</a> · <b>English</b></p>

<p align="center">
  <img src="docs/assets/plugins-hero-banner.svg" alt="WowGallery Plugins animated hero banner" width="100%">
</p>

## How Plugins Connect to the Host

<p align="center">
  <img src="docs/assets/plugin-pipeline-animation.svg" alt="WowGallery plugin lifecycle pipeline animation" width="100%">
</p>

| Plugin Track | Role & Host Integration |
| --- | --- |
| **Content Sources (`d4rt`)** | Site auth, request signing, rate limits, media quality negotiation (DASH/MP4/Ugoira), danmaku/subtitle tracks, confirmed writes, cross-source creator discovery, and declarative navigation/settings |
| **Image Search Engines (`imageSearch`)** | Dedicated role with scoped image uploads (`imageUpload.scoped`), optional preflight, and structured result metadata |
| **Next-Gen `js-0.1` + 2D Surface** | Runs in QuickJS (Android, 32 MiB heap ceiling) / JSC (iOS) with `host.cache` 16 MiB LRU, `sm3`, batch `AES-CTR`, loopback `proxy()`, and optional Layer 2 declarative 2D pages (`renderSurface` / `onAction`) |

> See [docs/llms-full.txt](docs/llms-full.txt) for the single-file contract, [docs/llms.txt](docs/llms.txt) for quick orientation, and [skills/wowgallery-plugin-dev/SKILL.md](skills/wowgallery-plugin-dev/SKILL.md) for the AI agent skill.

## Plugin Catalog by Category

[Download the latest stable Android app](https://github.com/MUSH2077/wowgallery-app/releases/latest). Under **Assets**, choose `arm64-v8a` or, for 32-bit-only ARM devices, `armeabi-v7a`. The app includes local storage, WebDAV, and SMB.

Opt in to the [signed team catalog](https://github.com/MUSH2077/wowgallery-plugin-repo) in the app's plugin settings and confirm individual installs. The tables below reflect [available sources](plugins/catalog.json); check the signed catalog for installable packages. This source repository is not a subscription URL.

### Online Content Sources (7)

| Plugin | Capabilities | Review |
| --- | --- | --- |
| [Bilibili](plugins/bilibili/) | Video browsing & playback (DASH / MP4 fallback), danmaku/subtitles/segments, QR & WebView auth, comment image upload, following groups | [Manifest](plugins/bilibili/manifest.json) · [Provenance](provenance/bilibili.md) |
| [Pixiv](plugins/pixiv/) | Illustration & manga browsing, WebView PKCE OAuth, Ugoira metadata, public collections, series watchlist, articles, and mirror domain slot | [Manifest](plugins/pixiv/manifest.json) · [Provenance](provenance/pixiv.md) |
| [Danbooru](plugins/danbooru/) | Tag search, pools, parent/child posts, wiki/notes, three-state votes, quote replies, account blacklist compilation, and creator link discovery | [Manifest](plugins/danbooru/manifest.json) · [Provenance](provenance/danbooru.md) |
| [JMComic](plugins/jmcomic/) | Manga search, chapters and read-only comments | [Manifest](plugins/jmcomic/manifest.json) · [Provenance](provenance/jmcomic.md) |
| [PikaPika](plugins/pikapika/) | Categories, chapters and read-only comments. Access requires authorization | [Manifest](plugins/pikapika/manifest.json) · [Provenance](provenance/pikapika.md) |
| [E-Hentai](plugins/e-hentai/) | Gallery search, page navigation and read-only comments | [Manifest](plugins/e-hentai/manifest.json) · [Provenance](provenance/e-hentai.md) |
| [Wallpaper Engine](plugins/wallpaper-engine/) | Browse and search Steam Workshop. Downloads require a host with SDK 1.25.0 support and a Steam account that owns the product | [Manifest](plugins/wallpaper-engine/manifest.json) · [Provenance](provenance/wallpaper-engine.md) |

Hosts that support source display presets apply them when no user preference is set. Bilibili defaults to two columns with the title, creator, views, danmaku count and duration. Enable reply counts and publication dates in the card editor. Pixiv uses two columns, Danbooru prioritizes images, comic sources show full covers with titles, and wallpapers show previews with names. Older hosts ignore unfamiliar display hints.

### Reverse Image Search Engines (7)

| Plugin | Focus & Features | Status | Review |
| --- | --- | --- | --- |
| [AnimeTrace](plugins/animetrace/) | Identify anime characters & works with model selection and preflight | Verified | [Manifest](plugins/animetrace/manifest.json) · [Provenance](provenance/animetrace.md) |
| [trace.moe](plugins/tracemoe/) | Locate episode & timestamp from an anime frame with border-crop modes | Verified | [Manifest](plugins/tracemoe/manifest.json) · [Provenance](provenance/tracemoe.md) |
| [SauceNAO](plugins/saucenao/) | Find artwork sources via the website or a personal API key | Verified | [Manifest](plugins/saucenao/manifest.json) · [Provenance](provenance/saucenao.md) |
| [IQDB](plugins/iqdb/) | Find similar images through the web form (queued upload response) | Pending | [Manifest](plugins/iqdb/manifest.json) · [Provenance](provenance/iqdb.md) |
| [TinEye](plugins/tineye/) | Look up images with a personal API key | Pending | [Manifest](plugins/tineye/manifest.json) · [Provenance](provenance/tineye.md) |
| [Lenso](plugins/lenso/) | Find duplicates, similar & related images (inline thumbnails) | Pending | [Manifest](plugins/lenso/manifest.json) · [Provenance](provenance/lenso.md) |
| [Yandex](plugins/yandex/) | Search by image with a personal cloud project (bounded pagination) | Pending | [Manifest](plugins/yandex/manifest.json) · [Provenance](provenance/yandex.md) |

Image search sends the selected image to the chosen external service—check destination and usage rights before submitting. TinEye and Lenso send the image again on pagination. Never include personal credentials in source or test fixtures.

## Build Your First Plugin

### Track A · `js-0.1` Plugins (QuickJS / JSC, Zero-Dep Node 20+ CLI)

Scaffold from [tooling/js-sdk](tooling/js-sdk/) using [templates/js-0.1/](templates/js-0.1/) (`data-only-gallery`, `declarative-surface-source`, `video-proxy-protocol`, `web-auth-source`):

```sh
cd tooling/js-sdk
npm run create -- --template declarative-surface-source \
  --id org.example.mysrc --name "My Source" \
  --origin https://api.example.com --out ../../.tmp/my-src
npm run validate -- ../../.tmp/my-src
npm run smoke -- ../../.tmp/my-src --query=demo --surface=home
npm run pack -- ../../.tmp/my-src
```

### Track B · Dart Plugins (`d4rt` Repository Workflow)

[Fork to PR](CONTRIBUTING.md#first-plugin) · [Four starter files](examples/minimal/) · [Test with the host](CONTRIBUTING.md#host-smoke)

Use the Dart SDK bundled with the Flutter version in [.flutter-version](.flutter-version). From this checkout alone, run the commands below. After dependency resolution the example runs offline without a device, account or publisher key.

```sh
dart pub get --enforce-lockfile
dart scripts/check_example.dart
```

Look for `Still water` after the description, list, detail and failure checks. This uses a temporary directory. On a short branch, run `dart scripts/create_plugin.dart river-art` with an unused ID to create `plugins/river-art/` and register it in the source list. The example itself stays outside the published catalog.

## Local Verification

After editing inputs, run `dart scripts/build_source_plugins.dart`, review the generated changes and commit intended files. Run the following checks on a clean branch. Release regression tests use disposable test keys.

```sh
dart pub get --enforce-lockfile
python -I scripts/check_sdk_snapshot.py
dart scripts/check_example.dart
dart scripts/build_source_plugins.dart --check
dart scripts/catalog_contract.dart
dart scripts/check_release.dart
dart scripts/check_admission.dart
dart analyze scripts
git diff --exit-code
```

If you modify `tooling/js-sdk/`, `schemas/`, `sdk/`, or `templates/js-0.1/`, also run `npm test` inside `tooling/js-sdk/`.

## Review & Distribution

Review permissions, domains, data flows, SDK bounds and sign-in methods. Bump the affected plugin version when changing bytes. Never embed shared credentials. Search providers may receive submitted images. Check rights, age restrictions, service terms and privacy before use.

> [!IMPORTANT]
> Every major plugin catalog, SDK, or runtime update must review and update `README.md`, `README.en.md`, and `docs/assets/` visuals as needed. See [CONTRIBUTING.md](CONTRIBUTING.md) and [RELEASE.md](RELEASE.md).

<details>
<summary>Expand maintainer migration, mode review and unchanged-version rules</summary>

See [releases](RELEASE.md) for the independent publication workflow.

- Catalog migrations preserve generation, version floors and rollback packages. One maintainer can approve a smaller listing in a separate [L3 review](scripts/distribution/POLICY.md) after checking migration and recovery evidence. Empty listings cannot be signed.
- Team distribution requires review of each capability in every reachable mode. An unreviewed fallback, upload or write blocks the entire package. Maintainers can run `dart scripts/release_admission.dart --coverage` in the isolated review checkout to inspect gaps.
- When a plugin version stays the same, the release tool verifies the previous package and reuses its bytes after matching the manifest and entry point. Keep the previous catalog and rollback packages.

</details>

Original work is [Apache-2.0](LICENSE). See [notices](NOTICE), [contributions](CONTRIBUTING.md) and [security](SECURITY.md). Use a short-lived PR against public main. Source review, platform access, team distribution and user activation are separate decisions.

## Star History

[![MUSH2077/wowgallery-plugins · GitHub Star History](https://api.star-history.com/svg?repos=MUSH2077/wowgallery-plugins&type=Date)](https://www.star-history.com/#MUSH2077/wowgallery-plugins&Date)
