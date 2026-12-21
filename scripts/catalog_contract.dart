import 'dart:convert';
import 'dart:io';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'plugin_messages.dart';

void main() {
  final ids = sourcePluginIds();
  if (ids.isEmpty || ids.toSet().length != ids.length)
    throw StateError('Invalid IDs');
  for (final id in ids) {
    if (!RegExp(r'^[a-z][a-z0-9_.-]{0,63}$').hasMatch(id) ||
        {'device', 'webdav', 'smb', 'pixiv'}.contains(id))
      throw FormatException('Reserved ID $id');
    final directory = Directory('plugins/$id');
    final manifest = PluginManifest.fromJson(
      jsonMap(jsonDecode(File('plugins/$id/manifest.json').readAsStringSync())),
    );
    final source = File(
      'plugins/$id/main.dart',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    if (manifest.publisher != 'wowgallery.sites' ||
        manifest.id != id ||
        source.contains('client_secret')) {
      throw FormatException(
        'Invalid publisher, identity or OAuth boundary in $id',
      );
    }
    PluginMessages.read(
      directory,
    ).validateGenerated(manifest.localization, source);
    stdout.writeln(
      '$id ${manifest.version} ${manifest.permissions} ${manifest.domains}',
    );
  }
}
