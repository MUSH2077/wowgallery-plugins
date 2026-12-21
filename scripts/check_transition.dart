import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';

import 'catalog_transition.dart';
import 'release_admission.dart';
import 'verify_repository.dart';

/// Called only with a disposable checkout and synthetic approvals. Neither a
/// seed file nor a change to a host trust store is needed for this round trip.
Future<void> exerciseTransition(
  Directory root,
  Directory temp,
  Map<String, dynamic> policy,
) async {
  final key = await Ed25519().newKeyPair();
  final fingerprint = sha256
      .convert((await key.extractPublicKey()).bytes)
      .toString();
  final old = Directory('${temp.path}/before');
  final stage = Directory('${temp.path}/subset');
  final next = Directory('${temp.path}/after');
  final oldIndex = File('${old.path}/index.json');
  void write(String name, Object value) {
    final file = File('${root.path}/review/$name.json');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode(value));
  }

  void pass(String label) => stdout.writeln('PASS transition $label');
  Future<void> rejects(String label, FutureOr<void> Function() action) async {
    try {
      await action();
    } on FormatException {
      pass('rejected $label');
      return;
    }
    throw StateError('Accepted $label');
  }

  write('admission', policy);
  final plan = AdmissionInputs(root).reviewed();
  plan.stage(stage);
  final source = Directory('${stage.path}/signing/plugins');
  final hash = plan.verifySigning(source);
  Future<void> sign({bool migrate = false, String? error}) async {
    final process = await Process.start(Platform.resolvedExecutable, [
      '--packages=${Directory.current.path}/.dart_tool/package_config.json',
      '${root.path}/scripts/release_source_plugins.dart',
      '--key-stdin',
      '--publisher-sha256',
      fingerprint,
      '--root',
      migrate ? source.path : '${root.path}/plugins',
      '--out',
      migrate ? next.path : old.path,
      if (migrate) ...[
        '--migrate-from',
        old.path,
        '--expected-input-sha256',
        hash,
      ],
      if (!oldIndex.existsSync()) '--initial-release',
    ], workingDirectory: root.path);
    final done = process.stdout.drain<void>();
    final stderr = process.stderr.transform(utf8.decoder).join();
    process.stdin.writeln(base64Encode(await key.extractPrivateKeyBytes()));
    await process.stdin.close();
    final rc = await process.exitCode;
    await done;
    final reason = await stderr;
    if (error == null
        ? rc != 0
        : (rc == 0 || !reason.contains(error) || next.existsSync())) {
      throw StateError('Unexpected transition result $rc: $reason');
    }
  }

  await sign();
  await sign();
  final verified = await verifyRepository(old, expectedPin: fingerprint);
  final rows = verified.body['plugins'] as List;
  final receipt = {
    'schema': 1,
    'publisher': 'wowgallery.sites',
    'publicKeySha256': fingerprint,
    'generation': 2,
    'indexSha256': verified.indexSha256,
    'floors': {
      for (final row in rows)
        row['id']: {'version': row['version'], 'sha256': row['sha256']},
    },
  };
  write('continuity', receipt);
  final bytes = oldIndex.readAsBytesSync();
  CatalogTransition load() =>
      CatalogTransition.load(plan, bytes, expectedPin: fingerprint);
  final step = load();
  await rejects(
    'unreviewed removal',
    () => step.requireDecision(migration: false),
  );
  await rejects(
    'production pin for fixture',
    () => CatalogTransition.load(plan, bytes),
  );
  await rejects(
    'missing migration approval',
    () => step.requireDecision(migration: true),
  );
  await rejects(
    'old archive as output',
    () => step.requireDestination(old, Directory('${old.path}/new')),
  );
  await rejects('existing target', () => step.requireDestination(old, stage));
  write('continuity', {...receipt, 'floors': {}});
  await rejects('missing current floor', load);
  write('continuity', receipt);
  await rejects(
    'wrong predecessor',
    () =>
        CatalogTransition.load(plan, [...bytes, 32], expectedPin: fingerprint),
  );

  final approval = {
    'decision': 'approved',
    'reviewer': 'offline fixture',
    'reviewedOn': '2026-01-01',
    'expiresOn': '2099-01-01',
    'channelHistory': 'fixture',
    'notification': 'fixture',
    'archiveReceipt': 'fixture',
    'clientEvidence': 'fixture',
    'transition': step.proposal(),
  };
  for (final change in [
    {'expiresOn': '2026-01-02'},
    {'notification': ''},
    {
      'transition': {...step.proposal(), 'archiveOnly': []},
    },
    {
      'transition': {...step.proposal(), 'signingSha256': '0' * 64},
    },
  ]) {
    write('migration', {...approval, ...change});
    await rejects(
      'invalid ${change.keys.single} decision',
      () => step.requireDecision(migration: true),
    );
  }
  await sign(migrate: true, error: 'stale migration decision');
  pass('signer blocked stale decision before creating output');
  write('migration', approval);
  final retired = rows.firstWhere((row) => step.archived.contains(row['id']));
  final path = File('${old.path}/${retired['url']}');
  final original = path.readAsBytesSync();
  path.writeAsBytesSync([...original, 0]);
  await rejects('archive package corruption', () => step.verifyArchive(old));
  path.writeAsBytesSync(original);
  await sign(migrate: true);
  final proposal = await step.successor(next, source, migration: true);
  if (proposal['generation'] != 3 ||
      (proposal['floors'] as Map).length != rows.length ||
      (await verifyRepository(old, expectedPin: fingerprint)).indexSha256 !=
          verified.indexSha256) {
    throw StateError('Lost history');
  }
  pass(
    '${rows.length} -> ${plan.distribution.length} at generation 3, archive intact',
  );
  final extra = path.copySync('${next.path}/${retired['url']}');
  await rejects(
    'unlisted historical package',
    () => step.successor(next, source, migration: true),
  );
  extra.deleteSync();
  Directory('${next.path}/.git').createSync();
  await rejects(
    'inherited repository history',
    () => step.successor(next, source, migration: true),
  );
  write('continuity', proposal);
  final future = CatalogTransition.load(
    plan,
    File('${next.path}/index.json').readAsBytesSync(),
    expectedPin: fingerprint,
  );
  future.requireDecision(migration: false);
  final id = retired['id'] as String;
  final version = retired['version'] as String;
  future.checkVersion(id, version, retired['sha256'] as String);
  await rejects(
    're-entry downgrade',
    () => future.checkVersion(id, '0.0.0', retired['sha256'] as String),
  );
  await rejects(
    're-entry same version drift',
    () => future.checkVersion(id, version, '0' * 64),
  );
  final floors = Map<String, dynamic>.of(
    proposal['floors'] as Map<String, dynamic>,
  )..remove(id);
  write('continuity', {...proposal, 'floors': floors});
  await rejects(
    'lost archived floor',
    () => CatalogTransition.load(
      plan,
      File('${next.path}/index.json').readAsBytesSync(),
      expectedPin: fingerprint,
    ),
  );
  pass('later upgrades preserve historical floors');
}
