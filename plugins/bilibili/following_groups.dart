/// Group management uses current-account catalogs and typed collection refs.
/// Default/special/reserved groups never receive custom-group CRUD actions.
Future<Map> biliFollowingGroupInfo(Map p, Map session) async {
  final reference = biliString(p['id']);
  final id = biliGroupRef(reference);
  if (reference.isNotEmpty && !biliId(id))
    return biliError('groupNotEditable', 'content');
  final catalog = await biliFollowingGroups(session);
  if (biliFailed(catalog)) return catalog;
  Map current = {};
  for (final record in catalog['records']) {
    if (record['groupId'] == id) current = record;
  }
  if (reference.isNotEmpty && current.isEmpty)
    return biliError('groupConflict', 'content');
  return {
    'name': current['title'] ?? '',
    '_readName': current['title'] ?? '',
    '_readAccountId': catalog['accountId'],
    'fields': [
      {
        'key': 'name',
        'label': pluginTextFallback('followingGroupName'),
        'labelKey': 'followingGroupName',
        'required': true,
        'maxLength': 16,
      },
    ],
  };
}

Future<Map> biliSaveFollowingGroup(Map p, Map session) async {
  final reference = biliString(p['id']);
  final creating = reference.isEmpty;
  final id = creating ? '' : biliGroupRef(reference);
  if (!creating && !biliId(id))
    return biliError('groupNotEditable', 'write_rejected');
  final name = biliString(p['name']).trim();
  if (name.isEmpty ||
      name.runes.length > 16 ||
      !biliId(biliString(p['_readAccountId'])))
    return biliError('followingGroupNameError', 'write_rejected');
  final catalog = await biliFollowingGroups(session);
  if (biliFailed(catalog)) return biliReadRejected(catalog);
  if (catalog['accountId'] != p['_readAccountId'])
    return biliError('identityMismatch', 'write_rejected');
  Map current = {};
  for (final record in catalog['records']) {
    if (record['groupId'] == id) current = record;
  }
  if (!creating &&
      (current.isEmpty ||
          p['_readName'] is! String ||
          current['title'] != p['_readName']))
    return biliError('groupConflict', 'write_rejected');
  if (catalog['records'].any(
    (record) => record['title'] == name && record['groupId'] != id,
  ))
    return biliError('followingGroupExists', 'write_rejected');
  if (!creating && current['title'] == name)
    return {'confirmed': true, 'writeStatus': 'notNeeded'};
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest(
    creating ? '/x/relation/tag/create' : '/x/relation/tag/update',
    session,
    data: {
      if (creating) 'tag': name,
      if (!creating) ...{'tagid': id, 'name': name},
      'csrf': csrf,
    },
    raw: true,
    acceptedCodes: [-111, 22101, 22102, 22103, 22104, 22106],
  );
  final rejections = {
    22101: 'followingGroupNameError',
    22102: 'followingGroupLimit',
    22103: 'followingGroupNameError',
    22104: 'groupConflict',
    22106: 'followingGroupExists',
    -101: 'authError',
    -111: 'authError',
  };
  if (rejections.containsKey(response['code']))
    return biliError(rejections[response['code']], 'write_rejected');
  final created = creating
      ? biliString(biliMap(response['data'])['tagid'])
      : id;
  final after = await biliFollowingGroups(session);
  final confirmed =
      response['code'] == 0 &&
      biliId(created) &&
      !biliFailed(after) &&
      after['records'].any(
        (record) => record['groupId'] == created && record['title'] == name,
      );
  return {
    'confirmed': confirmed,
    'writeStatus': response['code'] == 0 ? 'acknowledged' : 'unconfirmed',
    if (creating && biliId(created)) 'createdId': 'group:$created',
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

Future<Map> biliConfirmFollowingGroup(Map p, Map session) async {
  final id = biliGroupRef(p['createdId'] ?? p['id']);
  // An explicit retry may reconcile the observed target state of an unknown
  // creation. A known identity or an edit never falls back to a namesake.
  final reconcileCreation =
      biliString(p['id']).isEmpty && biliString(p['createdId']).isEmpty;
  if (!biliId(id) && !reconcileCreation)
    return {
      'confirmed': false,
      'messageKey': 'unconfirmed',
      'message': pluginTextFallback('unconfirmed'),
    };
  final catalog = await biliFollowingGroups(session);
  if (biliFailed(catalog)) return catalog;
  if (catalog['accountId'] != p['_readAccountId'])
    return biliError('identityMismatch', 'content');
  final name = biliString(p['name']).trim();
  if (reconcileCreation) {
    final matches = catalog['records']
        .where(
          (record) =>
              biliId(biliString(record['groupId'])) && record['title'] == name,
        )
        .toList();
    return {
      'confirmed': name.isNotEmpty && matches.length == 1,
      if (name.isNotEmpty && matches.length == 1)
        'observedId': 'group:${matches.first['groupId']}',
      if (name.isNotEmpty && matches.length == 1) 'stateReconciled': true,
    };
  }
  return {
    'confirmed': catalog['records'].any(
      (record) => record['groupId'] == id && record['title'] == name,
    ),
  };
}

Future<Map> biliFollowingGroupDeletionInfo(Map p, Map session) async {
  final form = await biliFollowingGroupInfo(p, session);
  if (biliFailed(form)) return form;
  if (biliString(p['id']).isEmpty)
    return biliError('groupNotEditable', 'content');
  return {
    ...form,
    'deleteConfirmed': false,
    'fields': [
      {
        'key': 'deleteConfirmed',
        'type': 'boolean',
        'label': pluginTextFallback('deleteFollowingGroupPrompt', {
          'name': form['name'],
        }),
        'labelKey': 'deleteFollowingGroupPrompt',
        'labelArgs': {'name': form['name']},
      },
    ],
  };
}

Future<Map> biliDeleteFollowingGroup(
  String operation,
  Map p,
  Map session,
) async {
  final writing = operation == 'deleteFollowingGroup';
  final id = biliGroupRef(p['id']);
  if (!biliId(id) || !biliId(biliString(p['_readAccountId'])))
    return biliError('groupNotEditable', writing ? 'write_rejected' : 'query');
  if (writing && (p['deleteConfirmed'] != true || p['_readName'] is! String))
    return biliError('deleteFollowingGroupRequired', 'write_rejected');
  final catalog = await biliFollowingGroups(session);
  if (biliFailed(catalog)) return writing ? biliReadRejected(catalog) : catalog;
  if (catalog['accountId'] != p['_readAccountId'])
    return biliError(
      'identityMismatch',
      writing ? 'write_rejected' : 'content',
    );
  Map current = {};
  for (final record in catalog['records']) {
    if (record['groupId'] == id) current = record;
  }
  if (!writing) return {'confirmed': current.isEmpty};
  if (current.isEmpty) return {'confirmed': true, 'writeStatus': 'notNeeded'};
  if (current['title'] != p['_readName'])
    return biliError('groupConflict', 'write_rejected');
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest(
    '/x/relation/tag/del',
    session,
    data: {'tagid': id, 'csrf': csrf},
    raw: true,
    acceptedCodes: [-111, 22104],
  );
  if (response['code'] == -101 || response['code'] == -111)
    return biliError('authError', 'write_rejected');
  final after = await biliFollowingGroups(session);
  final confirmed =
      !biliFailed(after) &&
      !after['records'].any((record) => record['groupId'] == id);
  return {
    'confirmed': confirmed,
    'writeStatus': response['code'] == 0 ? 'acknowledged' : 'unconfirmed',
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}
