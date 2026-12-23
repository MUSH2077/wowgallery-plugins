import 'dart:convert';
import 'dart:io';

import 'package:source_plugin_sdk/source_plugin_sdk.dart';

import 'build_source_plugins.dart' show PluginBuild;
import 'plugin_messages.dart';

/// Add a source contribution only. The signed catalog is a separate artifact.
void createPlugin(Directory root, String id) {
  if (!RegExp(r'^[a-z][a-z0-9-]{0,63}$').hasMatch(id) ||
      RegExp(r'^(con|aux|prn|nul|com[1-9]|lpt[1-9])$').hasMatch(id) ||
      const {
        'device',
        'smb',
        'webdav',
        'pixiv',
        'sdk',
        'repository',
        'bundled',
      }.contains(id)) {
    throw FormatException('Invalid or reserved plugin ID: $id');
  }
  final plugins = '${root.path}/plugins';
  final example = '${root.path}/examples/minimal';
  final catalog = File('$plugins/catalog.json');
  final folder = Directory('$plugins/$id');
  requirePlainPath(plugins, FileSystemEntityType.directory);
  requirePlainPath('${root.path}/examples', FileSystemEntityType.directory);
  requirePlainPath(example, FileSystemEntityType.directory);

  // Serialize concurrent starters. Publish the updated source list last.
  final pending = File('$plugins/catalog.json.new')
    ..createSync(exclusive: true);
  final created = <File>[];
  var newDirectory = false;
  try {
    requirePlainPath(catalog.path, FileSystemEntityType.file);
    final before = catalog.readAsStringSync();
    final ids = sourcePluginIds(plugins);
    if (ids.contains(id) ||
        FileSystemEntity.typeSync(folder.path, followLinks: false) !=
            FileSystemEntityType.notFound) {
      throw FormatException('Plugin or directory already exists: $id');
    }
    folder.createSync();
    newDirectory = true;
    File write(String name, String value) {
      final file = File('$plugins/$id/$name')..createSync(exclusive: true);
      created.add(file);
      return file..writeAsStringSync(value);
    }

    String input(String name) {
      final path = '$example/$name';
      requirePlainPath(path, FileSystemEntityType.file);
      return File(path).readAsStringSync();
    }

    final raw = jsonMap(jsonDecode(input('manifest.json')))..['id'] = id;
    final file = write('manifest.json', jsonEncode(raw));
    for (final name in ['build.json', 'i18n.json', 'implementation.dart']) {
      write(name, input(name));
    }
    final plugin = PluginBuild(root, id);
    final manifest = PluginManifest.fromJson(
      jsonMap(jsonDecode(plugin.manifest)),
    );
    final entry = plugin.build();
    plugin.messages.validateGenerated(manifest.localization, entry);
    file.writeAsStringSync(plugin.manifest);
    write('main.dart', entry);
    pending.writeAsStringSync(jsonEncode([...ids, id]) + '\n', flush: true);
    if (catalog.readAsStringSync() != before) {
      throw StateError('Source catalog changed during generation');
    }
    pending.renameSync(catalog.path);
  } catch (_) {
    pending.deleteSync();
    for (final file in created.reversed) {
      file.deleteSync();
    }
    if (newDirectory) folder.deleteSync();
    rethrow;
  }
}

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Usage: dart scripts/create_plugin.dart <new-id>');
    exitCode = 64;
    return;
  }
  createPlugin(Directory.current, args.single);
  stdout.writeln(
    'Created plugins/${args.single} and updated plugins/catalog.json',
  );
}
