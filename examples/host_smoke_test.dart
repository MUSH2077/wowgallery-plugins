// Run with flutter test from the public host's client/ directory.
// Exercise the unmodified registry and interpreter using a test-only package.
// No signed installation, network requests, platform data or app build.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'package:wowgallery/plugins/host_bridge.dart';
import 'package:wowgallery/plugins/platform_bridge.dart';
import 'package:wowgallery/plugins/plugin_packages.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';
import 'package:wowgallery/plugins/source_registry.dart';
import 'package:wowgallery/plugins/source_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'offline starter runs in the public host without a site adapter',
    () async {
      final path = Platform.environment['WOWGALLERY_EXAMPLE'];
      if (path == null || !Directory(path).isAbsolute) {
        fail(
          'Set WOWGALLERY_EXAMPLE to the absolute generated plugin directory.',
        );
      }
      final manifest = PluginManifest.fromJson(
        jsonMap(jsonDecode(File('$path/manifest.json').readAsStringSync())),
      );
      expect(
        manifest.id,
        Directory(path).uri.pathSegments.where((s) => s.isNotEmpty).last,
      );
      expect(manifest.role, SourcePluginRole.content);
      expect(manifest.permissions, isEmpty);
      expect(manifest.domains, isEmpty);
      final package = SourcePackage(
        manifest,
        File('$path/main.dart').readAsStringSync(),
      );
      await validateSourcePackage(package);

      final root = Directory.systemTemp.createTempSync('offline-gallery-');
      addTearDown(() => root.deleteSync(recursive: true));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = SourceStore(
        prefs,
        SourceSecrets(
          read: (_) async => null,
          write: (_, _) async => fail('Unexpected secret write'),
          delete: (_) async => fail('Unexpected secret removal'),
        ),
      );
      final instance = SourceInstance(
        id: '${manifest.id}.demo',
        pluginId: manifest.id,
        name: manifest.name,
      );
      await store.save(instance);
      final registry = SourceRegistry(
        store,
        PluginPackages(
          root,
          prefs,
          validate: validateSourcePackage,
          bundled: {manifest.id: package},
        ),
        SourceHostBridge(
          store,
          platformCall: (_, _, _, _) async => fail('Unexpected platform call'),
        ),
        PlatformSourceBridge(store),
        useHostPersistence: false,
        uiLocale: () => 'zh-Hans',
      );
      addTearDown(registry.disposeCache);
      final spec = await registry.describe(instance);
      expect(
        spec.capabilities.operations,
        unorderedEquals(['browse', 'getWork']),
      );
      expect(spec.capabilities.entries.single['label'], '作品集');
      final page = await registry.browse(instance, {'entry': 'home'});
      expect(page.cursor, isNull);
      final item = page.works.single;
      expect(item.instanceId, instance.id);
      expect(item.id, 'lake');
      final detail = await registry.getWork(item.ref);
      expect(detail.id, item.id);
      expect(detail.title, 'Still water');
      expect(detail.assets, isEmpty);
      await expectLater(
        registry.call(instance.id, 'imageSearch', {}),
        throwsA(
          isA<PluginExecutionException>().having(
            (e) => e.code,
            'code',
            'role_operation',
          ),
        ),
      );
      await expectLater(
        registry.getWork(WorkRef(instance.id, 'missing')),
        throwsA(
          isA<PluginExecutionException>().having(
            (e) => e.code,
            'code',
            'not_found',
          ),
        ),
      );
    },
  );
}
