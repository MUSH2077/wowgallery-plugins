import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';

import 'plugin_messages.dart';
import 'catalog_transition.dart';
import 'release_admission.dart' show AdmissionInputs;
import 'verify_repository.dart' show pin, readLocalPackage, verifiedPackage;

String releaseInputFingerprint(List<List<String>> inputs) =>
    sha256.convert(utf8.encode(jsonEncode(inputs))).toString();

Future<void> main(List<String> arguments) async {
  String option(String name, String fallback) {
    final index = arguments.indexOf(name);
    return index < 0 ? fallback : arguments[index + 1];
  }

  final migration = arguments.contains('--migrate-from');
  if (migration &&
      (!arguments.contains('--key-stdin') ||
          arguments.contains('--initial-release') ||
          !arguments.contains('--expected-input-sha256') ||
          !arguments.contains('--out'))) {
    throw const FormatException(
      'Migration requires reviewed inputs, a fresh destination and pinned signing',
    );
  }
  // Check a requested team channel before touching key input. The later
  // check against the actual publisher remains mandatory for every signer.
  if (option('--publisher-sha256', '') == pin) {
    if (!arguments.contains('--key-stdin') ||
        arguments.contains('--initial-release') ||
        arguments.contains('--generate-key') ||
        arguments.contains('--key')) {
      throw StateError('Existing site publisher requires guarded input');
    }
    final plan = AdmissionInputs(Directory.current).reviewed();
    if (plan.verifySigning(Directory(option('--root', 'plugins'))) !=
        option('--expected-input-sha256', '')) {
      throw StateError('Expected approved site distribution inputs');
    }
  }
  final keyFile = File(option('--key', ''));
  final fromPipe = arguments.contains('--key-stdin');
  if (fromPipe &&
      (arguments.contains('--generate-key') ||
          keyFile.path.isNotEmpty ||
          !arguments.contains('--publisher-sha256'))) {
    throw const FormatException('Piped signing requires one pinned publisher');
  }
  if (!fromPipe && keyFile.path.isEmpty)
    throw const FormatException(
      'Provide --key pointing to an ignored or external Ed25519 key file',
    );
  final algorithm = Ed25519();
  if (arguments.contains('--generate-key')) {
    if (await keyFile.exists())
      throw StateError('Refusing to replace an existing publisher key');
    final generated = await algorithm.newKeyPair();
    await keyFile.parent.create(recursive: true);
    await keyFile.writeAsString(
      base64Encode(await generated.extractPrivateKeyBytes()),
      flush: true,
    );
  }
  final key = await algorithm.newKeyPairFromSeed(
    base64Decode(
      (fromPipe
              ? await stdin.transform(utf8.decoder).join()
              : await keyFile.readAsString())
          .trim(),
    ),
  );
  final public = await key.extractPublicKey();
  if (arguments.contains('--publisher-sha256') &&
      sha256.convert(public.bytes).toString() !=
          option('--publisher-sha256', '')) {
    throw StateError('Unexpected signing identity');
  }
  final root = Directory(option('--root', 'plugins'));
  final output = Directory(option('--out', 'plugins/repository'));
  final ids = sourcePluginIds(root.path);
  final entries = <Map<String, dynamic>>[];
  String? publisher;
  final manifests = <String, (String, PluginManifest, String)>{};
  for (final id in ids) {
    final manifestText = await File('${root.path}/$id/manifest.json')
        .readAsString()
        .then((value) => value.replaceAll('\r\n', '\n'));
    final manifest = PluginManifest.fromJson(jsonMap(jsonDecode(manifestText)));
    publisher ??= manifest.publisher;
    if (manifest.publisher != publisher || manifest.id != id)
      throw const FormatException(
        'A repository must have one publisher and matching plugin ids',
      );
    final source = (await File(
      '${root.path}/$id/main.dart',
    ).readAsString()).replaceAll('\r\n', '\n');
    // Old third-party packages without an authored catalog retain their format.
    final directory = Directory('${root.path}/$id');
    if (File('${directory.path}/i18n.json').existsSync()) {
      PluginMessages.read(directory)
          .validateGenerated(manifest.localization, source);
    }
    manifests[id] = (manifestText, manifest, source);
  }
  final expectedInputs = option('--expected-input-sha256', '');
  // Also enforce the reviewed projection for direct invocations with the
  // team identity. Ephemeral test signers never receive production trust.
  final fingerprint = sha256.convert(public.bytes).toString();
  final guarded = fingerprint == pin || migration;
  if (guarded && arguments.contains('--initial-release')) {
    throw StateError('Established publisher requires a reviewed predecessor');
  }
  final reviewed = guarded
      ? AdmissionInputs(Directory.current).reviewed()
      : null;
  if (reviewed != null) {
    if (migration) reviewed.requireFreshStage(output);
    if (!fromPipe || reviewed.verifySigning(root) != expectedInputs) {
      throw StateError('Expected approved site distribution inputs');
    }
  }
  if (expectedInputs.isNotEmpty &&
      releaseInputFingerprint([
            for (final id in ids) [id, manifests[id]!.$1, manifests[id]!.$3],
          ]) !=
          expectedInputs) {
    throw StateError('Signing inputs differ from the checked source snapshot');
  }
  final retained = <String>{};
  final candidates = <String, (PluginManifest, List<int>, String, String)>{};
  for (final id in ids) {
    final (manifestText, manifest, source) = manifests[id]!;
    final archive = Archive();
    for (final entry in {
      'manifest.json': manifestText,
      'main.dart': source,
    }.entries) {
      final bytes = utf8.encode(entry.value);
      final file = ArchiveFile(entry.key, bytes.length, bytes)..lastModTime = 0;
      archive.addFile(file);
    }
    final bytes = ZipEncoder().encode(archive);
    final digest = sha256.convert(bytes).toString();
    final name = '$id-${manifest.version}-${digest.substring(0, 12)}.wgp';
    candidates[id] = (manifest, bytes, digest, name);
  }
  // Check the exact archive snapshots before writing any distribution output.
  var generation = 1;
  final previousDir = migration
      ? Directory(option('--migrate-from', ''))
      : output;
  final existingIndex = File('${previousDir.path}/index.json');
  CatalogTransition? step;
  final havePrevious = await existingIndex.exists();
  if (fromPipe && arguments.contains('--initial-release') == havePrevious) {
    throw StateError('Use an empty initial release or a previous signed index');
  }
  if (havePrevious) {
    requirePlainPath(existingIndex.path, FileSystemEntityType.file);
    final priorBytes = await existingIndex.readAsBytes();
    final envelope = jsonMap(jsonDecode(utf8.decode(priorBytes)));
    final payload = envelope['payload'] as String;
    if (envelope['publicKey'] != base64Encode(public.bytes) ||
        !await algorithm.verify(
          utf8.encode(payload),
          signature: Signature(
            base64Decode(envelope['signature'] as String),
            publicKey: public,
          ),
        )) {
      throw StateError('Existing signed publisher identity must be retained');
    }
    final previous = jsonMap(jsonDecode(payload));
    generation = (previous['generation'] as int? ?? 0) + 1;
    if (previous['publisher'] != publisher) {
      throw StateError('Existing publisher name must be retained');
    }
    if (reviewed != null) {
      step = CatalogTransition.load(
        reviewed,
        priorBytes,
        expectedPin: fingerprint,
      );
      step.requireDecision(migration: migration);
      if (migration) {
        step.requireDestination(previousDir, output);
        await step.verifyArchive(previousDir);
      }
    }
    for (final entry in jsonMaps(previous['plugins'])) {
      final candidate = candidates[entry['id']];
      if (candidate == null) {
        if (fromPipe && !(migration && step!.archived.contains(entry['id']))) {
          throw StateError('Unreviewed plugin removal from the catalog');
        }
        continue;
      }
      final manifest = candidate.$1;
      final id = manifest.id;
      final comparison = Version.parse(manifest.version)
          .compareTo(Version.parse(entry['version'] as String));
      if (comparison < 0)
        throw StateError('Published plugin versions are immutable');
      if (comparison != 0) continue;

      // ZIP metadata can change across encoders. Carry forward only the
      // authenticated original bytes, bound to the exact reviewed snapshot.
      final (bytes, archive) = await verifiedPackage(
        entry,
        public,
        (path) => readLocalPackage(previousDir, path),
      );
      final (text, _, source) = manifests[id]!;
      bool matches(String file, String expected) =>
          sha256.convert(archive.findFile(file)!.content) ==
          sha256.convert(utf8.encode(expected));
      if (entry['version'] != manifest.version ||
          !retained.add(id) ||
          !matches('manifest.json', text) ||
          !matches('main.dart', source)) {
        throw StateError('Published plugin versions are immutable');
      }
      candidates[id] = (
        manifest,
        bytes,
        entry['sha256'] as String,
        (entry['url'] as String).substring('packages/'.length),
      );
    }
    for (final id in ids) {
      step?.checkVersion(id, candidates[id]!.$1.version, candidates[id]!.$3);
    }
  }
  final stage = migration
      ? await output.parent.createTemp('.catalog-')
      : output;
  try {
    await Directory('${stage.path}/packages').create(recursive: true);
    for (final id in ids) {
      final (manifest, bytes, digest, name) = candidates[id]!;
      if (migration || !retained.contains(id)) {
        await File('${stage.path}/packages/$name')
            .writeAsBytes(bytes, flush: true);
      }
      final signature = await algorithm.sign(bytes, keyPair: key);
      entries.add({
        'id': id,
        'name': manifest.name,
        'version': manifest.version,
        'url': 'packages/$name',
        'sha256': digest,
        'signature': base64Encode(signature.bytes),
      });
    }
    final payload = jsonEncode({
      'schemaVersion': 1,
      if (fromPipe) 'generation': generation,
      if (step != null) 'continuitySha256': step.nextFloorHash(entries),
      'publisher': publisher,
      'plugins': entries,
    });
    final signed = await algorithm.sign(utf8.encode(payload), keyPair: key);
    await File('${stage.path}/index.json').writeAsString(
      jsonEncode({
        'payload': payload,
        'publicKey': base64Encode(public.bytes),
        'signature': base64Encode(signed.bytes),
      }),
      flush: true,
    );
    if (migration) {
      await step!.successor(stage, root, migration: true);
      reviewed!.requireFreshStage(output);
      await stage.rename(output.path);
    }
  } finally {
    if (migration && await stage.exists()) await stage.delete(recursive: true);
  }
  stdout.writeln(
    'Signed ${entries.length} plugins; publisher fingerprint ${sha256.convert(public.bytes)}',
  );
}
