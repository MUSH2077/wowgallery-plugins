part of 'release_admission.dart';

// An approval covers a complete generated package. Modes only describe the
// review surface. They cannot disable a branch in the interpreter.
final _hashPattern = RegExp(r'^[a-f0-9]{64}$');
final _namePattern = RegExp(r'^[a-zA-Z][a-zA-Z0-9_.-]{0,79}$');

bool _names(Object? value) =>
    value is List &&
    value.isNotEmpty &&
    value.every((v) => v is String && _namePattern.hasMatch(v) && v != 'all') &&
    value.toSet().length == value.length;

Map<String, dynamic> _boundRecord(Directory root, String path, Object? hash) {
  _require(
    hash is String && _hashPattern.hasMatch(hash),
    'Invalid receipt digest',
  );
  final bytes = _read(root, path);
  _require(_digest(bytes) == hash, 'Stale review file: $path');
  final value = jsonDecode(utf8.decode(bytes));
  _require(
    value is Map<String, dynamic> && value['schema'] == 1,
    'Invalid review file: $path',
  );
  return value as Map<String, dynamic>;
}

class _Coverage {
  final required = <String, Set<String>>{};
  final covered = <String, Set<String>>{};
  final conditions = <String, String>{};
  final live = <String>{};
  final List<String> blockers = [];
  bool get complete =>
      blockers.isEmpty &&
      required.isNotEmpty &&
      required.entries.every((m) => covered[m.key]!.containsAll(m.value));

  Map<String, dynamic> summary() => {
    'complete': complete,
    'blockers': blockers,
    'modes': [
      for (final row in required.entries)
        {
          'id': row.key,
          'condition': conditions[row.key],
          'requiresLive': live.contains(row.key),
          'approved': covered[row.key]!.toList()..sort(),
          'missing': row.value.difference(covered[row.key]!).toList()..sort(),
        },
    ],
  };
}

_Coverage _coverage(
  Directory root,
  Map<String, dynamic> row,
  _Candidate plugin,
  String scaffold, {
  required bool selected,
}) {
  final id = row['id'] as String;
  final result = _Coverage();
  if (plugin.status != null && plugin.status != 'verified') {
    result.blockers.add('service-unverified');
  }
  final digest = row['surfaceSha256'];
  if (digest == null) {
    _require(
      !selected && !row.containsKey('modeReceipts'),
      'No reviewed modes: $id',
    );
    result.blockers.add('no-declaration');
    return result;
  }
  final surface = _boundRecord(root, 'review/surfaces/$id.json', digest);
  final modes = surface['modes'];
  _require(
    surface['id'] == id &&
        surface['version'] == plugin.version &&
        surface['inputsSha256'] == row['inputsSha256'] &&
        ['permissions', 'domains', 'requiredHostCapabilities'].every(
          (k) => jsonEncode(surface[k]) == jsonEncode(plugin.manifest[k]),
        ) &&
        modes is List &&
        modes.isNotEmpty,
    'Declaration and package disagree: $id',
  );
  for (final mode in modes as List) {
    _require(
      mode is Map<String, dynamic> &&
          _names([mode['id']]) &&
          mode['requiresLive'] is bool &&
          _text(mode['condition']) &&
          _names(mode['capabilities']),
      'Invalid mode or capabilities: $id',
    );
    final name = mode['id'] as String;
    final capabilities = (mode['capabilities'] as List).cast<String>().toSet();
    _require(
      !result.required.containsKey(name) &&
          (plugin.status == null || capabilities.contains('imageSearch')),
      'Duplicate or incomplete mode: $id/$name',
    );
    if (plugin.status != null || mode['requiresLive'] == true)
      result.live.add(name);
    result.required[name] = capabilities;
    result.covered[name] = <String>{};
    result.conditions[name] = mode['condition'] as String;
  }

  // Receipts are private, content-addressed and bound to one mode. A reviewer
  // can split a mode across receipts, but each capability can be granted once.
  String? sourceCommit;
  final receipts = row.containsKey('modeReceipts')
      ? row['modeReceipts']
      : const [];
  _require(receipts is List, 'Invalid receipt list: $id');
  for (final hash in receipts as List) {
    _require(
      hash is String && _hashPattern.hasMatch(hash),
      'Invalid receipt: $id',
    );
    final r = _boundRecord(root, 'review/evidence/$hash.json', hash);
    final mode = r['mode'];
    _require(
      r['decision'] == 'approved' &&
          r['outcome'] == 'passed' &&
          r['channel'] == 'wowgallery.sites' &&
          r['id'] == id &&
          r['version'] == plugin.version &&
          r['surfaceSha256'] == digest &&
          r['inputsSha256'] == row['inputsSha256'] &&
          r['scaffoldSha256'] == scaffold &&
          r['implementationRevision'] == row['revision'] &&
          r['sourceCommit'] is String &&
          RegExp(r'^[a-f0-9]{40}$').hasMatch(r['sourceCommit'] as String) &&
          (sourceCommit == null || sourceCommit == r['sourceCommit']) &&
          ['reviewer', 'terms', 'privacy', 'tests'].every((k) => _text(r[k])) &&
          (r['verification'] == 'live' ||
              !result.live.contains(mode) && r['verification'] == 'offline') &&
          isReviewDate(r['reviewedOn']) &&
          isReviewDate(r['expiresOn']) &&
          (r['reviewedOn'] as String).compareTo(row['reviewedOn'] as String) >=
              0 &&
          (r['reviewedOn'] as String).compareTo(todayUtc()) <= 0 &&
          (r['expiresOn'] as String).compareTo(todayUtc()) >= 0 &&
          mode is String &&
          result.required.containsKey(mode) &&
          _names(r['capabilities']),
      'Stale or incomplete mode evidence: $id',
    );
    sourceCommit = r['sourceCommit'] as String;
    for (final capability in (r['capabilities'] as List).cast<String>()) {
      _require(
        result.required[mode]!.contains(capability) &&
            result.covered[mode]!.add(capability),
        'Unknown or duplicate approval: $id/$mode/$capability',
      );
    }
    if (selected) {
      final release = row['release'];
      _require(
        release is Map &&
            release['sourceCommit'] == sourceCommit &&
            isReviewDate(release['reviewedOn']) &&
            isReviewDate(release['expiresOn']) &&
            (release['reviewedOn'] as String).compareTo(
                  r['reviewedOn'] as String,
                ) >=
                0 &&
            (release['expiresOn'] as String).compareTo(
                  r['expiresOn'] as String,
                ) <=
                0,
        'Release exceeds evidence window: $id',
      );
    }
  }
  if (result.required.keys.any(
    (name) => result.covered[name]!.length != result.required[name]!.length,
  )) {
    result.blockers.add('missing-capabilities');
  }
  return result;
}
