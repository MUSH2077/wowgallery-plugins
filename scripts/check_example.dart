import 'dart:convert';
import 'dart:io';

import 'package:source_plugin_sdk/source_plugin_sdk.dart';

import '../examples/minimal/implementation.dart' as starter;
import 'build_source_plugins.dart' show buildPlugins;
import 'create_plugin.dart' show createPlugin;
import 'plugin_messages.dart';

void check(bool ok, String message) {
  if (!ok) throw StateError(message);
}

void reject(void Function() body, String reason) {
  try {
    body();
  } on FormatException {
    return;
  }
  throw StateError('Unexpected success: $reason');
}

// Only the repository's authored example runs natively. For generated entries
// use the host interpreter via examples/host_smoke_test.dart.
Future<void> main() async {
  final root = Directory.systemTemp.createTempSync('plugin-starter-');
  try {
    final plugins = '${root.path}/plugins';
    void copy(String path, [String? target]) {
      final dest = File('${root.path}/${target ?? path}');
      dest.parent.createSync(recursive: true);
      File(path).copySync(dest.path);
    }

    for (final name in [
      'build.json',
      'manifest.json',
      'implementation.dart',
      'i18n.json',
    ]) {
      final path = 'examples/minimal/$name';
      copy(path);
      copy(path, 'plugins/example-gallery/$name');
    }
    for (final name in ['ui_templates', 'browse_groups']) {
      copy('plugins/sdk/$name.dart');
    }
    final catalog = File('$plugins/catalog.json')
      ..writeAsStringSync('["example-gallery"]\n');
    buildPlugins(root);
    const id = 'sample-42';
    createPlugin(root, id);
    buildPlugins(root, check: true);
    final before = catalog.readAsStringSync();
    check(
      sourcePluginIds(plugins).join(',') == 'example-gallery,$id',
      'Discovery failed',
    );
    final folder = Directory('$plugins/$id');
    final file = File('${folder.path}/manifest.json');
    final raw = jsonMap(jsonDecode(file.readAsStringSync()));
    final manifest = PluginManifest.fromJson(raw);
    check(
      manifest.id == id &&
          manifest.publisher == 'wowgallery.sites' &&
          manifest.role == SourcePluginRole.content &&
          manifest.domains.isEmpty &&
          manifest.permissions.isEmpty &&
          manifest.requiredHostCapabilities.isEmpty,
      'Unexpected identity or grants',
    );
    PluginMessages.read(folder).validateGenerated(
      manifest.localization,
      File('${folder.path}/main.dart').readAsStringSync(),
    );
    reject(
      () => PluginManifest.fromJson({
        ...raw,
        'requiredHostCapabilities': ['unknown.example'],
      }),
      'unknown SDK capability',
    );
    final existing = Directory('$plugins/local-draft')..createSync();
    final sentinel = File('${existing.path}/notes')..writeAsStringSync('keep');
    for (final value in [
      id,
      'local-draft',
      'sdk',
      'device',
      '../escape',
      'Upper',
      'aux',
      '',
      'x' * 65,
    ]) {
      reject(() => createPlugin(root, value), value);
    }
    check(sentinel.readAsStringSync() == 'keep', 'Existing draft overwritten');
    existing.deleteSync(recursive: true);
    final entry = File('${folder.path}/main.dart');
    final original = entry.readAsStringSync();
    entry.writeAsStringSync('// stale\n');
    var detected = false;
    try {
      buildPlugins(root, check: true);
    } on StateError catch (e) {
      detected = e.message.contains('Stale generated file');
    }
    check(detected, 'Stale entry passed');
    buildPlugins(root);
    check(
      entry.readAsStringSync() == original,
      'Regeneration changed the entry',
    );
    File('${root.path}/examples/minimal/i18n.json').writeAsStringSync('{}');
    reject(() => createPlugin(root, 'broken'), 'missing UI messages');
    check(
      !Directory('$plugins/broken').existsSync() &&
          catalog.readAsStringSync() == before &&
          !File('$plugins/catalog.json.new').existsSync(),
      'Partial write after failure',
    );

    Future<Map<String, dynamic>> call(
      String op, [
      Map params = const {},
    ]) async => jsonMap(
      await starter.sourcePlugin({
        'operation': op,
        'parameters': params,
        'config': {},
      }),
    );
    final spec = await call('describe');
    for (final locale in ['en', 'zh-Hans']) {
      final capabilities = SourceDescription.fromJson(
        spec,
        localization: manifest.localization,
        uiLocale: () => locale,
      ).capabilities;
      check(
        capabilities.operations.length == 2 &&
            capabilities.supports('browse') &&
            capabilities.supports('getWork') &&
            capabilities.entries.single['label'] ==
                (locale == 'en' ? 'Collection' : '作品集'),
        'Invalid $locale description',
      );
    }
    final page = SourcePage.fromJson(
      '$id.demo',
      await call('browse', {'entry': 'home'}),
    );
    final work = page.works.single;
    final detail = SourceWork.fromJson(
      work.instanceId,
      await call('getWork', {'id': work.id}),
    );
    check(
      page.cursor == null &&
          detail.id == work.id &&
          detail.title == 'Still water' &&
          (await call('getWork', {'id': 'missing'}))['code'] == 'not_found' &&
          (await call('favorite'))['code'] == 'unsupported',
      'Incorrect offline result',
    );
    stdout.writeln(
      'PASS offline starter: describe → browse → getWork (${detail.title})',
    );
  } finally {
    root.deleteSync(recursive: true);
  }
}
