<p align="center">
  <a href="https://github.com/MUSH2077/wowgallery-app"><img src="https://raw.githubusercontent.com/MUSH2077/wowgallery-app/main/client/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="108" height="108" alt="WowGallery"></a>
</p>
<h1 align="center">WowGallery Plugins</h1>
<p align="center">Source code and tools for illustration, video, image board and reverse image search plugins.</p>
<p align="center">
  <a href="PLUGIN_CONTRACT.md"><img alt="Dart" src="https://img.shields.io/badge/Plugin%20SDK-1.x-1464e5"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugin-repo"><img alt="Signed catalog" src="https://img.shields.io/badge/Catalog-Signed-365288"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugins/actions/workflows/verify.yml"><img alt="Verify" src="https://img.shields.io/github/actions/workflow/status/MUSH2077/wowgallery-plugins/verify.yml?branch=main&amp;label=Verify"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache--2.0-2673c9"></a>
</p>
<p align="center"><a href="https://github.com/MUSH2077/wowgallery-app/releases/latest"><strong>Download latest stable</strong></a> &nbsp;·&nbsp; <a href="plugins/catalog.json"><strong>Source list</strong></a> &nbsp;·&nbsp; <a href="PLUGIN_CONTRACT.md"><strong>Plugin contract</strong></a></p>
<p align="center"><a href="README.md">简体中文</a> · <b>English</b></p>

## Find a plugin

[Download the latest stable Android app](https://github.com/MUSH2077/wowgallery-app/releases/latest). Under **Assets**, choose `arm64-v8a` or, for 32-bit-only ARM devices, `armeabi-v7a`. The app includes local storage, WebDAV and SMB.

Opt in to the [signed team catalog](https://github.com/MUSH2077/wowgallery-plugin-repo) in the app’s plugin settings and confirm individual installs. This table lists [available sources](plugins/catalog.json). Check the signed catalog for installable packages. This source repository is not a subscription URL.

| Plugin | What it does | Review |
| --- | --- | --- |
| [Danbooru](plugins/danbooru/) | Browse by tag, manage favorites and download | [Manifest](plugins/danbooru/manifest.json) · [Provenance](provenance/danbooru.md) |
| [AnimeTrace](plugins/animetrace/) | Identify characters and works with a selected model | [Manifest](plugins/animetrace/manifest.json) · [Provenance](provenance/animetrace.md) |
| [trace.moe](plugins/tracemoe/) | Find the episode and timestamp of an anime frame | [Manifest](plugins/tracemoe/manifest.json) · [Provenance](provenance/tracemoe.md) |
| [SauceNAO](plugins/saucenao/) | Find image sources via the website or a personal API key | [Manifest](plugins/saucenao/manifest.json) · [Provenance](provenance/saucenao.md) |
| [IQDB](plugins/iqdb/) | Find similar images through the web form | [Manifest](plugins/iqdb/manifest.json) · [Provenance](provenance/iqdb.md) |
| [TinEye](plugins/tineye/) | Look up images with a personal API key | [Manifest](plugins/tineye/manifest.json) · [Provenance](provenance/tineye.md) |
| [Lenso](plugins/lenso/) | Find duplicates, similar images and related results | [Manifest](plugins/lenso/manifest.json) · [Provenance](provenance/lenso.md) |
| [Yandex](plugins/yandex/) | Search by image with a personal cloud project | [Manifest](plugins/yandex/manifest.json) · [Provenance](provenance/yandex.md) |
| [Danbooru Read](plugins/danbooru-read/) | Browse public images in read-only mode | [Manifest](plugins/danbooru-read/manifest.json) · [Provenance](provenance/danbooru-read.md) |
| [Pixiv Web](plugins/pixiv-web/) | Browse illustrations, rankings and artists through the web interface | [Manifest](plugins/pixiv-web/manifest.json) · [Provenance](provenance/pixiv-web.md) |
| [Pixiv](plugins/pixiv/) | Browse illustrations and works by artist | [Manifest](plugins/pixiv/manifest.json) · [Provenance](provenance/pixiv.md) |
| [Bilibili](plugins/bilibili/) | Browse and play videos | [Manifest](plugins/bilibili/manifest.json) · [Provenance](provenance/bilibili.md) |

Image search can send the selected image to an external service. Check the destination and usage rights before submitting. TinEye and Lenso send the image again when you request another page. Never include personal credentials in a contribution.

## Your first plugin

[Fork to PR](CONTRIBUTING.md#first-plugin) · [Four starter files](examples/minimal/) · [Test with the host](CONTRIBUTING.md#host-smoke)

Use the Dart SDK bundled with the Flutter version in [.flutter-version](.flutter-version). From this checkout alone, run the commands below. After dependency resolution the example runs offline without a device, account or publisher key.

```sh
dart pub get --enforce-lockfile
dart scripts/check_example.dart
```

Look for `Still water` after the description, list, detail and failure checks. This uses a temporary directory. On a short branch, run `dart scripts/create_plugin.dart river-art` with an unused ID to create `plugins/river-art/` and register it in the source list. The example itself stays outside the published catalog.

## Local verification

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

## Review and distribution

Review permissions, domains, data flows, SDK bounds and sign-in methods. Bump the affected plugin version when changing bytes. Never embed shared credentials. Search providers may receive submitted images. Check rights, age restrictions, service terms and privacy before use.

See [releases](RELEASE.md), [Apache-2.0](LICENSE), [notices](NOTICE), [contributions](CONTRIBUTING.md) and [security](SECURITY.md).

Catalog migrations preserve generation, version floors and rollback packages. One maintainer can approve a smaller listing in a separate [L3 review](scripts/distribution/POLICY.md) after checking migration and recovery evidence. Empty listings cannot be signed. See [migration checks](RELEASE.md).

Team distribution requires review of each capability in every reachable mode. An unreviewed fallback, upload or write blocks the entire package. Maintainers can run `dart scripts/release_admission.dart --coverage` in the isolated review checkout to inspect gaps. See the [review workflow](RELEASE.md).

When a plugin version stays the same, the release tool verifies the previous package and reuses its bytes after matching the manifest and entry point. Keep the previous catalog and rollback packages.

Use a short-lived PR against public main. Source review, platform access, team distribution and user activation are separate decisions. See [development and release scope](CONTRIBUTING.md).

## Star history

[![MUSH2077/wowgallery-plugins · GitHub Star History](https://api.star-history.com/svg?repos=MUSH2077/wowgallery-plugins&type=Date)](https://www.star-history.com/#MUSH2077/wowgallery-plugins&Date)
