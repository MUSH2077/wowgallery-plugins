import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';

import 'plugin_messages.dart';
import 'plugin_release_lock.dart';

/// Local-only exercise using an in-memory signer and disposable copies.
/// No production publisher credentials or repository access are needed.
Future<void> main() async {
  final folder = Directory.systemTemp.createTempSync('catalog-test-');
  try {
    await exercise(folder);
  } finally {
    folder.deleteSync(recursive: true);
  }
}

Future<void> exercise(
  Directory folder, {
  String sources = 'plugins',
  String? expectedInputs,
}) async {
  final key = await Ed25519().newKeyPair();
  final keyHash = sha256
      .convert((await key.extractPublicKey()).bytes)
      .toString();

  final input = '${folder.path}/plugins';
  final output = '${folder.path}/static';
  final ids = sourcePluginIds(sources);
  if (ids.isEmpty) throw StateError('Expected a source catalog');
  final target = ids.first;
  Directory(input).createSync();
  File('$sources/catalog.json').copySync('$input/catalog.json');
  for (final id in ids) {
    Directory('$input/$id').createSync();
    for (final file in ['manifest.json', 'i18n.json', 'main.dart']) {
      File('$sources/$id/$file').copySync('$input/$id/$file');
    }
  }
  final index = File('$output/index.json');
  Future<void> sign(
    String label, {
    bool initial = false,
    String? reject,
    String? checked,
  }) async {
    final before = index.existsSync() ? index.readAsStringSync() : null;
    final process = await Process.start(Platform.resolvedExecutable, [
      '--packages=.dart_tool/package_config.json',
      'scripts/release_source_plugins.dart',
      '--root',
      input,
      '--out',
      output,
      '--publisher-sha256',
      keyHash,
      '--key-stdin',
      if (initial) '--initial-release',
      if (checked != null) ...['--expected-input-sha256', checked],
    ]);
    final out = process.stdout.drain<void>();
    final errors = process.stderr.transform(utf8.decoder).join();
    process.stdin.writeln(base64Encode(await key.extractPrivateKeyBytes()));
    await process.stdin.close();
    final code = await process.exitCode;
    await out;
    final err = await errors;
    if (reject == null
        ? code != 0
        : (code == 0 ||
              !err.contains(reject) ||
              before !=
                  (index.existsSync() ? index.readAsStringSync() : null))) {
      throw StateError('Failed: $label, exit $code');
    }
    print('PASS $label');
  }

  Map payload() =>
      jsonDecode(jsonDecode(index.readAsStringSync())['payload'] as String)
          as Map;
  await sign('missing baseline', reject: 'previous signed index');
  if (expectedInputs != null) {
    await sign(
      'stale fingerprint',
      initial: true,
      checked: '0' * 64,
      reject: 'Signing inputs differ',
    );
  }
  await sign('bootstrap', initial: true, checked: expectedInputs);
  await sign(
    'bootstrap over existing baseline',
    initial: true,
    reject: 'previous signed index',
  );
  // An older ZIP encoder can produce another valid representation of the
  // very same sources. Sign it with the disposable fixture identity only.
  final envelope = jsonDecode(index.readAsStringSync()) as Map;
  final baseline = payload();
  final retained = (baseline['plugins'] as List).last as Map;
  final package = File('$output/${retained['url']}');
  final archive = ZipDecoder().decodeBytes(package.readAsBytesSync());
  final alternate = ZipEncoder().encode(archive, modified: DateTime.utc(2010));
  final hash = sha256.convert(alternate).toString();
  if (hash == retained['sha256']) throw StateError('ZIP fixture unchanged');
  retained['sha256'] = hash;
  retained['url'] =
      'packages/${retained['id']}-${retained['version']}-${hash.substring(0, 12)}.wgp';
  final saved = File('$output/${retained['url']}');
  saved.writeAsBytesSync(alternate);
  final signer = Ed25519();
  Future<String> signature(List<int> data) async =>
      base64Encode((await signer.sign(data, keyPair: key)).bytes);
  Future<void> writeBaseline() async {
    final text = jsonEncode(baseline);
    envelope['payload'] = text;
    envelope['signature'] = await signature(utf8.encode(text));
    index.writeAsStringSync(jsonEncode(envelope));
  }

  retained['signature'] = await signature(alternate);
  await writeBaseline();
  await sign('preserve prior encoding');
  final carried = (payload()['plugins'] as List).last;
  if (jsonEncode(carried) != jsonEncode(retained) ||
      sha256.convert(saved.readAsBytesSync()).toString() != hash) {
    throw StateError('Published archive changed');
  }
  await writeBaseline();
  saved.writeAsBytesSync([...alternate, 0]);
  await sign('corrupt predecessor', reject: 'Wrong digest');
  saved.deleteSync();
  await sign('missing predecessor', reject: 'Missing or linked');
  saved.writeAsBytesSync(alternate);
  final url = retained['url'];
  retained['url'] = '../package.wgp';
  await writeBaseline();
  await sign('unsafe prior URL', reject: 'Unsafe path');
  retained['url'] = url;
  retained['signature'] = await signature([0]);
  await writeBaseline();
  await sign('bad package signature', reject: 'Invalid signature');
  retained['signature'] = await signature(alternate);
  await writeBaseline();
  final source = File('$input/${retained['id']}/manifest.json');
  final before = source.readAsStringSync();
  source.writeAsStringSync('$before\n');
  await sign(
    'changed manifest under prior encoding',
    reject: 'versions are immutable',
  );
  source.writeAsStringSync(before);

  final original = index.readAsStringSync();
  final oldPayload = payload();
  final root = Directory(input);
  final distribution = Directory(output);
  final snapshot = await releaseInventory(root, distribution: distribution);
  File('$input/release.lock.json').writeAsStringSync(jsonEncode(snapshot));
  await verifyReleaseLock(root, distribution: distribution);
  final tamper = jsonDecode(original);
  tamper['payload'] += ' ';
  index.writeAsStringSync(jsonEncode(tamper));
  await sign('tampered baseline', reject: 'publisher identity');
  index.writeAsStringSync(original);
  final catalog = File('$input/catalog.json');
  final list = catalog.readAsStringSync();
  if (ids.length > 1) {
    catalog.writeAsStringSync(
      jsonEncode((jsonDecode(list) as List)..removeLast()),
    );
    await sign('unreviewed removal', reject: 'Unreviewed plugin removal');
  }
  catalog.writeAsStringSync(list);
  final code = File('$input/$target/main.dart');
  code.writeAsStringSync('${code.readAsStringSync()}\n');
  await sign('same-version change', reject: 'versions are immutable');
  final manifest = File('$input/$target/manifest.json');
  final old = manifest.readAsStringSync();
  final oldVersion = jsonDecode(old)['version'] as String;
  final numbers = oldVersion.split('.').map(int.parse).toList();
  if (numbers.any((value) => value > 0)) {
    manifest.writeAsStringSync(
      jsonEncode(jsonDecode(old)..['version'] = '0.0.0'),
    );
    await sign('downgrade', reject: 'versions are immutable');
  }
  numbers[2]++;
  manifest.writeAsStringSync(
    jsonEncode(jsonDecode(old)..['version'] = numbers.join('.')),
  );
  await sign('independent version increase');
  final next = payload();
  if (next['generation'] != 2) throw StateError('generation');
  final changed = <String>[];
  for (final item in next['plugins']) {
    final prior = (oldPayload['plugins'] as List).singleWhere(
      (p) => p['id'] == item['id'],
    );
    if (prior['sha256'] != item['sha256']) changed.add(item['id']);
    if (!File('$output/${prior['url']}').existsSync())
      throw StateError('lost rollback');
  }
  if (changed.length != 1 || changed.single != target)
    throw StateError('unrelated change');
  try {
    await verifyReleaseLock(root, distribution: distribution);
    throw StateError('Stale lock accepted');
  } on FormatException catch (error) {
    if (!error.message.contains('differs from reviewed')) rethrow;
  }
  stdout.writeln(
    'PASS one independent upgrade, ${ids.length - 1} unchanged, all previous bytes retained, stale lock rejected',
  );
}
