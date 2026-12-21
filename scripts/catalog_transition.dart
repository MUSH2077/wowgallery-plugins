import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';

import 'plugin_messages.dart' show requirePlainPath;
import 'release_admission.dart';
import 'verify_repository.dart';

String _hash(List<int> bytes) => sha256.convert(bytes).toString();

List<int> _read(File file) {
  requirePlainDirectory(file.parent);
  requirePlainPath(file.path, FileSystemEntityType.file);
  return file.readAsBytesSync();
}

Map<String, dynamic> _json(List<int> bytes) =>
    jsonMap(jsonDecode(utf8.decode(bytes)));

Map<String, dynamic> _current(Map<String, dynamic> body) => {
  for (final item in jsonMaps(body['plugins']))
    item['id'] as String: {
      'version': item['version'],
      'sha256': item['sha256'],
    },
};

// Only an opaque digest travels in the signed payload. The full historical
// set stays in the private receipt, including IDs absent from public releases.
String _floorHash(Map<String, dynamic> floors) => _hash(
  utf8.encode(
    jsonEncode([
      for (final id in floors.keys.toList()..sort())
        [id, floors[id]['version'], floors[id]['sha256']],
    ]),
  ),
);

/// A private receipt pins one exact signed predecessor. A plugin that leaves
/// the listing keeps its version and byte floor across later generations.
class CatalogTransition {
  CatalogTransition._(this.plan, this.receipt, this.listed, this.expectedPin);
  final ReleasePlan plan;
  final Map<String, dynamic> receipt, listed;
  final String expectedPin;
  int get generation => receipt['generation'] as int;
  String get indexHash => receipt['indexSha256'] as String;
  List<String> get archived =>
      listed.keys.where((id) => !plan.distribution.contains(id)).toList();

  static CatalogTransition load(
    ReleasePlan plan,
    List<int> previous, {
    String expectedPin = pin,
  }) {
    final receipt = _json(
      _read(File('${plan.root.path}/review/continuity.json')),
    );
    final envelope = _json(previous);
    final body = jsonMap(jsonDecode(envelope['payload'] as String));
    require(
      receipt['schema'] == 1 &&
          receipt['publisher'] == 'wowgallery.sites' &&
          receipt['publicKeySha256'] == expectedPin &&
          receipt['indexSha256'] == _hash(previous) &&
          body['schemaVersion'] == 1 &&
          body['publisher'] == receipt['publisher'] &&
          _hash(base64Decode(envelope['publicKey'] as String)) == expectedPin &&
          receipt['generation'] == body['generation'] &&
          (body['generation'] as int) > 0,
      'Wrong predecessor or publisher',
    );
    final floors = jsonMap(receipt['floors']);
    final listed = _current(body);
    require(
      listed.isNotEmpty &&
          listed.length == (body['plugins'] as List).length &&
          listed.keys.every(
            (id) => jsonEncode(floors[id]) == jsonEncode(listed[id]),
          ),
      'Incomplete predecessor floors',
    );
    for (final entry in floors.entries) {
      final row = jsonMap(entry.value);
      require(
        RegExp(r'^[a-z][a-z0-9_.-]{0,63}$').hasMatch(entry.key) &&
            RegExp(r'^\d+\.\d+\.\d+$').hasMatch(row['version'] as String) &&
            RegExp(r'^[a-f0-9]{64}$').hasMatch(row['sha256'] as String),
        'Invalid historical floor',
      );
    }
    if (body.containsKey('continuitySha256') ||
        floors.length != listed.length) {
      require(
        body['continuitySha256'] == _floorHash(floors),
        'Historical floor digest differs',
      );
    }
    return CatalogTransition._(plan, receipt, listed, expectedPin);
  }

  String nextFloorHash(List<Map<String, dynamic>> items) => _floorHash({
    ...jsonMap(receipt['floors']),
    ..._current({'plugins': items}),
  });

  void checkVersion(String id, String version, String digest) {
    final prior = (receipt['floors'] as Map)[id];
    if (prior == null) return;
    final cmp = Version.parse(
      version,
    ).compareTo(Version.parse(prior['version'] as String));
    require(
      cmp > 0 || cmp == 0 && digest == prior['sha256'],
      'Historical versions are immutable: $id',
    );
  }

  Map<String, dynamic> proposal() => {
    'schema': 1,
    'publisher': receipt['publisher'],
    'publicKeySha256': expectedPin,
    'indexSha256': indexHash,
    'continuitySha256': _hash(utf8.encode(jsonEncode(receipt))),
    'admissionSha256': _hash(
      _read(File('${plan.root.path}/review/admission.json')),
    ),
    'generation': generation,
    'nextGeneration': plan.distribution.isEmpty ? null : generation + 1,
    'selected': plan.distribution,
    'signingSha256': plan.summary()['signingSha256'],
    'archiveOnly': plan.distribution.isEmpty ? <String>[] : archived,
  };

  void requireDecision({required bool migration}) {
    plan.requireSigning();
    if (!migration) {
      plan.requireSigning(previous: listed.keys);
      return;
    }
    require(archived.isNotEmpty, 'Use normal upgrade for a complete catalog');
    final approval = _json(
      _read(File('${plan.root.path}/review/migration.json')),
    );
    final date = approval['reviewedOn'];
    final expires = approval['expiresOn'];
    require(
      approval['decision'] == 'approved' &&
          jsonEncode(approval['transition']) == jsonEncode(proposal()) &&
          isReviewDate(date) &&
          (date as String).compareTo(todayUtc()) <= 0 &&
          isReviewDate(expires) &&
          (expires as String).compareTo(todayUtc()) >= 0 &&
          [
            'reviewer',
            'archiveReceipt',
            'channelHistory',
            'clientEvidence',
            'notification',
          ].every(
            (name) =>
                approval[name] is String &&
                (approval[name] as String).trim().isNotEmpty,
          ),
      'Missing, expired or stale migration decision',
    );
  }

  void requireDestination(Directory previous, Directory target) {
    plan.requireFreshStage(target);
    final old = previous.absolute.uri.normalizePath().toString().toLowerCase();
    require(
      !target.absolute.uri.normalizePath().toString().toLowerCase().startsWith(
        old,
      ),
      'Migration cannot write inside the archive',
    );
  }

  Future<void> verifyArchive(Directory previous) async {
    final verified = await verifyRepository(previous, expectedPin: expectedPin);
    require(verified.indexSha256 == indexHash, 'Changed archive');
  }

  Future<Map<String, dynamic>> successor(
    Directory candidate,
    Directory source, {
    required bool migration,
  }) async {
    requireDecision(migration: migration);
    plan.verifySigning(source);
    requirePlainDirectory(candidate);
    final next = await verifyRepository(
      candidate,
      sources: source.path,
      expectedPin: expectedPin,
    );
    require(
      next.body['generation'] == generation + 1,
      'Unexpected successor generation',
    );
    if (migration) {
      final files = {
        'index.json',
        'packages',
        for (final row in jsonMaps(next.body['plugins'])) row['url'] as String,
      };
      for (final entry in candidate.listSync(
        recursive: true,
        followLinks: false,
      )) {
        final relative = entry.path
            .substring(candidate.path.length + 1)
            .replaceAll('\\', '/');
        require(
          files.remove(relative) &&
              (relative == 'packages' ? entry is Directory : entry is File),
          'Unexpected migration artifact',
        );
      }
      require(files.isEmpty, 'Incomplete migration');
    }
    require(
      next.body['continuitySha256'] ==
          nextFloorHash(jsonMaps(next.body['plugins'])),
      'Missing or changed successor floors',
    );
    final current = _current(next.body);
    for (final entry in current.entries) {
      checkVersion(
        entry.key,
        entry.value['version'] as String,
        entry.value['sha256'] as String,
      );
    }
    return {
      ...receipt,
      'generation': generation + 1,
      'indexSha256': next.indexSha256,
      'floors': {...jsonMap(receipt['floors']), ...current},
    };
  }
}

Future<void> main(List<String> args) async {
  try {
    await _run(args);
  } on FormatException catch (error) {
    stderr.writeln('Catalog transition stopped. ${error.message}');
    exitCode = 1;
  }
}

Future<void> _run(List<String> args) async {
  if (args.length < 2)
    throw ArgumentError('Expected operation and previous directory');
  final plan = AdmissionInputs(Directory.current).reviewed();
  if (args.first != '--plan') plan.requireSigning();
  final previous = Directory(args[1]);
  final step = CatalogTransition.load(
    plan,
    _read(File('${previous.path}/index.json')),
  );
  void printJson(Object data) =>
      stdout.writeln(const JsonEncoder.withIndent('  ').convert(data));
  // A normal signing stage only contains the previously verified index.
  if (args.first != '--check-upgrade') await step.verifyArchive(previous);
  switch (args) {
    case ['--plan', _]:
      printJson(step.proposal());
    case ['--check-upgrade', _, final source]:
      step.requireDecision(migration: false);
      stdout.writeln(plan.verifySigning(Directory(source)));
    case ['--check-migration', _, final source, final target]:
      step.requireDecision(migration: true);
      step.requireDestination(previous, Directory(target));
      stdout.writeln(plan.verifySigning(Directory(source)));
    case [
      '--verify-migration' || '--verify-upgrade',
      _,
      final source,
      final target,
    ]:
      printJson(
        await step.successor(
          Directory(target),
          Directory(source),
          migration: args.first == '--verify-migration',
        ),
      );
    default:
      throw ArgumentError(
        'Expected --plan OLD, --check-upgrade OLD SOURCE, --check-migration OLD SOURCE NEW or --verify-{migration,upgrade} OLD SOURCE NEW',
      );
  }
}
