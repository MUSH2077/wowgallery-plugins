import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';

import 'plugin_messages.dart' show requirePlainPath;

const pin = 'd9e3850d0b48f272ee35628f8f1f2fa71f319f4a2e393f94662bddb37f877f16';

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

void require(bool ok, String label) {
  if (!ok) throw FormatException(label);
}

// The first path is a staged static repository. Pass --source to additionally
// bind the signed bytes to the reviewed checkout, or --remote for HTTPS readback.
Future<void> main(List<String> args) async {
  final root = Directory(args.first);
  final remote = args.contains('--remote');
  final sourceIndex = args.indexOf('--source-root');
  final sources = sourceIndex == -1 ? 'plugins' : args[sourceIndex + 1];
  final checkSources = args.contains('--source') || sourceIndex != -1;
  final verified = await verifyRepository(
    root,
    sources: checkSources ? sources : null,
    remote: remote,
    packagesOnly: args.contains('--packages-only'),
  );
  final body = verified.body;
  stdout.writeln(
    'Verified ${(body['plugins'] as List).length} packages at generation ${body['generation']}',
  );
}

// Both readback and same-version carry-forward must authenticate the exact
// same bytes, including ZIP metadata, before inspecting the two payloads.
Future<(List<int>, Archive)> verifiedPackage(
  Map<String, dynamic> item,
  SimplePublicKey public,
  Future<List<int>> Function(String path) read,
) async {
  final id = item['id'] as String;
  final version = item['version'] as String;
  final hash = item['sha256'] as String;
  final path = item['url'] as String;
  require(
    RegExp(r'^[a-z][a-z0-9_.-]{0,63}$').hasMatch(id) &&
        RegExp(r'^\d+\.\d+\.\d+$').hasMatch(version) &&
        RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) &&
        path == 'packages/$id-$version-${hash.substring(0, 12)}.wgp',
    'Unsafe path',
  );
  final bytes = await read(path);
  require(sha256.convert(bytes).toString() == hash, 'Wrong digest $id');
  require(
    await Ed25519().verify(
      bytes,
      signature: Signature(
        base64Decode(item['signature'] as String),
        publicKey: public,
      ),
    ),
    'Invalid signature',
  );
  final archive = ZipDecoder().decodeBytes(bytes, verify: true);
  require(archive.files.length == 2, 'Unexpected archive entries $id');
  for (final name in ['manifest.json', 'main.dart']) {
    final file = archive.findFile(name);
    require(
      file != null &&
          file.isFile &&
          !file.isSymbolicLink &&
          file.size < 4 * 1024 * 1024,
      'Invalid entry $name',
    );
  }
  return (bytes, archive);
}

Future<List<int>> readLocalPackage(Directory root, String path) async {
  requirePlainPath(root.path, FileSystemEntityType.directory);
  requirePlainPath('${root.path}/packages', FileSystemEntityType.directory);
  final file = File('${root.path}/$path');
  requirePlainPath(file.path, FileSystemEntityType.file);
  require(file.lengthSync() <= 4 * 1024 * 1024, 'Oversize $path');
  return file.readAsBytes();
}

typedef VerifiedCatalog = ({Map<String, dynamic> body, String indexSha256});
Future<VerifiedCatalog> verifyRepository(
  Directory root, {
  String? sources,
  bool remote = false,
  bool packagesOnly = false,
  String expectedPin = pin,
}) async {
  requirePlainPath(root.path, FileSystemEntityType.directory);
  requirePlainPath('${root.path}/packages', FileSystemEntityType.directory);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  Future<List<int>> read(String path) async {
    final List<int> data;
    if (path == 'index.json') {
      final file = File('${root.path}/$path');
      requirePlainPath(file.path, FileSystemEntityType.file);
      require(file.lengthSync() <= 1500 * 1024, 'Oversize $path');
      data = await file.readAsBytes();
    } else {
      data = await readLocalPackage(root, path);
    }
    if (remote && (path != 'index.json' || !packagesOnly)) {
      final req = await client.getUrl(
        Uri.https(
          'raw.githubusercontent.com',
          'MUSH2077/wowgallery-plugin-repo/main/$path',
        ),
      );
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 20));
      require(res.statusCode == 200, 'Expected a direct 200 for $path');
      final bytes = <int>[];
      await for (final part in res.timeout(const Duration(seconds: 20))) {
        bytes.addAll(part);
        require(bytes.length <= data.length, 'Oversize remote $path');
      }
      require(
        sha256.convert(bytes) == sha256.convert(data),
        'Remote mismatch $path',
      );
    }
    return data;
  }

  try {
    final indexBytes = await read('index.json');
    final index = jsonMap(jsonDecode(utf8.decode(indexBytes)));
    final key = base64Decode(index['publicKey'] as String);
    require(sha256.convert(key).toString() == expectedPin, 'Wrong signing key');
    final public = SimplePublicKey(key, type: KeyPairType.ed25519);
    final payload = index['payload'] as String;
    require(payload.length <= 1024 * 1024, 'Oversize signed payload');
    require(
      await Ed25519().verify(
        utf8.encode(payload),
        signature: Signature(
          base64Decode(index['signature'] as String),
          publicKey: public,
        ),
      ),
      'Invalid signature',
    );
    final body = jsonMap(jsonDecode(payload));
    require(
      body['publisher'] == 'wowgallery.sites' &&
          body['schemaVersion'] == 1 &&
          (body['generation'] as int) > 0,
      'Wrong publisher, schema or generation',
    );
    final seen = <String>{};
    final ordered = <String>[];
    final items = jsonMaps(body['plugins']);
    require(
      body['plugins'] is List &&
          items.length == (body['plugins'] as List).length,
      'Malformed catalog',
    );
    for (final item in items) {
      final id = item['id'] as String;
      ordered.add(id);
      final version = item['version'] as String;
      require(
        !{'device', 'webdav', 'smb'}.contains(id) && seen.add(id),
        'Unexpected ID $id',
      );
      final (_, archive) = await verifiedPackage(item, public, read);
      String unpack(String name) {
        final entry = archive.findFile(name)!;
        final value = utf8.decode(entry.content);
        if (sources != null) {
          require(
            value ==
                File('$sources/$id/$name')
                    .readAsStringSync()
                    .replaceAll('\r\n', '\n'),
            'Signed package differs from source $id/$name',
          );
        }
        return value;
      }

      final manifest = PluginManifest.fromJson(
        jsonMap(jsonDecode(unpack('manifest.json'))),
      );
      require(
        manifest.id == id &&
            manifest.version == version &&
            manifest.publisher == body['publisher'] &&
            manifest.name == item['name'],
        'Manifest mismatch $id',
      );
      require(
        !_hasDisallowedClientSecret(id, unpack('main.dart')),
        'OAuth parameter requires review',
      );
    }
    require(seen.isNotEmpty, 'Empty repository');
    if (sources != null) {
      final catalog =
          jsonDecode(File('$sources/catalog.json').readAsStringSync()) as List;
      require(jsonEncode(ordered) == jsonEncode(catalog), 'Catalog mismatch');
    }
    return (body: body, indexSha256: sha256.convert(indexBytes).toString());
  } finally {
    client.close(force: true);
  }
}
