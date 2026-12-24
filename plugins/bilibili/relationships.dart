bool biliGroupId(String id) => RegExp(r'^(0|-?[1-9][0-9]{0,24})$').hasMatch(id);

// Matches the desktop Web session and space-page relation request context.
Map biliRelationWebQuery() => {
  'x-bili-device-req-json': jsonEncode({
    'platform': 'web',
    'device': 'pc',
    'spmid': '333.1387',
  }),
};

String biliWriteCsrf(Map session) {
  final token = biliString(biliMap(session['credentials'])['csrfToken']);
  return token.isNotEmpty &&
          token == biliString(biliMap(session['cookies'])['bili_jct'])
      ? token
      : '';
}

Map biliReadRejected(Map result) => {...result, 'code': 'write_rejected'};

Future<Map> biliRelationshipWriteSession() async {
  try {
    final session = await biliSession(prewriteRead: true);
    if (biliFailed(session)) return biliReadRejected(session);
    final account = await biliAccount(session);
    return biliFailed(account) ? biliReadRejected(account) : session;
  } catch (_) {
    return biliError('networkError', 'write_rejected');
  }
}

Future<Map> biliPrewriteRelation(String id, Map session) async {
  try {
    final result = await biliFollowInfo(id, session);
    return biliFailed(result) ? biliReadRejected(result) : result;
  } catch (_) {
    return biliError('networkError', 'write_rejected');
  }
}

Future<Map> biliSpecialFollow(String operation, Map p, Map session) async {
  final id = biliString(p['id']);
  final writing = operation == 'setSpecialFollow';
  if (!biliId(id) || operation != 'specialFollowInfo' && p['value'] is! bool)
    return biliError('queryError', writing ? 'write_rejected' : 'query');
  final before = writing
      ? await biliPrewriteRelation(id, session)
      : await biliFollowInfo(id, session);
  if (biliFailed(before)) return before;
  if (before['isSpecial'] is! bool)
    return biliError('unconfirmed', writing ? 'write_rejected' : 'plugin');
  final value = before['isSpecial'];
  if (operation == 'specialFollowInfo') {
    Map state = {};
    if (before['isFollowed'] == true) {
      state = await biliMembershipState(id, session);
      if (biliFailed(state)) return state;
    }
    return {
      'value': state.isEmpty ? value : state['isSpecial'],
      if (state.isNotEmpty) ...{
        '_readGroupIds': state['ids'],
        '_readIsSpecial': state['isSpecial'],
        '_readAccountId': state['accountId'],
      },
      'fields': [
        {
          'key': 'value',
          'type': 'boolean',
          'label': pluginTextFallback('specialFollow'),
          'labelKey': 'specialFollow',
        },
      ],
    };
  }
  if (writing && value == p['value'])
    return {'confirmed': true, 'value': value, 'writeStatus': 'notNeeded'};
  final hasSnapshot = p.containsKey('_readGroupIds') ||
      p.containsKey('_readIsSpecial') || p.containsKey('_readAccountId');
  // Retained journals may predate the full tag-set protocol. Their confirmation
  // stays read-only; they never authorize a new write without a fresh form.
  if (!writing && !hasSnapshot)
    return {'confirmed': value == p['value'], 'value': value};
  if (before['isFollowed'] != true)
    return writing
        ? biliError('needFollowing', 'write_rejected')
        : {'confirmed': false, 'value': value};
  final readIds = biliGroupIds(p['_readGroupIds']);
  if (readIds == null || p['_readIsSpecial'] is! bool ||
      p['_readIsSpecial'] != readIds.contains('-10') ||
      !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', writing ? 'write_rejected' : 'query');
  final state = await biliMembershipState(id, session);
  if (biliFailed(state)) return writing ? biliReadRejected(state) : state;
  if (state['accountId'] != p['_readAccountId'])
    return biliError('identityMismatch', writing ? 'write_rejected' : 'auth');
  final expected = [
    for (final group in readIds)
      if (group != '-10') group,
    if (p['value'] == true) '-10',
  ];
  bool matches(Map current) => !biliFailed(current) &&
      current['accountId'] == p['_readAccountId'] &&
      current['isSpecial'] == p['value'] &&
      biliSameGroups(biliList(current['ids']), expected);
  if (!writing)
    return {'confirmed': matches(state), 'value': state['isSpecial']};
  if (!biliSameGroups(state['ids'], readIds) ||
      state['isSpecial'] != p['_readIsSpecial'])
    return biliError('groupConflict', 'write_rejected');
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest(
    '/x/relation/tags/addUsers',
    session,
    query: biliRelationWebQuery(),
    data: {
      'fids': id,
      'tagids': expected.isEmpty ? '0' : expected.join(','),
      'csrf': csrf,
    },
    raw: true,
    diagnoseFailure: true,
    acceptedCodes: [-111],
  );
  if (response['code'] == -101 || response['code'] == -111)
    return biliError('authError', 'write_rejected');
  final after = await biliMembershipState(id, session);
  final confirmed = matches(after);
  return {
    'confirmed': confirmed,
    'writeStatus': response['code'] == 0 ? 'acknowledged' : 'unconfirmed',
    if (biliFailed(response) && const [
      'verification_required', 'rate_limit', 'permission', 'auth', 'network',
      'content', 'plugin',
    ].contains(response['code']))
      'writeFailure': {
        'category': response['code'],
        if (response['_httpStatus'] is int &&
            response['_httpStatus'] >= 100 && response['_httpStatus'] <= 599)
          'httpStatus': response['_httpStatus'],
        if (response['_apiCode'] is int &&
            response['_apiCode'] >= -2147483648 &&
            response['_apiCode'] <= 2147483647)
          'apiCode': response['_apiCode'],
      },
    if (after['isSpecial'] is bool) 'value': after['isSpecial'],
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

String biliGroupRef(dynamic raw) {
  final value = biliString(raw);
  if (!value.startsWith('group:')) return '';
  final id = value.substring(6);
  return biliGroupId(id) ? id : '';
}

Future<Map> biliMembershipState(String id, Map session) async {
  if (!biliId(id)) return biliError('queryError', 'query');
  final relation = await biliFollowInfo(id, session);
  if (biliFailed(relation)) return relation;
  if (relation['followState'] == 'blocked')
    return biliError('blocked', 'content');
  if (relation['isFollowed'] is! bool)
    return biliError('unconfirmed', 'plugin');
  if (relation['isFollowed'] != true)
    return biliError('needFollowing', 'content');
  if (relation['isSpecial'] is! bool) return biliError('unconfirmed', 'plugin');
  final response = await biliRequest(
    '/x/relation/tag/user',
    session,
    query: {'fid': id},
    raw: true,
  );
  if (biliFailed(response)) return response;
  if (response['code'] == -101) return biliError('authError', 'auth');
  if (response['data'] is! Map) return biliError('protocolError', 'plugin');
  final ids = <String>[];
  for (final entry in response['data'].entries) {
    final group = biliString(entry.key);
    if (!biliGroupId(group) ||
        group == '-20' ||
        entry.value is! String ||
        entry.value.isEmpty)
      return biliError('protocolError', 'plugin');
    if (group.startsWith('-') && group != '-10')
      return biliError('reservedGroupUnsupported', 'content');
    if (group != '0') ids.add(group);
  }
  if (relation['isSpecial'] == true && !ids.contains('-10')) ids.add('-10');
  if (relation['isSpecial'] == false && ids.contains('-10'))
    return biliError('protocolError', 'plugin');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  return {
    'ids': ids,
    'isSpecial': relation['isSpecial'],
    'accountId': account['id'],
  };
}

Future<Map> biliFollowingGroupForm(Map p, Map session) async {
  final state = await biliMembershipState(biliString(p['id']), session);
  if (biliFailed(state)) return state;
  final catalog = await biliFollowingGroups(session);
  if (biliFailed(catalog)) return catalog;
  final options = [
    for (final record in catalog['records'])
      if (biliId(record['groupId']))
        {'value': record['groupId'], 'label': record['title']},
  ];
  final selected = [
    for (final id in state['ids'])
      if (biliId(id)) id,
  ];
  if (selected.any((id) => !options.any((option) => option['value'] == id)))
    return biliError('groupConflict', 'plugin');
  return {
    'groupIds': selected,
    '_readGroupIds': state['ids'],
    '_readIsSpecial': state['isSpecial'],
    '_readAccountId': state['accountId'],
    'fields': [
      {
        'key': 'groupIds',
        'type': 'multiselect',
        'label': pluginTextFallback('followingGroups'),
        'labelKey': 'followingGroups',
        'options': options,
      },
    ],
  };
}

List? biliGroupIds(dynamic value, {bool customOnly = false}) {
  if (value is! List) return null;
  final ids = <String>[];
  for (final id in value) {
    if (id is! String ||
        !(customOnly ? biliId(id) : biliGroupId(id)) ||
        id == '0' ||
        id == '-20' ||
        ids.contains(id))
      return null;
    ids.add(id);
  }
  return ids;
}

bool biliSameGroups(List a, List b) =>
    a.length == b.length && a.every((id) => b.contains(id));

Future<Map> biliSetFollowingGroups(String operation, Map p, Map session) async {
  final writing = operation == 'setFollowingGroups';
  final wanted = biliGroupIds(p['groupIds'], customOnly: true);
  final readIds = biliGroupIds(p['_readGroupIds']);
  if (!biliId(biliString(p['id'])) ||
      wanted == null ||
      readIds == null ||
      p['_readIsSpecial'] is! bool ||
      !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', writing ? 'write_rejected' : 'query');
  final before = await biliMembershipState(biliString(p['id']), session);
  if (biliFailed(before)) return writing ? biliReadRejected(before) : before;
  if (before['accountId'] != p['_readAccountId'])
    return biliError('identityMismatch', writing ? 'write_rejected' : 'auth');
  final expected = [
    ...wanted,
    for (final id in readIds)
      if (id.startsWith('-')) id,
  ];
  bool matches(Map state) =>
      !biliFailed(state) &&
      state['isSpecial'] == p['_readIsSpecial'] &&
      biliSameGroups(biliList(state['ids']), expected);
  if (!writing) return {'confirmed': matches(before), 'groupIds': wanted};
  if (!biliSameGroups(before['ids'], readIds) ||
      before['isSpecial'] != p['_readIsSpecial'])
    return biliError('groupConflict', 'write_rejected');
  final catalog = await biliFollowingGroups(session);
  if (biliFailed(catalog)) return biliReadRejected(catalog);
  if (wanted.any(
    (id) => !catalog['records'].any((record) => record['groupId'] == id),
  ))
    return biliError('groupConflict', 'write_rejected');
  if (matches(before))
    return {'confirmed': true, 'groupIds': wanted, 'writeStatus': 'notNeeded'};
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest(
    '/x/relation/tags/addUsers',
    session,
    query: biliRelationWebQuery(),
    data: {
      'fids': p['id'],
      'tagids': expected.isEmpty ? '0' : expected.join(','),
      'csrf': csrf,
    },
    raw: true,
    acceptedCodes: [-111],
  );
  if (response['code'] == -101 || response['code'] == -111)
    return biliError('authError', 'write_rejected');
  final after = await biliMembershipState(biliString(p['id']), session);
  final confirmed = matches(after);
  return {
    'confirmed': confirmed,
    'writeStatus': response['code'] == 0 ? 'acknowledged' : 'unconfirmed',
    if (confirmed) 'groupIds': wanted,
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

Future<Map> biliFollowingGroupMembers(Map p, Map session) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final id = biliGroupRef(p['id']);
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (id.isEmpty || page is! int || page < 1 || page > 1000)
    return biliError('queryError', 'query');
  final response = await biliRequest(
    '/x/relation/tag',
    session,
    query: {'tagid': id, 'pn': page, 'ps': 50},
    raw: true,
  );
  if (biliFailed(response)) return response;
  if (response['code'] == -101) return biliError('authError', 'auth');
  if (response['data'] is! List) return biliError('protocolError', 'plugin');
  final creators = [];
  for (final user in response['data']) {
    if (user is! Map || !biliId(biliString(user['mid'])))
      return biliError('protocolError', 'plugin');
    // This endpoint returns placeholder attribute/tag/special values.
    creators.add(biliCreator(user));
  }
  final limited = page == 1000 && creators.length == 50;
  final empty = page == 1 && creators.isEmpty;
  return {
    'creators': creators,
    'cursor': creators.length == 50 && !limited ? {'page': page + 1} : null,
    'relationshipStatus': limited
        ? 'limited'
        : empty
        ? 'empty'
        : creators.isEmpty
        ? 'end'
        : 'available',
    'relationOwnerId': account['id'],
    'relationType': 'group',
    if (limited || empty)
      'warning': pluginTextFallback(
        limited ? 'relationLimited' : 'relationEmpty',
      ),
    if (limited || empty)
      'warningKey': limited ? 'relationLimited' : 'relationEmpty',
  };
}

Future<Map> biliFollowingGroups(Map session) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final response = await biliRequest('/x/relation/tags', session, raw: true);
  if (biliFailed(response)) return response;
  if (response['code'] == -101) return biliError('authError', 'auth');
  if (response['data'] is! List) return biliError('protocolError', 'plugin');
  final records = [];
  final groupActions = [
    for (final action in biliList(biliDescription()['actions']))
      if ([
        'renameFollowingGroup',
        'deleteFollowingGroup',
      ].contains(action['id']))
        action,
  ];
  final seen = <String>[];
  for (final raw in response['data']) {
    if (raw is! Map) return biliError('protocolError', 'plugin');
    final id = biliString(raw['tagid']);
    if (!biliGroupId(id) ||
        raw['name'] is! String ||
        raw['name'].isEmpty ||
        seen.contains(id))
      return biliError('protocolError', 'plugin');
    seen.add(id);
    records.add({
      'id': 'group:$id',
      'title': raw['name'],
      'groupId': id,
      if (raw['count'] is num && raw['count'] >= 0) 'count': raw['count'],
      'browseOperation': 'followingGroupMembers',
      if (biliId(id)) 'actions': groupActions,
    });
  }
  return {'records': records, 'cursor': null, 'accountId': account['id']};
}

/// Public relationship pages belong to the viewed author. Their relation
/// attributes are never the current viewer's own following state.
Future<Map> biliPublicRelations(Map p, Map session, {bool fans = false}) async {
  final id = biliString(p['id']);
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (!biliId(id) || page is! int || page < 1 || page > 1000)
    return biliError('queryError', 'query');
  final response = await biliRequest(
    fans ? '/x/relation/fans' : '/x/relation/followings',
    session,
    query: {'vmid': id, 'pn': page, 'ps': 50},
    raw: true,
    acceptedCodes: [22115, 22118],
  );
  if (biliFailed(response)) return response;
  if (response['code'] == -101) return biliError('authError', 'auth');
  if ([22115, 22118].contains(response['code'])) {
    return {
      'creators': [],
      'cursor': null,
      'relationshipStatus': 'hidden',
      'warning': pluginTextFallback('relationHidden'),
      'warningKey': 'relationHidden',
      'relationOwnerId': id,
      'relationType': fans ? 'fans' : 'followings',
    };
  }
  final data = biliMap(response['data']);
  if (data['list'] is! List) return biliError('protocolError', 'plugin');
  final users = biliList(data['list']);
  final creators = [];
  for (final user in users) {
    if (user is! Map || !biliId(biliString(user['mid'])))
      return biliError('protocolError', 'plugin');
    creators.add(biliCreator(user));
  }
  final total = data['total'];
  final more = total is num && total >= 0
      ? page * 50 < total
      : users.length == 50;
  final status = users.isEmpty
      ? total is num && total > 0
            ? 'limited'
            : total == 0
            ? 'empty'
            : 'unknown'
      : page == 1000 && more
      ? 'limited'
      : 'available';
  final warning = status == 'limited'
      ? 'relationLimited'
      : status == 'empty'
      ? 'relationEmpty'
      : status == 'unknown'
      ? 'relationUnknown'
      : '';
  return {
    'creators': creators,
    'cursor': users.isNotEmpty && more && page < 1000
        ? {'page': page + 1}
        : null,
    'relationOwnerId': id,
    'relationType': fans ? 'fans' : 'followings',
    'relationshipStatus': status,
    if (warning.isNotEmpty) 'warning': pluginTextFallback(warning),
    if (warning.isNotEmpty) 'warningKey': warning,
  };
}
