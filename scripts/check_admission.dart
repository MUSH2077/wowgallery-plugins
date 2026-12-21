import 'dart:convert';
import 'dart:io';

import 'build_source_plugins.dart' show buildPlugins;
import 'check_release.dart' show exercise;
import 'check_transition.dart' show exerciseTransition;
import 'plugin_messages.dart' show PluginMessages;
import 'release_admission.dart';

void check(bool ok, String name) {
  if (!ok) throw StateError('Failed: $name');
  stdout.writeln('PASS $name');
}

void rejects(String name, void Function() run) {
  try {
    run();
  } on FormatException {
    stdout.writeln('PASS rejected $name');
    return;
  }
  throw StateError('Accepted $name');
}

// Parse fragments without resolving plugin-owned functions. Every failure must
// name the absent key, so a syntax error cannot make a rejection test pass.
void exerciseMessageReferences(Directory directory) {
  final messages = PluginMessages.read(directory);
  const samples = <String, String>{
    'named': "void f() { show(titleKey: 'absent'); }",
    'conditional':
        "void f(bool b) { show(messageKey: b ? 'name' : 'absent'); }",
    'map': "final m = {'labelKey': 'absent'};",
    'assignment': "void f(Map m) { m['titleKey'] = 'absent'; }",
    'fallback': "final m = pluginTextFallback('absent', 'Text');",
    'unsupported': "final m = _unsupported('absent');",
    'enum': """
      enum Item {
        first(1, 'absent');
        const Item(this.id, [this.labelKey = 'name']);
        final int id;
        final String labelKey;
      }
    """,
    'named enum': """
      enum Item {
        first.named(labelKey: 'absent');
        const Item.named({required this.labelKey});
        final String labelKey;
      }
    """,
  };
  for (final sample in samples.entries) {
    messages.validateDartSource(
      sample.value.replaceAll("'absent'", "'name'"),
      sample.key,
    );
    try {
      messages.validateDartSource(sample.value, sample.key);
    } on FormatException catch (e) {
      if (!e.message.endsWith(': absent')) rethrow;
      continue;
    }
    throw StateError('Missing UI key accepted for ${sample.key}');
  }
  messages.validateDartSource("""
    enum Item {
      first('name'), second.raw('untranslated');
      const Item(this.labelKey) : raw = '';
      const Item.raw(this.raw) : labelKey = 'name';
      final String labelKey;
      final String raw;
    }
    void f() { show(unrelated: 'raw', titleKey: 'name'); }
  """, 'unrelated literals');
  stdout.writeln('PASS plugin message references and enum constructors');
}

// No private decisions, package copies or publisher credentials in these tests.
Future<void> main() async {
  final temp = Directory.systemTemp.createTempSync('review-test-');
  try {
    final root = Directory('${temp.path}/checkout')..createSync();
    File write(String path, List<int> data) {
      final file = File('${root.path}/$path');
      file.parent.createSync(recursive: true);
      return file..writeAsBytesSync(data);
    }

    void json(String path, Object data) =>
        write(path, utf8.encode(jsonEncode(data)));
    final current = AdmissionInputs(Directory.current);
    current.scaffold.forEach(write);
    const metadata = 'packages/source_plugin_sdk/lib/source_media_files.dart';
    write(
      metadata,
      utf8.encode(
        '${utf8.decode(current.scaffold[metadata]!)}\n// checkout-local-media-fixture\n',
      ),
    );
    for (final module in ['ui_templates', 'browse_groups']) {
      final path = 'plugins/sdk/$module.dart';
      // A services-only checkout can still run this suite.
      final file = File(path);
      write(
        path,
        file.existsSync()
            ? file.readAsBytesSync()
            : utf8.encode('// fixture\n'),
      );
    }
    final ids = [
      for (var i = 0; i < 7; i++) 'example-${temp.path.hashCode}-$i',
    ];
    json('plugins/catalog.json', ids);
    for (final id in ids) {
      json('plugins/$id/build.json', {
        'schema': 1,
        'format': 'content',
        'parts': [if (id == ids.first) '@mediaMetadata', 'implementation.dart'],
      });
      json('plugins/$id/i18n.json', {
        'defaultLocale': 'en',
        'locales': {
          'en': {
            'name': 'Test',
            'browseQueryGroup': 'Query',
            'browseLoadedGroup': 'Loaded',
          },
        },
      });
      json('plugins/$id/manifest.json', {
        'id': id,
        'version': '1.0.0',
        'publisher': 'wowgallery.sites',
        'name': 'Test',
        'nameKey': 'name',
        'sdkMajor': 1,
        'sdk': {'min': '1.22.0', 'maxExclusive': '2.0.0'},
        'entry': 'main.dart',
        'category': 'online',
        'permissions': ['http'],
        'domains': ['example.invalid'],
      });
      write(
        'plugins/$id/implementation.dart',
        utf8.encode(
          'Future<dynamic> sourcePlugin(Map request) async => null;\n',
        ),
      );
    }
    exerciseMessageReferences(Directory('${root.path}/plugins/${ids.first}'));
    buildPlugins(root);
    final inputs = AdmissionInputs(root);
    final snapshot = inputs.inventory();
    check(
      (snapshot['plugins'][0]['files'] as List).contains(metadata) &&
          File('${root.path}/plugins/${ids.first}/main.dart')
              .readAsStringSync()
              .contains('checkout-local-media-fixture'),
      'media metadata comes from the reviewed checkout and is fingerprinted',
    );
    Map<String, dynamic> policy(int s, int p) => {
      'schema': 1,
      'channel': 'wowgallery.sites',
      'scaffoldSha256': snapshot['scaffoldSha256'],
      'plugins': [
        for (var i = 0; i < s; i++)
          {
            ...snapshot['plugins'][i] as Map<String, dynamic>,
            'source': 'approved',
            'distribution': i < p ? 'approved' : 'hold',
            'reviewer': 'fixture',
            'reviewedOn': '2026-01-01',
            'revision': 'a' * 40,
            'provenance': 'original synthetic fixture',
            if (i < p)
              'release': {
                'channel': 'wowgallery.sites',
                'inputsSha256': snapshot['plugins'][i]['inputsSha256'],
                'scaffoldSha256': snapshot['scaffoldSha256'],
                'sourceCommit': 'b' * 40,
                'reviewer': 'fixture',
                'reviewedOn': '2026-01-01',
                'expiresOn': '2099-12-31',
                'terms': 'fixture',
                'privacy': 'offline',
                'tests': 'local',
                'modes': 'all',
              },
          },
      ],
    };
    final none = inputs.evaluate(policy(0, 0));
    check(
      none.held.length == 7 &&
          none.sourceFiles.isEmpty &&
          none.signingFiles.isEmpty,
      'unknown IDs default to hold',
    );
    final only = inputs.evaluate(policy(1, 0));
    json('review/admission.json', policy(1, 0));
    final stopped = await Process.run(Platform.resolvedExecutable, [
      '--packages=${Directory.current.path}/.dart_tool/package_config.json',
      '${root.path}/scripts/release_admission.dart',
      '--stage-release',
      '${temp.path}/denied',
      'missing-index.json',
    ], workingDirectory: root.path);
    check(
      stopped.exitCode != 0 &&
          stopped.stderr.toString().contains('No approved distribution') &&
          !stopped.stderr.toString().contains('Unhandled exception') &&
          !Directory('${temp.path}/denied').existsSync(),
      'empty P reports a distribution hold before baseline access or staging',
    );
    final solo = Directory('${temp.path}/solo');
    only.stage(solo);
    check(
      !Directory('${solo.path}/signing').existsSync(),
      'one source, no signing directory',
    );
    rejects('empty signing selection', () => only.requireSigning());
    rejects('existing output', () => only.stage(solo));
    rejects(
      'stage inside checkout',
      () => only.stage(Directory('${root.path}/bad')),
    );
    void negative(String name, void Function(dynamic row) change) {
      final bad = policy(6, 2);
      change(bad['plugins'][0]);
      rejects(name, () => inputs.evaluate(bad));
    }

    negative('P outside S', (r) => r['source'] = 'hold');
    negative('stale version', (r) => r['version'] = '1.0.1');
    negative('changed inputs', (r) => r['inputsSha256'] = '0' * 64);
    negative('invalid scope', (r) => r['release']['channel'] = 'other');
    negative('expired review', (r) => r['release']['expiresOn'] = '2026-01-02');
    negative('missing privacy assessment', (r) => r['release']['privacy'] = '');
    negative('unknown ID', (r) => r['id'] = 'not-registered');
    negative('unexpected source path', (r) => r['files'] = ['../secrets']);
    negative('missing distribution review', (r) => r.remove('release'));
    negative('future source decision', (r) => r['reviewedOn'] = '2099-01-01');
    negative(
      'stale distribution approval',
      (r) => r['release']['inputsSha256'] = '0' * 64,
    );
    final malformed = policy(6, 2);
    malformed['plugins'] = [...malformed['plugins'], null];
    rejects('malformed decision', () => inputs.evaluate(malformed));
    final dup = policy(6, 2);
    dup['plugins'].add(dup['plugins'].first);
    rejects('duplicate approval', () => inputs.evaluate(dup));
    await exerciseTransition(root, temp, policy(6, 2));
    final ok = policy(6, 2);
    json('review/admission.json', ok);
    write('plugins/release.lock.json', [123, 125]);
    write('plugins/${ids.first}/unused.env', [0]);
    final plan = inputs.reviewed();
    check(
      plan.source.length == 6 &&
          plan.distribution.length == 2 &&
          plan.distribution[1] == ids[1],
      'S6 P2 preserves catalog order',
    );
    rejects(
      'loss of previously published plugin',
      () => plan.requireSigning(previous: ids),
    );
    final out = Directory('${temp.path}/stage');
    plan.stage(out);
    final pub = Directory('${out.path}/source');
    buildPlugins(pub, check: true);
    final fresh = AdmissionInputs(pub);
    check(
      fresh.ids.length == 6 &&
          !Directory('${pub.path}/plugins/${ids.last}').existsSync() &&
          !File('${pub.path}/plugins/${ids.first}/unused.env').existsSync() &&
          !File('${pub.path}/plugins/release.lock.json').existsSync() &&
          !Directory('${pub.path}/review').existsSync(),
      'clean source export and rebuild',
    );
    final signing = Directory('${out.path}/signing/plugins');
    final hash = plan.verifySigning(signing);
    rejects(
      'entire source passed to signer',
      () => plan.verifySigning(Directory('${pub.path}/plugins')),
    );
    final extra = File('${signing.path}/extra')..writeAsStringSync('x');
    rejects('extra signing input', () => plan.verifySigning(signing));
    extra.deleteSync();
    final baseline = File('${temp.path}/previous.json');
    void baselineIds(List<String> old) => baseline.writeAsStringSync(
      jsonEncode({
        'payload': jsonEncode({
          'publisher': 'wowgallery.sites',
          'plugins': [
            for (final id in old) {'id': id},
          ],
        }),
      }),
    );
    baselineIds(ids);
    rejects(
      'omission from previous index',
      () => plan.requireUpgrade(baseline),
    );
    baselineIds([ids.first]);
    plan.requireUpgrade(baseline);
    if (!Platform.isWindows) {
      final link = Link('${signing.path}/pointer')..createSync(pub.path);
      rejects('linked signing entry', () => plan.verifySigning(signing));
      link.deleteSync();
    }
    final main = File('${signing.path}/${ids.first}/main.dart');
    final before = main.readAsBytesSync();
    main.writeAsStringSync('changed');
    rejects('tampered signing input', () => plan.verifySigning(signing));
    main.writeAsBytesSync(before);
    final file = File('${root.path}/plugins/${ids.first}/implementation.dart');
    file.writeAsStringSync('// drift\n', mode: FileMode.append);
    buildPlugins(root);
    rejects(
      'changed authored source with regenerated entry',
      () => AdmissionInputs(root).reviewed(),
    );
    write('NOTICE', [10]);
    rejects('shared notice drift', () => AdmissionInputs(root).reviewed());
    await exercise(temp, sources: signing.path, expectedInputs: hash);
  } finally {
    temp.deleteSync(recursive: true);
  }
}
