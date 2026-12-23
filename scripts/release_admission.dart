import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';

import 'build_source_plugins.dart' show PluginBuild;
import 'plugin_messages.dart';

part 'release_surface.dart';

const _policy = 'review/admission.json';
const _entryFiles = ['manifest.json', 'main.dart', 'i18n.json'];

// The private worktree, .git, actual approvals, credentials, historical locks
// and artifacts must never be copied as a whole. Adding a file requires review.
const _common = [
  '.flutter-version',
  '.gitattributes',
  '.gitignore',
  '.githooks/pre-commit',
  '.githooks/pre-push',
  '.github/CODEOWNERS',
  '.github/check_readmes.py',
  '.github/workflows/verify.yml',
  '.github/ISSUE_TEMPLATE/bug.md',
  '.github/pull_request_template.md',
  '.github/dependabot.yml',
  '.github/rulesets/release-tags.json',
  '.github/rulesets/stable-main.json',
  'LICENSE',
  'NOTICE',
  'README.md',
  'README.en.md',
  'CONTRIBUTING.md',
  'RELEASE.md',
  'SECURITY.md',
  'PLUGIN_CONTRACT.md',
  'examples/minimal/manifest.json',
  'examples/minimal/i18n.json',
  'examples/minimal/build.json',
  'examples/minimal/implementation.dart',
  'examples/host_smoke_test.dart',
  'pubspec.yaml',
  'pubspec.lock',
  'packages/source_plugin_sdk/pubspec.yaml',
  // Keep the full reviewed SDK in source exports even for a single service.
  'plugins/sdk/adapter_interface.dart',
  'plugins/sdk/browse_groups.dart',
  'plugins/sdk/entry.dart',
  'plugins/sdk/http.dart',
  'plugins/sdk/image_search_service.dart',
  'plugins/sdk/json_safe.dart',
  'plugins/sdk/remote_models.dart',
  'plugins/sdk/serialize.dart',
  'plugins/sdk/ui_templates.dart',
  'scripts/build_source_plugins.dart',
  'scripts/check_leaks.py',
  'scripts/test_check_leaks.py',
  'scripts/install_git_hooks.ps1',
  'scripts/create_plugin.dart',
  'scripts/check_example.dart',
  'scripts/check_sdk_snapshot.py',
  'scripts/catalog_contract.dart',
  'scripts/check_release.dart',
  'scripts/check_admission.dart',
  'scripts/catalog_transition.dart',
  'scripts/check_transition.dart',
  'scripts/plugin_messages.dart',
  'scripts/plugin_release_lock.dart',
  'scripts/release_source_plugins.dart',
  'scripts/verify_repository.dart',
  'scripts/release_admission.dart',
  'scripts/release_surface.dart',
  'scripts/distribution/delivery.py',
  'scripts/distribution/delivery.ps1',
  'scripts/distribution/POLICY.md',
  'scripts/distribution/test_delivery.py',
  'scripts/distribution/test_delivery.ps1',
  'scripts/distribution/push_guard.ps1',
  'scripts/distribution/test_push.ps1',
  'scripts/distribution/publish_catalog.ps1',
  'scripts/distribution/sign_catalog.ps1',
];

void _require(bool ok, String message) {
  if (!ok) throw FormatException(message);
}

String _digest(List<int> bytes) => sha256.convert(bytes).toString();
typedef Files = Map<String, List<int>>;

String _fingerprint(Files files) => _digest(
  utf8.encode(
    jsonEncode([
      for (final path in files.keys.toList()..sort())
        [path, _digest(files[path]!)],
    ]),
  ),
);

void requirePlainDirectory(Directory dir) {
  final absolute = Directory.fromUri(dir.absolute.uri.normalizePath());
  final parent = absolute.parent;
  if (parent.path != absolute.path) requirePlainDirectory(parent);
  requirePlainPath(absolute.path, FileSystemEntityType.directory);
}

List<int> _read(Directory root, String relative) {
  final file = File('${root.path}/$relative');
  requirePlainDirectory(file.parent);
  requirePlainPath(file.path, FileSystemEntityType.file);
  return file.readAsBytesSync();
}

Files _scaffold(Directory root) {
  final lib = Directory('${root.path}/packages/source_plugin_sdk/lib');
  requirePlainDirectory(lib);
  final files = {for (final path in _common) path: _read(root, path)};
  for (final f in lib.listSync(followLinks: false)) {
    final name = f.uri.pathSegments.last;
    _require(
      f is File && RegExp(r'^source_[a-z_]+\.dart$').hasMatch(name),
      'Unexpected SDK entry: $name',
    );
    final path = 'packages/source_plugin_sdk/lib/$name';
    files[path] = _read(root, path);
  }
  return files;
}

class _Candidate {
  _Candidate(Directory root, String id) {
    final plugin = PluginBuild(root, id);
    final generated = plugin.build();
    files = {for (final name in plugin.inputs) name: _read(root, name)};
    final notice = 'provenance/$id.md';
    if (FileSystemEntity.typeSync('${root.path}/$notice', followLinks: false) !=
        FileSystemEntityType.notFound) {
      files[notice] = _read(root, notice);
    }
    String text(String name) =>
        utf8.decode(files['plugins/$id/$name']!).replaceAll('\r\n', '\n');
    _require(
      generated == text('main.dart') &&
          plugin.manifest == text('manifest.json'),
      'Stale generated files: $id',
    );
    final raw = jsonMap(jsonDecode(text('manifest.json')));
    final manifest = PluginManifest.fromJson(raw);
    _require(
      manifest.id == id &&
          manifest.publisher == 'wowgallery.sites' &&
          !const {'pixiv', 'device', 'webdav', 'smb'}.contains(id),
      'Invalid site identity: $id',
    );
    plugin.messages.validateGenerated(manifest.localization, generated);
    this.manifest = raw;
    version = manifest.version;
    final provider = manifest.imageSearchProvider;
    if (manifest.role == SourcePluginRole.imageSearch) {
      final date = provider?.verifiedAt;
      status =
          provider?.status == 'verified' &&
              isReviewDate(date) &&
              date!.compareTo(todayUtc()) <= 0
          ? 'verified'
          : 'pending';
    } else {
      status = null;
    }
  }
  late final Map<String, dynamic> manifest;
  late final Files files;
  late final String version;
  late final String? status;
  Map<String, dynamic> record() => {
    'version': version,
    'inputsSha256': _fingerprint(files),
    'files': files.keys.toList()..sort(),
  };
}

/// A snapshot can propose hashes but has no operation that grants approval.
class AdmissionInputs {
  AdmissionInputs(this.root) {
    requirePlainDirectory(Directory('${root.path}/plugins'));
    ids = sourcePluginIds('${root.path}/plugins');
    scaffold = _scaffold(root);
  }

  final Directory root;
  late final List<String> ids;
  late final Files scaffold;
  final _plugins = <String, _Candidate>{};
  _Candidate _get(String id) =>
      _plugins.putIfAbsent(id, () => _Candidate(root, id));

  Map<String, dynamic> inventory() => {
    'scaffoldSha256': _fingerprint(scaffold),
    'plugins': [
      for (final id in ids) {'id': id, ..._get(id).record()},
    ],
  };

  ReleasePlan evaluate(Map<String, dynamic> policy) {
    _require(
      (policy['schema'] == 2 || policy['schema'] == 1) &&
          policy['channel'] == 'wowgallery.sites' &&
          policy['plugins'] is List,
      'Unsupported admission policy',
    );
    _require(
      policy['scaffoldSha256'] == _fingerprint(scaffold),
      'Unreviewed shared files',
    );
    final decisions = <String, Map<String, dynamic>>{};
    for (final raw in policy['plugins'] as List) {
      _require(
        raw is Map<String, dynamic> && raw['id'] is String,
        'Malformed plugin decision',
      );
      final row = raw as Map<String, dynamic>;
      final id = row['id'] as String;
      _require(
        ids.contains(id) && !decisions.containsKey(id),
        'Unknown or duplicate review: $id',
      );
      decisions[id] = row;
    }
    final plan = ReleasePlan._(root);
    for (final id in ids) {
      final row = decisions[id];
      if (row == null) {
        plan.held[id] = 'unreviewed';
        continue;
      }
      final s = row['source'];
      final p = row['distribution'];
      _require(
        const {'approved', 'hold', 'paused'}.contains(s) &&
            const {'approved', 'hold', 'paused'}.contains(p),
        'Invalid decision: $id',
      );
      if (s != 'approved') {
        _require(p != 'approved', 'Distribution requires source approval: $id');
        plan.held[id] = s as String;
        continue;
      }
      final plugin = _get(id);
      final snapshot = plugin.record();
      for (final field in snapshot.keys) {
        _require(
          jsonEncode(row[field]) == jsonEncode(snapshot[field]),
          'Unreviewed $field: $id',
        );
      }
      _require(
        _text(row['reviewer']) &&
            _text(row['provenance']) &&
            RegExp(r'^[0-9a-f]{40}$').hasMatch(row['revision'] as String) &&
            isReviewDate(row['reviewedOn']) &&
            (row['reviewedOn'] as String).compareTo(todayUtc()) <= 0,
        'Incomplete source evidence: $id',
      );
      plan.source.add(id);
      plan.sourceFiles.addAll(plugin.files);
      if (p == 'approved') {
        _require(policy['schema'] == 2, 'Legacy policies are source-only');
      }
      // An incomplete or stale held review cannot prevent an independent
      // source export. Selected packages must pass every check.
      try {
        final coverage = _coverage(
          root,
          row,
          plugin,
          policy['scaffoldSha256'] as String,
          selected: p == 'approved',
        );
        plan.coverage[id] = coverage.summary();
        _require(
          p != 'approved' || coverage.complete,
          'Incomplete mode coverage: $id',
        );
      } on FormatException catch (error) {
        if (p == 'approved') rethrow;
        plan.coverage[id] = {
          'complete': false,
          'blockers': ['invalid-declaration-or-evidence'],
          'error': error.message,
        };
      }
      if (p != 'approved') {
        plan.held[id] = 'distribution $p';
        continue;
      }
      _require(row['release'] is Map, 'Missing distribution review: $id');
      final release = row['release'] as Map;
      _require(
        plugin.status == null || plugin.status == 'verified',
        'Unverified service: $id',
      );
      _require(
        release['channel'] == policy['channel'] &&
            !release.containsKey('modes') &&
            release['surfaceSha256'] == row['surfaceSha256'] &&
            release['receiptsSha256'] ==
                _digest(utf8.encode(jsonEncode(row['modeReceipts']))) &&
            release['inputsSha256'] == snapshot['inputsSha256'] &&
            release['scaffoldSha256'] == policy['scaffoldSha256'] &&
            isReviewDate(release['reviewedOn']) &&
            (release['reviewedOn'] as String).compareTo(todayUtc()) <= 0 &&
            (release['reviewedOn'] as String).compareTo(
                  row['reviewedOn'] as String,
                ) >=
                0 &&
            isReviewDate(release['expiresOn']) &&
            (release['expiresOn'] as String).compareTo(
                  release['reviewedOn'] as String,
                ) >=
                0 &&
            (release['expiresOn'] as String).compareTo(todayUtc()) >= 0 &&
            [
              'reviewer',
              'sourceCommit',
              'terms',
              'privacy',
              'tests',
            ].every((k) => _text(release[k])) &&
            RegExp(r'^[0-9a-f]{40}$')
                .hasMatch(release['sourceCommit'] as String),
        'Incomplete, expired or stale distribution review: $id',
      );
      plan.distribution.add(id);
      for (final name in _entryFiles) {
        final path = 'plugins/$id/$name';
        plan.signingFiles[path] = plugin.files[path]!;
      }
    }
    if (plan.source.isNotEmpty) {
      plan.sourceFiles.addAll(scaffold);
      plan.sourceFiles['plugins/catalog.json'] = utf8.encode(
        jsonEncode(plan.source),
      );
    }
    if (plan.distribution.isNotEmpty) {
      plan.signingFiles['plugins/catalog.json'] = utf8.encode(
        jsonEncode(plan.distribution),
      );
    }
    return plan;
  }

  ReleasePlan reviewed() =>
      evaluate(jsonMap(jsonDecode(utf8.decode(_read(root, _policy)))));
}

bool _text(Object? value) => value is String && value.trim().isNotEmpty;
String todayUtc() => DateTime.now().toUtc().toIso8601String().substring(0, 10);
bool isReviewDate(Object? value) =>
    value is String &&
    value.length == 10 &&
    DateTime.tryParse('${value}T00:00:00Z')
            ?.toIso8601String()
            .substring(0, 10) ==
        value;

class ReleasePlan {
  ReleasePlan._(this.root);
  final Directory root;
  final source = <String>[];
  final distribution = <String>[];
  final held = <String, String>{};
  final coverage = <String, Map<String, dynamic>>{};
  final sourceFiles = <String, List<int>>{};
  final signingFiles = <String, List<int>>{};

  Map<String, dynamic> summary() => {
    'source': source,
    'distribution': distribution,
    'held': held,
    if (source.isNotEmpty) 'sourceSha256': _fingerprint(sourceFiles),
    if (distribution.isNotEmpty) 'signingSha256': _fingerprint(signingFiles),
  };

  /// An empty P has no corresponding artifact or index. Keep prior channels
  /// intact until an explicit migration, even when the entire P is on hold.
  void requireSigning({Iterable<String> previous = const []}) {
    _require(distribution.isNotEmpty, 'No approved distribution');
    for (final id in previous) {
      _require(distribution.contains(id), 'Unreviewed plugin removal: $id');
    }
  }

  // The previous index is authenticated separately by verify_repository and
  // by the signer. Check membership here before creating a stage or unlocking.
  void requireUpgrade(File previous) {
    requireSigning();
    requirePlainPath(previous.path, FileSystemEntityType.file);
    final index = jsonMap(jsonDecode(previous.readAsStringSync()));
    final payload = jsonMap(jsonDecode(index['payload'] as String));
    final rows = payload['plugins'];
    _require(
      payload['publisher'] == 'wowgallery.sites' &&
          rows is List &&
          rows.isNotEmpty &&
          jsonMaps(rows).length == rows.length,
      'Invalid baseline',
    );
    requireSigning(previous: jsonMaps(rows).map((e) => e['id'] as String));
  }

  void requireFreshStage(Directory target) {
    requirePlainDirectory(target.parent);
    final full = target.absolute.uri.normalizePath();
    final here = root.absolute.uri.normalizePath();
    _require(
      !full.toString().toLowerCase().startsWith(
            here.toString().toLowerCase(),
          ) &&
          FileSystemEntity.typeSync(target.path, followLinks: false) ==
              FileSystemEntityType.notFound,
      'Use a fresh stage outside the checkout',
    );
  }

  void stage(Directory target) {
    requireFreshStage(target);
    final scratch = target.parent.createTempSync('.admission-');
    try {
      void write(String group, Files files) {
        for (final entry in files.entries) {
          final file = File('${scratch.path}/$group/${entry.key}');
          file.parent.createSync(recursive: true);
          file.writeAsBytesSync(entry.value, flush: true);
        }
      }

      write('source', sourceFiles);
      write('signing', signingFiles);
      File('${scratch.path}/decision.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(summary()),
      );
      scratch.renameSync(target.path);
    } catch (_) {
      if (scratch.existsSync()) scratch.deleteSync(recursive: true);
      rethrow;
    }
  }

  String verifySigning(Directory plugins) {
    requireSigning();
    requirePlainDirectory(plugins);
    final actual = <String, List<int>>{};
    void walk(Directory folder, String prefix) {
      for (final file in folder.listSync(followLinks: false)) {
        final path =
            '$prefix/${file.uri.pathSegments.where((s) => s.isNotEmpty).last}';
        if (file is Directory) {
          _require(
            distribution.any((id) => path == 'plugins/$id'),
            'Extra signing directory',
          );
          walk(file, path);
        } else {
          _require(
            file is File && signingFiles.containsKey(path),
            'Extra signing input',
          );
          actual[path] = _read(plugins, path.substring('plugins/'.length));
        }
      }
    }

    walk(plugins, 'plugins');
    _require(
      _fingerprint(actual) == _fingerprint(signingFiles),
      'Signing input mismatch',
    );
    String normalized(String id, String name) =>
        utf8.decode(actual['plugins/$id/$name']!).replaceAll('\r\n', '\n');
    return _digest(
      utf8.encode(
        jsonEncode([
          for (final id in distribution)
            [id, normalized(id, 'manifest.json'), normalized(id, 'main.dart')],
        ]),
      ),
    );
  }
}

void main(List<String> args) {
  try {
    _run(args);
  } on FormatException catch (error) {
    stderr.writeln('Release admission stopped. ${error.message}');
    exitCode = 1;
  }
}

void _run(List<String> args) {
  final inputs = AdmissionInputs(Directory.current);
  if (args.length == 1 && args.first == '--inventory') {
    stdout.writeln(
      const JsonEncoder.withIndent('  ').convert(inputs.inventory()),
    );
    return;
  }
  final plan = inputs.reviewed();
  switch (args) {
    case ['--coverage']:
      stdout.writeln(
        const JsonEncoder.withIndent('  ').convert({
          'schema': 1,
          'coverage': plan.coverage,
          'distribution': plan.distribution,
          'held': plan.held,
        }),
      );
      return;
    case ['--plan']:
      break;
    case ['--stage', final path]:
      plan.stage(Directory(path));
    case ['--stage-release', final path, final previous]:
      plan.requireUpgrade(File(previous));
      plan.stage(Directory(path));
    case ['--check-signing', final path, final previous]:
      plan.requireUpgrade(File(previous));
      stdout.writeln(plan.verifySigning(Directory(path)));
      return;
    case ['--check-signing', final path]:
      stdout.writeln(plan.verifySigning(Directory(path)));
      return;
    default:
      throw ArgumentError(
        'Expected --inventory | --coverage | --plan | --stage PATH | --stage-release PATH PREVIOUS_INDEX | --check-signing PLUGINS [PREVIOUS_INDEX]',
      );
  }
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(plan.summary()));
}
