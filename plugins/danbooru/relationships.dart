// Read-only relationship navigation; the pool's post_ids remain authoritative.
String dbRelationshipId(dynamic value) {
  final id = '$value';
  if (!RegExp(r'^[1-9][0-9]{0,31}$').hasMatch(id)) {
    throw DbFailure(
      pluginTextFallback('relationshipInvalidInput'),
      'query',
      messageKey: 'relationshipInvalidInput',
    );
  }
  return id;
}

Map<String, dynamic> dbRelationshipAction(String operation, String key) => {
  'id': operation,
  'operation': operation,
  'page': true,
  'label': pluginTextFallback(key),
  'labelKey': key,
};

void dbRelationshipUnknown(Map work, List actions, String key) {
  work['relationshipStatus'] = 'unknown';
  work['relationshipNotice'] = {
    'notice': pluginTextFallback(key),
    'noticeKey': key,
  };
  actions.add(dbRelationshipAction('postPools', 'relationshipRetryPools'));
}

Future<void> dbAttachRelationships(Map work, Map raw, String id) async {
  final actions = <Map<String, dynamic>>[];
  if (raw['parent_id'] is num && raw['parent_id'] > 0) {
    actions.add(dbRelationshipAction('parentWork', 'relationshipParent'));
  }
  if (raw['has_children'] == true) {
    actions.add(dbRelationshipAction('childWorks', 'relationshipChildren'));
  }
  try {
    final pools = await dbHttp(
      '/pools.json',
      query: {'search[post_ids_include_any]': id, 'only': 'id', 'limit': 1},
    );
    // Optional metadata must not reject an otherwise valid artwork. Validate
    // this bounded response without throwing from synchronous parser helpers.
    var valid = false;
    if (pools is List && pools.length <= 1) {
      valid = true;
      for (final pool in pools) {
        if (pool is! Map) {
          valid = false;
          break;
        }
        if (!RegExp(r'^[1-9][0-9]{0,31}$').hasMatch('${pool['id']}')) {
          valid = false;
          break;
        }
      }
    }
    if (!valid) {
      dbRelationshipUnknown(work, actions, 'relationshipReadFailed');
    } else {
      if (pools.isNotEmpty) {
        actions.add(dbRelationshipAction('postPools', 'relationshipPools'));
      }
      work['relationshipStatus'] = 'known';
    }
  } on DbFailure catch (error) {
    final key = error.code == 'rate_limit'
        ? 'relationshipRateLimit'
        : ['permission', 'auth'].contains(error.code)
        ? 'relationshipRestricted'
        : 'relationshipReadFailed';
    dbRelationshipUnknown(work, actions, key);
  }
  work['relationshipActions'] = actions;
}

Map<String, dynamic> dbRelationshipUnavailable(
  String id,
  String key, {
  String? recordId,
}) => {
  'id': recordId ?? id,
  'kind': 'orderedEntry',
  'contentType': 'unavailable',
  'notice': pluginTextFallback(key),
  'noticeKey': key,
  'url': 'https://danbooru.donmai.us/posts/$id',
};

Map<String, dynamic> dbRelationshipRecord(Map raw, {String? recordId}) {
  final work = dbPost(raw);
  final id = '${work['id']}';
  final assets = work['assets'] is List ? work['assets'] : [];
  final previews = <Map<String, dynamic>>[];
  if (assets.isNotEmpty && assets.first is Map) {
    final asset = assets.first;
    final resource = asset['thumbnailResource'];
    final url = asset['thumbnailUrl'] ?? asset['previewUrl'];
    if (resource is Map || url is String && url.isNotEmpty)
      previews.add({
        'id': asset['id'],
        if (resource is Map) 'thumbnailResource': resource,
        if (url is String) 'thumbnailUrl': url,
      });
  }
  final noticeKey = previews.isEmpty
      ? 'relationshipMediaUnavailable'
      : raw['is_deleted'] == true
      ? 'relationshipDeletedWork'
      : null;
  return {
    'id': recordId ?? id,
    'kind': 'orderedEntry',
    'contentType': 'work',
    'title': work['title'],
    'creator': work['creator'],
    'work': {...work, 'assets': previews, 'mediaComplete': false},
    if (noticeKey != null) 'notice': pluginTextFallback(noticeKey),
    if (noticeKey != null) 'noticeKey': noticeKey,
  };
}

Future<Map<String, dynamic>> dbParentWork(String input) async {
  final id = dbRelationshipId(input);
  final raw = await dbHttp('/posts/$id.json', query: {'only': 'id,parent_id'});
  if (raw is! Map || '${raw['id']}' != id)
    throw DbFailure(
      pluginTextFallback('relationshipProtocol'),
      'protocol',
      messageKey: 'relationshipProtocol',
    );
  final parent = raw['parent_id'];
  if (parent == null) return {'records': [], 'cursor': null};
  final parentId = dbRelationshipId(parent);
  try {
    final post = await dbHttp(
      '/posts/$parentId.json',
      query: {'only': dbPostSelection()},
    );
    if (post is! Map || '${post['id']}' != parentId)
      throw DbFailure(
        pluginTextFallback('relationshipProtocol'),
        'protocol',
        messageKey: 'relationshipProtocol',
      );
    return {
      'records': [dbRelationshipRecord(post)],
      'cursor': null,
    };
  } on DbFailure catch (error) {
    if (['content', 'permission'].contains(error.code))
      return {
        'records': [
          dbRelationshipUnavailable(parentId, 'relationshipWorkUnavailable'),
        ],
        'cursor': null,
      };
    rethrow;
  }
}

Future<Map<String, dynamic>> dbChildWorks(String input, Map parameters) async {
  final id = dbRelationshipId(input);
  final cursor = parameters['cursor'];
  if (cursor != null &&
      (cursor is! Map ||
          cursor['parentId'] != id ||
          cursor['beforeId'] is! String)) {
    throw DbFailure(
      pluginTextFallback('relationshipInvalidInput'),
      'query',
      messageKey: 'relationshipInvalidInput',
    );
  }
  final before = cursor == null ? null : dbRelationshipId(cursor['beforeId']);
  final rows = dbRows(
    await dbHttp(
      '/posts.json',
      query: {
        'tags': 'parent:$id -id:$id',
        'limit': 30,
        'page': before == null ? 1 : 'b$before',
      },
    ),
  );
  if (rows.any((row) => '${row['parent_id']}' != id && '${row['id']}' != id)) {
    throw DbFailure(
      pluginTextFallback('relationshipProtocol'),
      'protocol',
      messageKey: 'relationshipProtocol',
    );
  }
  var previous = before;
  for (final row in rows) {
    final childId = dbRelationshipId(row['id']);
    if (previous != null &&
        (childId.length > previous.length ||
            childId.length == previous.length &&
                childId.compareTo(previous) >= 0)) {
      throw DbFailure(
        pluginTextFallback('relationshipProtocol'),
        'protocol',
        messageKey: 'relationshipProtocol',
      );
    }
    previous = childId;
  }
  return {
    'records': [
      for (final row in rows)
        if ('${row['parent_id']}' == id && '${row['id']}' != id)
          dbRelationshipRecord(row),
    ],
    'cursor': rows.length == 30
        ? {'beforeId': '${rows.last['id']}', 'parentId': id}
        : null,
  };
}

Future<Map<String, dynamic>> dbPostPools(String input, Map parameters) async {
  final id = dbRelationshipId(input);
  final cursor = parameters['cursor'];
  if (cursor != null &&
      (cursor is! Map ||
          cursor['postId'] != id ||
          cursor['nextPage'] is! int ||
          cursor['seenIds'] is! List)) {
    throw DbFailure(
      pluginTextFallback('relationshipInvalidInput'),
      'query',
      messageKey: 'relationshipInvalidInput',
    );
  }
  final page = dbPage(parameters);
  if (page < 1 || page > 10000)
    throw DbFailure(
      pluginTextFallback('relationshipInvalidInput'),
      'query',
      messageKey: 'relationshipInvalidInput',
    );
  final rows = dbRows(
    await dbHttp(
      '/pools.json',
      query: {
        'search[post_ids_include_any]': id,
        'limit': 30,
        'page': page,
        'only': 'id,name,description,post_count,is_deleted',
      },
    ),
  );
  final seen = <String>[];
  if (cursor != null)
    for (final value in cursor['seenIds']) {
      seen.add(dbRelationshipId(value));
    }
  if (seen.length > 10000)
    throw DbFailure(
      pluginTextFallback('relationshipPoolOrderInvalid'),
      'protocol',
      messageKey: 'relationshipPoolOrderInvalid',
    );
  // Preserve the cursor's original order and duplicate IDs. Index only
  // for membership checks against the incoming page.
  final known = seen.toSet();
  final fresh = <Map<String, dynamic>>[];
  for (final pool in rows) {
    final poolId = dbRelationshipId(pool['id']);
    if (known.add(poolId)) {
      seen.add(poolId);
      fresh.add(pool);
    }
  }
  return {
    'records': [
      for (final pool in fresh)
        {
          'id': dbRelationshipId(pool['id']),
          'collectionId': '${pool['id']}',
          'kind': 'orderedCollection',
          'title': pool['name'],
          'description': pool['description'],
          'browseOperation': 'poolWorks',
          'parameters': {'focusId': id},
          if (pool['is_deleted'] == true)
            'notice': pluginTextFallback('relationshipDeletedPool'),
          if (pool['is_deleted'] == true)
            'noticeKey': 'relationshipDeletedPool',
        },
    ],
    'cursor': rows.length == 30
        ? {'nextPage': page + 1, 'postId': id, 'seenIds': seen}
        : null,
  };
}

Map<String, dynamic> dbPoolStep(String poolId, String target, String key) => {
  'id': '$poolId/$key/$target',
  'collectionId': poolId,
  'kind': 'orderedCollection',
  'title': pluginTextFallback(key),
  'titleKey': key,
  'description': '#$target',
  'browseOperation': 'poolWorks',
  'parameters': {'focusId': target},
};

Future<Map<String, dynamic>> dbFocusedPoolWorks(
  String input,
  Map parameters,
) async {
  final id = dbRelationshipId(input);
  final focusId = dbRelationshipId(parameters['focusId']);
  final pool = await dbHttp(
    '/pools/$id.json',
    query: {'only': 'id,name,description,post_ids,is_deleted'},
  );
  if (pool is! Map || '${pool['id']}' != id || pool['post_ids'] is! List) {
    throw DbFailure(
      pluginTextFallback('relationshipProtocol'),
      'protocol',
      messageKey: 'relationshipProtocol',
    );
  }
  final ids = <String>[];
  for (final value in pool['post_ids']) ids.add(dbRelationshipId(value));
  if (ids.length > 100000 || ids.toSet().length != ids.length) {
    throw DbFailure(
      pluginTextFallback('relationshipPoolOrderInvalid'),
      'protocol',
      messageKey: 'relationshipPoolOrderInvalid',
    );
  }
  final position = ids.indexOf(focusId);
  final header = <String, dynamic>{
    'id': '$id/header/$focusId',
    'kind': 'orderedHeader',
    'title': pool['name'],
    'description': pool['description'],
    'url': 'https://danbooru.donmai.us/pools/$id',
    if (position >= 0) 'notice': '${position + 1} / ${ids.length}',
    if (pool['is_deleted'] == true)
      'typeLabel': pluginTextFallback('relationshipDeletedPool'),
    if (pool['is_deleted'] == true) 'typeLabelKey': 'relationshipDeletedPool',
  };
  if (position < 0)
    return {
      'records': [
        header,
        {
          'id': '$id/missing/$focusId',
          'kind': 'orderedEntry',
          'contentType': 'unavailable',
          'notice': pluginTextFallback('relationshipNotInPool'),
          'noticeKey': 'relationshipNotInPool',
        },
      ],
      'cursor': null,
    };
  Map<String, dynamic> current;
  try {
    final raw = await dbHttp(
      '/posts/$focusId.json',
      query: {'only': dbPostSelection()},
    );
    if (raw is! Map || '${raw['id']}' != focusId)
      throw DbFailure(
        pluginTextFallback('relationshipProtocol'),
        'protocol',
        messageKey: 'relationshipProtocol',
      );
    current = dbRelationshipRecord(raw, recordId: '$id/$position/$focusId');
  } on DbFailure catch (error) {
    if (!['content', 'permission'].contains(error.code)) rethrow;
    current = dbRelationshipUnavailable(
      focusId,
      'relationshipWorkUnavailable',
      recordId: '$id/$position/$focusId',
    );
  }
  return {
    'records': [
      header,
      if (position > 0)
        dbPoolStep(id, ids[position - 1], 'relationshipPrevious'),
      current,
      if (position + 1 < ids.length)
        dbPoolStep(id, ids[position + 1], 'relationshipNext'),
    ],
    'cursor': null,
    'poolPosition': {
      'poolId': id,
      'workId': focusId,
      'index': position,
      'count': ids.length,
      if (position > 0) 'previousId': ids[position - 1],
      if (position + 1 < ids.length) 'nextId': ids[position + 1],
    },
  };
}
