import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'plugin_messages.dart';

// Well-known public Pixiv Android PKCE client parameter (same as PixEz / PixivPy / gallery-dl),
// allowlisted strictly inside plugins/pixiv by exact SHA-256 digest.
const _allowedPublicProtocolSecretSha256 = <String, Set<String>>{
  'pixiv': {
    '8e79dad805f0f2b7028b30c327eab20daa9049883a81bd9ae2f3df3964fb0e3a',
  },
};

bool _hasDisallowedClientSecret(String id, String source) {
  final allowed = _allowedPublicProtocolSecretSha256[id] ?? const <String>{};
  final matches = RegExp(
    r"""['"]client_secret['"]\s*:\s*['"]([A-Za-z0-9_-]{8,})['"]""",
  ).allMatches(source);
  for (final match in matches) {
    final digest = sha256.convert(utf8.encode(match.group(1)!)).toString();
    if (!allowed.contains(digest)) return true;
  }
  return false;
}

const _profileCreatorOps = <String>{
  'creatorFollowing',
  'creatorFans',
  'followingCreators',
  'creatorFollowers',
};

void _checkDeclarativeRules(String id, String source) {
  for (final op in _profileCreatorOps) {
    final opPattern = RegExp(
      r"""\{[^{}]*'operation'\s*:\s*'""" + op + r"""'[^{}]*\}""",
    );
    for (final m in opPattern.allMatches(source)) {
      final block = m.group(0)!;
      // Only creator['pages'] entries declare a UI label without 'id',
      // 'refreshOn', or 'filters' (entries[] uses 'id'; browseSpecs uses
      // 'refreshOn'/'filters').
      if (!RegExp(r"""'label'\s*:""").hasMatch(block) ||
          RegExp(r"""'id'\s*:""").hasMatch(block) ||
          RegExp(r"""'refreshOn'\s*:""").hasMatch(block) ||
          RegExp(r"""'filters'\s*:""").hasMatch(block)) {
        continue;
      }
      if (!RegExp(r"""'placement'\s*:\s*'profile'""").hasMatch(block)) {
        throw FormatException(
          'Creator relation page $op in $id must declare placement: profile',
        );
      }
    }
  }
  final longPressPattern = RegExp(r"""'longPressAction'\s*:\s*'([^']+)'""");
  for (final m in longPressPattern.allMatches(source)) {
    final targetId = RegExp.escape(m.group(1)!);
    final actionBlock = RegExp(
      r"""\{[^{}]*'id'\s*:\s*'""" + targetId + r"""'[^{}]*\}""",
    ).allMatches(source);
    if (actionBlock.isNotEmpty &&
        !actionBlock.any(
          (b) => RegExp(r"""'hidden'\s*:\s*true\b""").hasMatch(b.group(0)!),
        )) {
      throw FormatException(
        'longPressAction target ${m.group(1)} in $id must declare hidden: true',
      );
    }
  }
}

void main() {
  final ids = sourcePluginIds();
  if (ids.isEmpty || ids.toSet().length != ids.length)
    throw StateError('Invalid IDs');
  for (final id in ids) {
    if (!RegExp(r'^[a-z][a-z0-9_.-]{0,63}$').hasMatch(id) ||
        {'device', 'webdav', 'smb'}.contains(id))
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
        _hasDisallowedClientSecret(id, source)) {
      throw FormatException(
        'Invalid publisher, identity or OAuth boundary in $id',
      );
    }
    _checkDeclarativeRules(id, source);
    PluginMessages.read(
      directory,
    ).validateGenerated(manifest.localization, source);
    stdout.writeln(
      '$id ${manifest.version} ${manifest.permissions} ${manifest.domains}',
    );
  }
}
