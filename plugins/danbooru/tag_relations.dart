// Read only direct relationships. Never use implied_from/implied_to: those
// searches walk the graph in Danbooru's TagImplication model.
Future<Map<String, dynamic>> dbTagRelations(
  String operation,
  Map parameters,
) async {
  final query = parameters['query'];
  if (query is! String || query.isEmpty || RegExp(r'\s').hasMatch(query)) {
    throw DbFailure('请输入一个明确标签', 'query', messageKey: 'tagRelationSingle');
  }
  final cursor = parameters['cursor'];
  final page = cursor is Map ? cursor['nextPage'] : 1;
  if (page is! int || page < 1) {
    throw DbFailure('标签关系分页无效', 'protocol', messageKey: 'tagRelationCursor');
  }
  var canonical = query;
  final aliases = operation == 'tagAliases';
  {
    // Resolve at most one active direct alias; do not follow malformed chains.
    final resolved = dbRows(
      await dbHttp(
        '/tag_aliases.json',
        query: {
          'search[antecedent_name]': query,
          'search[status]': 'active',
          'limit': 2,
        },
      ),
    );
    final names = <String>[];
    for (final row in resolved) {
      if (row['status'] != 'active' || row['antecedent_name'] != query)
        continue;
      final name = row['consequent_name'];
      if (name is! String ||
          name.isEmpty ||
          RegExp(r'\s').hasMatch(name) ||
          name == query) {
        throw DbFailure(
          '标签关系数据无效',
          'protocol',
          messageKey: 'tagRelationInvalid',
        );
      }
      if (!names.contains(name)) names.add(name);
    }
    if (names.length > 1)
      throw DbFailure('标签关系数据无效', 'protocol', messageKey: 'tagRelationInvalid');
    if (names.isNotEmpty) canonical = names.first;
  }
  final field = aliases || operation == 'tagImplicationsIn'
      ? 'consequent_name'
      : 'antecedent_name';
  final selected = canonical;
  final rows = dbRows(
    await dbHttp(
      aliases ? '/tag_aliases.json' : '/tag_implications.json',
      query: {
        'search[$field]': selected,
        'search[status]': 'active',
        'limit': 30,
        'page': page,
      },
    ),
  );
  final tags = <Map<String, dynamic>>[];
  final seen = <String>[];
  for (final row in rows) {
    // Do not trust filtering alone, and never present inactive rows as valid.
    if (row['status'] != 'active' || row[field] != selected) continue;
    final name =
        row[field == 'antecedent_name' ? 'consequent_name' : 'antecedent_name'];
    if (name is! String || name.isEmpty || RegExp(r'\s').hasMatch(name)) {
      throw DbFailure('标签关系数据无效', 'protocol', messageKey: 'tagRelationInvalid');
    }
    if (name != selected && !seen.contains(name)) {
      seen.add(name);
      tags.add({'name': name});
    }
  }
  return {
    'canonicalName': canonical,
    'tags': tags,
    // Count raw rows: filtering must not falsely truncate a full server page.
    'cursor': rows.length < 30 ? null : {'nextPage': page + 1},
  };
}
