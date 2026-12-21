# WowGallery site plugins

[中文](README.md)

**Source only. The team catalog is not available yet.** Do not use this checkout as a subscription URL. Local checks use synthetic data and require no service accounts or signing keys.

The WowGallery team maintains the source plugins and search services in this checkout. Each entry in the [catalog](plugins/catalog.json) has an independent version. Base plugins belong to the host. Source disclosure and team distribution have separate reviews. Some entries may still await service validation. See [source notes](provenance/) for reviewed versions.

Use the Dart SDK bundled with the Flutter release in `.flutter-version`. Run `dart pub get --enforce-lockfile`, `dart scripts/build_source_plugins.dart`, `dart scripts/catalog_contract.dart`, `dart scripts/check_release.dart`, `dart scripts/check_admission.dart`, `dart analyze scripts` and `git diff --exit-code` at the repository root.

Review permissions, domains, data flows, SDK bounds and sign-in methods. Bump the affected plugin version when changing bytes. Never embed shared credentials. Search providers may receive submitted images. Check rights, age restrictions, service terms and privacy before use.

See [releases](RELEASE.md), [Apache-2.0](LICENSE), [notices](NOTICE), [contributions](CONTRIBUTING.md) and [security](SECURITY.md).

See [declarative plugins and compatibility](PLUGIN_CONTRACT.md) before adding or upgrading a plugin.

Catalog migrations preserve generation, version floors and rollback packages. A smaller listing requires independent approval. Empty listings cannot be signed. See [migration checks](RELEASE.md).

Team distribution requires review of each capability in every reachable mode. An unreviewed fallback, upload or write blocks the entire package. Maintainers can run `dart scripts/release_admission.dart --coverage` in the private integration checkout to inspect gaps. See the [review workflow](RELEASE.md).

When a plugin version stays the same, the release tool verifies the previous package and reuses its bytes after matching the manifest and entry point. Keep the previous catalog and rollback packages.
