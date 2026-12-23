import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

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
    write(
      'plugins/sdk/image_search_service.dart',
      utf8.encode('// offline fixture\n'),
    );
    const serviceFeatures = [
      'imageSearch.service',
      'imageUpload.scoped',
      'imageSearch.providerMetadata',
    ];
    for (final id in ids) {
      json('plugins/$id/build.json', {
        'schema': 1,
        'format': ids.indexOf(id) >= 4 ? 'imageSearch' : 'content',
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
        if (ids.indexOf(id) >= 4) ...{
          'role': 'imageSearch',
          'requiredHostCapabilities': serviceFeatures,
          'permissions': ['http', 'upload'],
          if (id != ids[6])
            'imageSearchProvider': {
              'category': 'artwork',
              'delivery': 'structured',
              'website': 'https://example.invalid/',
              'status': id == ids[4] ? 'verified' : 'pending',
              if (id == ids[4]) 'verifiedAt': '2026-01-01',
            },
        } else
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
    String digest(Object object) =>
        sha256.convert(utf8.encode(jsonEncode(object))).toString();

    Map<String, dynamic> declaration(int index) => {
      'schema': 1,
      'id': ids[index],
      'version': '1.0.0',
      'inputsSha256': snapshot['plugins'][index]['inputsSha256'],
      'permissions': ['http', if (index >= 4) 'upload'],
      'domains': ['example.invalid'],
      if (index >= 4) 'requiredHostCapabilities': serviceFeatures,
      'modes': index >= 4
          ? [
              {
                'id': 'service',
                'requiresLive': true,
                'condition': 'one image',
                'capabilities': ['imageSearch'],
              },
            ]
          : [
              {
                'id': 'anonymous',
                'requiresLive': false,
                'condition': 'No credential',
                'capabilities': ['browse'],
              },
              {
                'id': 'account',
                'requiresLive': true,
                'condition': 'User credential present',
                'capabilities': ['browse', 'favorite'],
              },
            ],
    };

    String bindSurface(int index, Map<String, dynamic> value) {
      json('review/surfaces/${ids[index]}.json', value);
      return digest(value);
    }

    Map<String, dynamic> evidence(
      int index,
      String mode,
      List<String> capabilities,
    ) => {
      'schema': 1,
      'id': ids[index],
      'decision': 'approved',
      'outcome': 'passed',
      'channel': 'wowgallery.sites',
      'version': '1.0.0',
      'surfaceSha256': digest(declaration(index)),
      'inputsSha256': snapshot['plugins'][index]['inputsSha256'],
      'scaffoldSha256': snapshot['scaffoldSha256'],
      'implementationRevision': 'a' * 40,
      'sourceCommit': 'b' * 40,
      'mode': mode,
      'capabilities': capabilities,
      'reviewer': 'fixture',
      'reviewedOn': '2026-01-01',
      'expiresOn': '2099-12-31',
      'terms': 'fixture',
      'privacy': 'synthetic',
      'tests': 'host fixture',
      'verification': mode == 'account' ? 'live' : 'offline',
    };

    String receipt(Map<String, dynamic> data) {
      final hash = digest(data);
      json('review/evidence/$hash.json', data);
      return hash;
    }

    Map<String, dynamic> row(int i, bool selected) {
      final surface = bindSurface(i, declaration(i));
      final hashes = i >= 4
          ? [
              if (selected)
                receipt(
                  evidence(i, 'service', ['imageSearch'])
                    ..['verification'] = 'live',
                ),
            ]
          : [
              receipt(evidence(i, 'anonymous', ['browse'])),
              receipt(evidence(i, 'account', ['browse'])),
              if (selected) receipt(evidence(i, 'account', ['favorite'])),
            ];
      return {
        ...snapshot['plugins'][i] as Map<String, dynamic>,
        'source': 'approved',
        'distribution': selected ? 'approved' : 'hold',
        'reviewer': 'fixture',
        'reviewedOn': '2026-01-01',
        'revision': 'a' * 40,
        'provenance': 'original synthetic fixture',
        'surfaceSha256': surface,
        'modeReceipts': hashes,
        if (selected)
          'release': {
            'channel': 'wowgallery.sites',
            'inputsSha256': snapshot['plugins'][i]['inputsSha256'],
            'scaffoldSha256': snapshot['scaffoldSha256'],
            'surfaceSha256': surface,
            'receiptsSha256': digest(hashes),
            'sourceCommit': 'b' * 40,
            'reviewer': 'fixture',
            'reviewedOn': '2026-01-01',
            'expiresOn': '2099-12-31',
            'terms': 'fixture',
            'privacy': 'offline',
            'tests': 'local',
          },
      };
    }

    Map<String, dynamic> policy(int s, int p) => {
      'schema': 2,
      'channel': 'wowgallery.sites',
      'scaffoldSha256': snapshot['scaffoldSha256'],
      'plugins': [for (var i = 0; i < s; i++) row(i, i < p)],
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

    final missing = only.coverage[ids.first]!['modes'] as List;
    check(
      missing.last['missing'].single == 'favorite' &&
          missing.first['missing'].isEmpty,
      'read-only evidence does not authorize account writes',
    );
    check(
      inputs.evaluate(policy(5, 5)).distribution.length == 5,
      'verified synthetic provider with current live evidence',
    );
    final replayOnly = policy(5, 5);
    final replay = replayOnly['plugins'][4];
    replay['modeReceipts'] = [
      receipt(evidence(4, 'service', ['imageSearch'])),
    ];
    replay['release']['receiptsSha256'] = digest(replay['modeReceipts']);
    rejects(
      'offline evidence as a live service result',
      () => inputs.evaluate(replayOnly),
    );
    for (final i in [5, 6]) {
      final unverifiable = policy(7, 0);
      unverifiable['plugins'][i] = row(i, true);
      rejects(
        'pending or missing metadata cannot sign service $i',
        () => inputs.evaluate(unverifiable),
      );
    }
    final legacy = policy(1, 1)..['schema'] = 1;
    rejects('legacy approval cannot sign', () => inputs.evaluate(legacy));
    final without = policy(1, 0);
    without['plugins'][0]
      ..remove('surfaceSha256')
      ..remove('modeReceipts');
    final sourceOnly = inputs.evaluate(without);
    check(
      sourceOnly.source.length == 1 && sourceOnly.signingFiles.isEmpty,
      'source review needs no signing evidence',
    );
    negative('text-only modes', (r) => r['release']['modes'] = 'all');
    negative('omitted mode declaration', (r) => r.remove('surfaceSha256'));
    negative('free-form wildcard', (r) => r['modeReceipts'] = 'all');
    negative(
      'unexpected source revision',
      (r) => r['release']['sourceCommit'] = 'c' * 40,
    );
    negative(
      'review digest changed',
      (r) => r['release']['receiptsSha256'] = 'a' * 64,
    );
    negative('missing capability with fresh digest', (r) {
      r['modeReceipts'].removeLast();
      r['release']['receiptsSha256'] = digest(r['modeReceipts']);
    });
    negative('no evidence for one complete mode', (r) {
      r['modeReceipts'].removeAt(0);
      r['release']['receiptsSha256'] = digest(r['modeReceipts']);
    });
    negative(
      'receipt path traversal',
      (r) => r['modeReceipts'] = ['../elsewhere'],
    );
    negative(
      'receipt changed on disk',
      (r) => json('review/evidence/${r['modeReceipts'][0]}.json', {}),
    );
    negative(
      'declaration changed on disk',
      (r) => json('review/surfaces/${ids.first}.json', {}),
    );
    negative('duplicate mode', (r) {
      final d = declaration(0);
      d['modes'].add(d['modes'].first);
      r['surfaceSha256'] = bindSurface(0, d);
    });
    negative('unreviewed domains', (r) {
      final d = declaration(0)..['domains'] = ['changed.invalid'];
      r['surfaceSha256'] = bindSurface(0, d);
    });
    for (final pair in <String, dynamic>{
      'id': ids[1],
      'channel': 'elsewhere',
      'decision': 'hold',
      'outcome': 'pending',
      'version': '2.0.0',
      'implementationRevision': 'd' * 40,
      'sourceCommit': 'c' * 40,
      'scaffoldSha256': 'd' * 64,
      'inputsSha256': 'b' * 64,
      'surfaceSha256': 'a' * 64,
      'verification': 'queued',
      'mode': 'missing',
      'terms': '',
      'privacy': '',
      'tests': '',
      'reviewer': '',
      'reviewedOn': '2099-01-01',
      'expiresOn': '2026-01-02',
      'capabilities': ['favorite', 'favorite'],
    }.entries) {
      negative('invalid receipt ${pair.key}', (r) {
        final e = evidence(0, 'account', ['favorite'])..[pair.key] = pair.value;
        r['modeReceipts'][2] = receipt(e);
        r['release']['receiptsSha256'] = digest(r['modeReceipts']);
      });
    }
    for (final item in [
      evidence(0, 'account', ['favorite'])..['verification'] = 'offline',
      evidence(0, 'anonymous', ['favorite']),
      evidence(0, 'account', ['browse']),
      evidence(0, 'account', ['all']),
      evidence(0, 'account', ['favorite'])..['expiresOn'] = '2098-12-31',
    ]) {
      negative('approval outside exact mode, scope or validity window', (r) {
        r['modeReceipts'][2] = receipt(item);
        r['release']['receiptsSha256'] = digest(r['modeReceipts']);
      });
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
          File('${pub.path}/scripts/check_example.dart').existsSync() &&
          File('${pub.path}/scripts/create_plugin.dart').existsSync() &&
          File('${pub.path}/examples/host_smoke_test.dart').existsSync() &&
          File('${pub.path}/examples/minimal/implementation.dart')
              .existsSync() &&
          File('${pub.path}/.github/check_readmes.py').existsSync() &&
          File('${pub.path}/scripts/check_sdk_snapshot.py').existsSync() &&
          File('${pub.path}/plugins/sdk/entry.dart').existsSync() &&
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
