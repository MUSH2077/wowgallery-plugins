import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'plugin_messages.dart' show requirePlainPath;

const pin = 'd9e3850d0b48f272ee35628f8f1f2fa71f319f4a2e393f94662bddb37f877f16';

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

// The CLI always uses the fixed team fingerprint. Local fixtures supply their
// own identity to the same verifier without changing production trust.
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
    final file = File('${root.path}/$path');
    requirePlainPath(file.path, FileSystemEntityType.file);
    require(
      file.lengthSync() <=
          (path == 'index.json' ? 1500 * 1024 : 4 * 1024 * 1024),
      'Oversize $path',
    );
    final data = await file.readAsBytes();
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
    Future<void> verify(List<int> data, String signature) async {
      require(
        await Ed25519().verify(
          data,
          signature: Signature(
            base64Decode(signature),
            publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
          ),
        ),
        'Invalid signature',
      );
    }

    final payload = index['payload'] as String;
    require(payload.length <= 1024 * 1024, 'Oversize signed payload');
    await verify(utf8.encode(payload), index['signature'] as String);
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
      final hash = item['sha256'] as String;
      final path = item['url'] as String;
      require(
        RegExp(r'^[a-z][a-z0-9_.-]{0,63}$').hasMatch(id) &&
            !{'device', 'webdav', 'smb', 'pixiv'}.contains(id) &&
            seen.add(id),
        'Unexpected ID $id',
      );
      require(
        RegExp(r'^\d+\.\d+\.\d+$').hasMatch(version) &&
            RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) &&
            path == 'packages/$id-$version-${hash.substring(0, 12)}.wgp',
        'Unsafe path',
      );
      final bytes = await read(path);
      require(sha256.convert(bytes).toString() == hash, 'Wrong digest $id');
      await verify(bytes, item['signature'] as String);
      final archive = ZipDecoder().decodeBytes(bytes, verify: true);
      require(archive.files.length == 2, 'Unexpected archive entries $id');
      String unpack(String name) {
        final entry = archive.findFile(name)!;
        require(
          entry.isFile && entry.size < 4 * 1024 * 1024,
          'Invalid entry $name',
        );
        final value = utf8.decode(entry.content);
        if (sources != null) {
          require(
            value ==
                File(
                  '$sources/$id/$name',
                ).readAsStringSync().replaceAll('\r\n', '\n'),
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
        !unpack('main.dart').contains('client_secret'),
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
