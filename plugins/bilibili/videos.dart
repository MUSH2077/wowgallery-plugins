bool biliBvid(String value) => RegExp(r'^BV[0-9A-Za-z]{10}$').hasMatch(value);

List<String> _biliActiveMediaMirrors = const [];

bool biliAllowedVideoHost(String host) {
  final lower = host.toLowerCase();
  if (lower.endsWith('.bilivideo.com') || lower.endsWith('.bilivideo.cn')) {
    return true;
  }
  for (final pattern in _biliActiveMediaMirrors) {
    if (pattern.startsWith('*.')) {
      final suffix = pattern.substring(1);
      if (lower.endsWith(suffix) && lower.length > suffix.length) return true;
    } else if (pattern == lower) {
      return true;
    }
  }
  return false;
}

Map biliVideoFavoriteAction() => {
  'id': 'videoFavorite', 'scope': 'work', 'operation': 'videoFavorite',
  'read': 'videoFavoriteInfo', 'confirmOperation': 'confirmVideoFavorite',
  'confirmedWrite': true, 'accountCredential': 'userId',
  'confirmationParameters': ['folderIds', '_readFolderIds', '_readFolderCatalog', '_readAid', '_readAccountId'],
  'icon': 'star', 'stateKey': 'folderIds', 'countKey': 'bookmarks',
  'label': pluginTextFallback('videoFavorites'), 'labelKey': 'videoFavorites', 'fields': [],
};

List? biliFavoriteFolderIds(dynamic value) {
  if (value is! List || value.length > 1000) return null;
  final ids = <String>[];
  for (final id in value) {
    if (id is! String || !biliId(id) || ids.contains(id)) return null;
    ids.add(id);
  }
  ids.sort();
  return ids;
}

Future<Map> biliVideoFavorite(Map p, Map session, {bool confirmOnly = false}) async {
  final id = biliString(p['id']);
  final desired = biliFavoriteFolderIds(p['folderIds']);
  final original = biliFavoriteFolderIds(p['_readFolderIds']);
  final catalog = biliFavoriteFolderIds(p['_readFolderCatalog']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) ||
      desired == null || original == null || catalog == null ||
      !desired.every((folder) => catalog.contains(folder)) ||
      !original.every((folder) => catalog.contains(folder)) ||
      !biliId(biliString(p['_readAid'])) || !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', confirmOnly ? 'query' : 'write_rejected');
  final before = await biliVideoFavoriteInfo(p, session);
  if (biliFailed(before)) return confirmOnly ? before : biliReadRejected(before);
  if (before['_readAccountId'] != p['_readAccountId'] || before['_readAid'] != p['_readAid'])
    return biliError('identityMismatch', confirmOnly ? 'auth_changed' : 'write_rejected');
  final current = biliList(before['folderIds']);
  if (confirmOnly)
    return {'confirmed': biliSameGroups(current, desired), 'folderIds': current};
  if (biliSameGroups(current, desired))
    return {'confirmed': true, 'writeStatus': 'notNeeded', 'folderIds': current};
  if (!biliSameGroups(biliList(before['_readFolderCatalog']), catalog) ||
      !biliSameGroups(current, original))
    return biliError('unconfirmed', 'write_rejected');
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  final added = desired.where((folder) => !current.contains(folder)).join(',');
  final removed = current.where((folder) => !desired.contains(folder)).join(',');
  session.remove('_prewriteRead');
  final response = await biliRequest('/x/v3/fav/resource/deal', session,
    data: {'rid': p['_readAid'], 'type': 2, 'add_media_ids': added,
      'del_media_ids': removed, 'csrf': csrf}, raw: true, acceptedCodes: [-111]);
  final code = response['code'], acknowledged = code is int && code == 0;
  if (code is int && (code == -101 || code == -111))
    return biliError('authError', 'write_rejected');
  session['_prewriteRead'] = true;
  final after = await biliVideoFavoriteInfo(p, session);
  final sameIdentity = !biliFailed(after) && after['_readAccountId'] == p['_readAccountId'] &&
      after['_readAid'] == p['_readAid'];
  final confirmed = acknowledged && sameIdentity && biliSameGroups(biliList(after['folderIds']), desired);
  return {
    'confirmed': confirmed, 'writeStatus': acknowledged ? 'acknowledged' : 'unconfirmed',
    if (sameIdentity) 'folderIds': after['folderIds'],
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

Future<Map> biliVideoFavoriteInfo(Map p, Map session) async {
  final id = biliString(p['id']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)))
    return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final video = await biliUgcView(id.substring(6), session);
  if (biliFailed(video)) return video;
  final aid = biliString(video['aid']);
  final response = await biliRequest('/x/v3/fav/folder/created/list-all', session,
    query: {'up_mid': account['id'], 'rid': aid, 'type': 2}, raw: true);
  if (biliFailed(response)) return response;
  if (response['code'] is! int) return biliError('protocolError', 'plugin');
  if (response['code'] == -101) return biliError('authError', 'auth');
  final data = response['data'];
  if (response['code'] != 0 || data is! Map)
    return biliError('protocolError', 'plugin');
  final count = data['count'];
  if (count is int && count > 1000 || data['has_more'] == true)
    return biliError('videoFavoriteReadLimited', 'unsupported');
  final rows = data['list'] == null && count == 0 ? [] : data['list'];
  if (count is! int || count < 0 || rows is! List || rows.length != count ||
      data['has_more'] != null && data['has_more'] is! bool)
    return biliError('protocolError', 'plugin');
  final options = <Map>[], selected = <String>[], ids = <String>[];
  for (final raw in rows) {
    final row = biliMap(raw), folder = biliString(biliMap(raw)['id']);
    final state = row['fav_state'], title = row['title'];
    if (!biliId(folder) || ids.contains(folder) || title is! String ||
        title.trim().isEmpty || title.length > 512 || state is! int ||
        ![0, 1].contains(state) || row['mid'] != null && biliString(row['mid']) != account['id'])
      return biliError('protocolError', 'plugin');
    ids.add(folder);
    options.add({'value': folder, 'label': title});
    if (state == 1) selected.add(folder);
  }
  ids.sort();
  selected.sort();
  return {
    'folderIds': selected, '_readFolderIds': selected.toList(),
    '_readFolderCatalog': ids, '_readAid': aid, '_readAccountId': account['id'],
    'fields': [{'key': 'folderIds', 'type': 'multiselect', 'options': options,
      'label': pluginTextFallback('videoFavorites'), 'labelKey': 'videoFavorites'}],
  };
}

Future<Map> biliBackupVideoFolders(Map session) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final data = await biliRequest('/x/v3/fav/folder/created/list-all', session,
    query: {'up_mid': account['id']});
  if (biliFailed(data)) return data;
  final count = data['count'];
  final rows = data['list'] == null && count == 0 ? [] : data['list'];
  if (count is! int || count < 0 || rows is! List || rows.length != count ||
      data['has_more'] == true)
    return biliError('protocolError', 'plugin');
  final collections = <Map>[], ids = <String>{};
  for (final raw in rows) {
    final row = biliMap(raw);
    final id = biliString(row['id']);
    if (!biliId(id) || !ids.add(id) || row['title'] is! String ||
        row['mid'] != null && biliString(row['mid']) != account['id'])
      return biliError('protocolError', 'plugin');
    collections.add({
      'id': id, 'name': row['title'], 'operation': 'videoFavoriteFolderItems',
      'parameters': {'id': id},
      if (row['media_count'] is int) 'count': row['media_count'],
    });
  }
  return {'collections': collections};
}

String _biliFavoriteResourceKey(Map row) {
  final type = biliString(row['type']), id = biliString(row['id']);
  return biliId(type) && biliId(id) ? '$type:$id' : '';
}

Future<Map> biliBackupVideoFolderItems(Map p, Map session) async {
  const pageSize = 20;
  const pageLimit = 1000;
  const maxResources = pageSize * pageLimit;
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final id = biliString(p['id']);
  final cursor = biliMap(p['cursor']);
  final page = p['cursor'] == null ? 1 : cursor['page'];
  if (!biliId(id) || page is! int || page < 1 || page > pageLimit)
    return biliError('queryError', 'query');
  final ownerId = account['id'];
  final seen = <String>{};
  if (p['cursor'] != null) {
    final prior = cursor['seen'];
    final total = cursor['total'];
    if (page == 1 || cursor['folder'] != id || cursor['owner'] != ownerId ||
        total is! int || total > maxResources || prior is! List ||
        prior.length < page - 1 || prior.length > (page - 1) * pageSize ||
        prior.length >= total)
      return biliError('queryError', 'query');
    final keyPattern = RegExp(r'^[1-9][0-9]{0,24}:[1-9][0-9]{0,24}$');
    for (final key in prior) {
      if (key is! String || !keyPattern.hasMatch(key) || !seen.add(key))
        return biliError('queryError', 'query');
    }
  }
  final data = await biliRequest('/x/v3/fav/resource/list', session,
    query: {'media_id': id, 'pn': page, 'ps': pageSize, 'order': 'mtime', 'platform': 'web'});
  if (biliFailed(data)) return data;
  final info = biliMap(data['info']);
  final owner = biliMap(info['upper']);
  final more = data['has_more'];
  final total = info['media_count'];
  final rows = data['medias'] == null && more == false && total == 0
    ? [] : data['medias'];
  if (biliString(info['id']) != id || biliString(owner['mid']) != ownerId ||
      total is! int || total < 0 || total > maxResources ||
      page > 1 && total != cursor['total'] ||
      more is! bool || rows is! List || rows.length > pageSize ||
      more && page == pageLimit)
    return biliError('protocolError', 'plugin');
  final priorCount = seen.length;
  final items = <Map>[], records = <Map>[];
  for (final raw in rows) {
    final row = biliMap(raw);
    final key = _biliFavoriteResourceKey(row);
    if (key.isEmpty) return biliError('protocolError', 'plugin');
    if (!seen.add(key)) continue;
    final upper = biliMap(row['upper']);
    final item = biliVideoSummary({
      ...row, 'aid': row['id'], 'mid': upper['mid'], 'author': upper['name'],
      'upic': upper['face'], 'stat': row['cnt_info'],
    }, requireCreator: false);
    if (!biliFailed(item)) {
      items.add(item);
    } else if (row['title'] is String) {
      // Unavailable or non-video items still have a stable collection entry.
      records.add({'id': 'favorite:$key', 'title': row['title']});
    } else {
      return biliError('protocolError', 'plugin');
    }
  }
  // Overlapping detail pages are safe to deduplicate, but a nonterminal page
  // must move the inventory forward and leave room for at least one more entry.
  if (seen.length > total || more && (seen.length == priorCount || seen.length == total))
    return biliError('protocolError', 'plugin');
  if (!more && seen.length < total) {
    // Bilibili can omit entries from the detailed pages. The ID inventory
    // has no owner field, so only trust it after validating the folder owner on
    // every page and confirming the inventory includes all detailed entries.
    final inventory = await biliRequest('/x/v3/fav/resource/ids', session,
      query: {'media_id': id, 'platform': 'web'}, raw: true);
    if (biliFailed(inventory)) return inventory;
    final identifiers = inventory['data'];
    if (identifiers is! List || identifiers.length != total)
      return biliError('protocolError', 'plugin');
    final inventoryKeys = <String>{};
    for (final identifier in identifiers) {
      final key = _biliFavoriteResourceKey(biliMap(identifier));
      if (key.isEmpty || !inventoryKeys.add(key)) return biliError('protocolError', 'plugin');
      if (!seen.contains(key)) records.add({'id': 'favorite:$key'});
    }
    if (!inventoryKeys.containsAll(seen)) return biliError('protocolError', 'plugin');
  }
  return {
    'items': items, 'records': records,
    'cursor': more ? {
      'page': page + 1, 'folder': id, 'owner': ownerId, 'total': total, 'seen': seen.toList(),
    } : null,
  };
}

Map biliVideoWatchLaterAction() => {
  'id': 'videoWatchLater', 'scope': 'work', 'operation': 'videoWatchLater',
  'read': 'videoWatchLaterInfo', 'confirmOperation': 'confirmVideoWatchLater',
  'confirmedWrite': true, 'accountCredential': 'userId',
  'confirmationParameters': ['value', '_readQueued', '_readAid', '_readAccountId'],
  'icon': 'watchLater', 'mode': 'toggle', 'stateKey': 'isWatchLater',
  'label': pluginTextFallback('watchLater'), 'labelKey': 'watchLater', 'fields': [],
};

Future<Map> biliVideoWatchLaterInfo(Map p, Map session) async {
  final id = biliString(p['id']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)))
    return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final bvid = id.substring(6);
  final video = await biliUgcView(bvid, session);
  if (biliFailed(video)) return video;
  final aid = biliString(video['aid']);
  final seenAids = <String>{}, seenBvids = <String>{};
  var total = -1, queued = false;
  for (var page = 1; page <= 50; page++) {
    final query = await biliSignedQuery({
      'pn': page, 'ps': 20, 'viewed': 0, 'key': '', 'asc': false,
      'need_split': true, 'web_location': 333.881,
    }, session);
    if (biliFailed(query)) return query;
    final response = await biliRequest('/x/v2/history/toview/web', session,
      query: query, raw: true);
    if (biliFailed(response)) return response;
    if (response['code'] is! int || response['code'] != 0)
      return biliError(response['code'] is int && response['code'] == -101
          ? 'authError' : 'protocolError', response['code'] is int && response['code'] == -101
          ? 'auth' : 'plugin');
    final data = response['data'], count = biliMap(response['data'])['count'];
    if (count is int && count > 1000)
      return biliError('watchLaterReadLimited', 'unsupported');
    if (data is! Map || count is! int || count < 0 || count > 1000 ||
        total >= 0 && count != total)
      return biliError('protocolError', 'plugin');
    total = count;
    final rows = data['list'] == null && total == 0 ? [] : data['list'];
    final remaining = total - seenAids.length;
    if (rows is! List || rows.length != (remaining > 20 ? 20 : remaining))
      return biliError('protocolError', 'plugin');
    for (final raw in rows) {
      final row = biliMap(raw), rowAid = biliString(biliMap(raw)['aid']);
      final rowBvid = row['bvid'];
      if (!biliId(rowAid) || rowBvid is! String || !biliBvid(rowBvid) ||
          !seenAids.add(rowAid) || !seenBvids.add(rowBvid) ||
          (rowAid == aid) != (rowBvid == bvid))
        return biliError('protocolError', 'plugin');
      if (rowBvid == bvid) queued = true;
    }
    if (seenAids.length == total) return {
      'value': queued, 'isWatchLater': queued, '_readQueued': queued,
      '_readAid': aid, '_readAccountId': account['id'],
      'fields': [{'key': 'value', 'type': 'boolean',
        'label': pluginTextFallback('watchLater'), 'labelKey': 'watchLater'}],
    };
  }
  return biliError('protocolError', 'plugin');
}

Future<Map> biliVideoWatchLater(Map p, Map session, {bool confirmOnly = false}) async {
  final id = biliString(p['id']), desired = p['value'];
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) ||
      desired is! bool || p['_readQueued'] is! bool ||
      !biliId(biliString(p['_readAid'])) || !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', confirmOnly ? 'query' : 'write_rejected');
  final before = await biliVideoWatchLaterInfo(p, session);
  if (biliFailed(before)) return confirmOnly ? before : biliReadRejected(before);
  if (before['_readAccountId'] != p['_readAccountId'] || before['_readAid'] != p['_readAid'])
    return biliError('identityMismatch', confirmOnly ? 'auth_changed' : 'write_rejected');
  if (confirmOnly)
    return {'confirmed': before['isWatchLater'] == desired, 'isWatchLater': before['isWatchLater']};
  if (before['isWatchLater'] == desired)
    return {'confirmed': true, 'writeStatus': 'notNeeded', 'isWatchLater': desired};
  if (before['isWatchLater'] != p['_readQueued'])
    return biliError('unconfirmed', 'write_rejected');
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest('/x/v2/history/toview/${desired ? 'add' : 'v2/dels'}', session,
    data: {if (desired) 'bvid': id.substring(6) else 'resources': p['_readAid'], 'csrf': csrf},
    raw: true, acceptedCodes: [-111]);
  final code = response['code'], acknowledged = code is int && code == 0;
  if (code is int && (code == -101 || code == -111))
    return biliError('authError', 'write_rejected');
  session['_prewriteRead'] = true;
  final after = await biliVideoWatchLaterInfo(p, session);
  final confirmed = acknowledged && !biliFailed(after) &&
      after['_readAccountId'] == p['_readAccountId'] && after['_readAid'] == p['_readAid'] &&
      after['isWatchLater'] == desired;
  return {
    'confirmed': confirmed,
    'writeStatus': acknowledged ? 'acknowledged' : 'unconfirmed',
    if (!biliFailed(after) && after['_readAid'] == p['_readAid'] && after['isWatchLater'] is bool)
      'isWatchLater': after['isWatchLater'],
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

Map biliSeasonFollowAction() => {
  'id': 'seasonFollow', 'scope': 'collection', 'operation': 'seasonFollow',
  'read': 'seasonFollowInfo', 'confirmOperation': 'confirmSeasonFollow',
  'confirmedWrite': true, 'accountCredential': 'userId',
  'confirmationParameters': ['value', '_readFollowed', '_readAccountId'],
  'label': pluginTextFallback('seasonFollow'), 'labelKey': 'seasonFollow', 'fields': [],
};

Future<Map> biliSeasonFollowInfo(Map p, Map session) async {
  final id = biliString(p['id']);
  if (!id.startsWith('season:') || !biliId(id.substring(7)))
    return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final response = await biliRequest('/pgc/view/web/season/user/status', session,
    query: {'season_id': id.substring(7)}, raw: true);
  if (biliFailed(response)) return response;
  if (response['code'] is! int) return biliError('protocolError', 'plugin');
  if (response['code'] == -101) return biliError('authError', 'auth');
  final data = response['result'] ?? response['data'];
  if (data is! Map || response['result'] != null && response['data'] != null ||
      data['season_id'] != null && biliString(data['season_id']) != id.substring(7))
    return biliError('protocolError', 'plugin');
  final state = data['follow'];
  if (!(state is bool || state is int && [0, 1].contains(state) ||
      state is String && ['0', '1'].contains(state)))
    return biliError('protocolError', 'plugin');
  final followed = state == true || state == 1 || state == '1';
  return {
    'value': followed, 'isSeasonFollowed': followed, '_readFollowed': followed,
    '_readAccountId': account['id'],
    'fields': [{'key': 'value', 'type': 'boolean', 'label': pluginTextFallback('seasonFollow'), 'labelKey': 'seasonFollow'}],
  };
}

Future<Map> biliSeasonFollow(Map p, Map session, {bool confirmOnly = false}) async {
  final id = biliString(p['id']), desired = p['value'];
  if (!id.startsWith('season:') || !biliId(id.substring(7)) ||
      desired is! bool || p['_readFollowed'] is! bool ||
      !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', confirmOnly ? 'query' : 'write_rejected');
  final before = await biliSeasonFollowInfo(p, session);
  if (biliFailed(before)) return confirmOnly ? before : biliReadRejected(before);
  if (before['_readAccountId'] != p['_readAccountId'])
    return biliError('identityMismatch', confirmOnly ? 'auth_changed' : 'write_rejected');
  if (confirmOnly)
    return {'confirmed': before['isSeasonFollowed'] == desired, 'isSeasonFollowed': before['isSeasonFollowed']};
  if (before['isSeasonFollowed'] == desired)
    return {'confirmed': true, 'writeStatus': 'notNeeded', 'isSeasonFollowed': desired};
  if (before['isSeasonFollowed'] != p['_readFollowed'])
    return biliError('unconfirmed', 'write_rejected');
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest('/pgc/web/follow/${desired ? 'add' : 'del'}', session,
    data: {'season_id': id.substring(7), 'csrf': csrf}, raw: true, acceptedCodes: [-111]);
  final code = response['code'], acknowledged = code is int && code == 0;
  if (code is int && (code == -101 || code == -111))
    return biliError('authError', 'write_rejected');
  session['_prewriteRead'] = true;
  final after = await biliSeasonFollowInfo(p, session);
  final confirmed = acknowledged && !biliFailed(after) &&
      after['_readAccountId'] == p['_readAccountId'] && after['isSeasonFollowed'] == desired;
  return {
    'confirmed': confirmed,
    'writeStatus': acknowledged ? 'acknowledged' : 'unconfirmed',
    if (!biliFailed(after) && after['isSeasonFollowed'] is bool)
      'isSeasonFollowed': after['isSeasonFollowed'],
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

Future<Map> biliWatchLaterFeed(Map p, Map session) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (page is! int || page < 1 || page > 50)
    return biliError('queryError', 'query');
  const size = 20;
  final query = await biliSignedQuery({
    'pn': page,
    'ps': size,
    'viewed': 0,
    'key': '',
    'asc': false,
    'need_split': true,
    'web_location': 333.881,
  }, session);
  if (biliFailed(query)) return query;
  final response = await biliRequest(
    '/x/v2/history/toview/web',
    session,
    query: query,
    raw: true,
  );
  if (biliFailed(response)) return response;
  if (response['code'] is! int) return biliError('protocolError', 'plugin');
  if (response['code'] == -101) return biliError('authError', 'auth');
  final data = response['data'];
  final count = biliMap(data)['count'];
  if (response['code'] != 0 || data is! Map || count is! int || count < 0)
    return biliError('protocolError', 'plugin');
  final rows = data['list'] == null && count == 0 ? [] : data['list'];
  if (rows is! List) return biliError('protocolError', 'plugin');
  final items = <Map>[];
  for (final raw in rows) {
    final row = biliMap(raw);
    final owner = biliMap(row['owner']);
    final item = biliVideoSummary({
      ...row,
      'mid': owner['mid'] ?? row['mid'],
      'author': owner['name'] ?? row['author'],
      'upic': owner['face'] ?? row['upic'],
    }, requireCreator: false, firstPartKnown: true);
    if (!biliFailed(item)) items.add(item);
  }
  final hasMore = page * size < count && rows.length == size && page < 50;
  return {
    'items': items,
    'cursor': hasMore ? {'page': page + 1} : null,
  };
}

Map biliVideoCoinAction() => {
  'id': 'videoCoin',
  'scope': 'work',
  'operation': 'videoCoin',
  'read': 'videoCoinInfo',
  'confirmOperation': 'confirmVideoCoin',
  'confirmedWrite': true,
  'accountCredential': 'userId',
  'confirmationParameters': [
    'multiply',
    'selectLike',
    '_readCoins',
    '_readMaxCoins',
    '_readAccountId',
  ],
  'icon': 'coin',
  'stateKey': 'coins',
  'countKey': 'coins',
  'label': pluginTextFallback('videoCoin'),
  'labelKey': 'videoCoin',
  'fields': [],
};

Future<Map> biliVideoCoinInfo(Map p, Map session) async {
  final id = biliString(p['id']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)))
    return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final bvid = id.substring(6);
  final video = await biliUgcView(bvid, session);
  if (biliFailed(video)) return video;
  final maxCoins = video['copyright'] == 2 ? 1 : 2;
  final response = await biliRequest(
    '/x/web-interface/archive/coins',
    session,
    query: {'bvid': bvid},
    raw: true,
  );
  if (biliFailed(response)) return response;
  if (response['code'] is! int) return biliError('protocolError', 'plugin');
  if (response['code'] == -101) return biliError('authError', 'auth');
  final data = response['data'];
  final given = biliMap(data)['multiply'];
  if (response['code'] != 0 || data is! Map || given is! int || given < 0 || given > 2)
    return biliError('protocolError', 'plugin');
  final remaining = maxCoins - given;
  final options = <Map>[
    if (remaining >= 1)
      {'value': '1', 'label': pluginTextFallback('coinOne'), 'labelKey': 'coinOne'},
    if (remaining >= 2)
      {'value': '2', 'label': pluginTextFallback('coinTwo'), 'labelKey': 'coinTwo'},
    if (remaining <= 0)
      {'value': '0', 'label': pluginTextFallback('coinAlreadyFull'), 'labelKey': 'coinAlreadyFull'},
  ];
  final cfg = biliMap(session['_config']);
  final preferredCoin = cfg['defaultCoinCount'] == '1' ? 1 : 2;
  final initialCoin = remaining <= 0
      ? 0
      : preferredCoin > remaining
      ? remaining
      : preferredCoin;
  final initialSelectLike = cfg['defaultCoinLike'] != false;
  return {
    'multiply': '$initialCoin',
    'selectLike': initialSelectLike,
    'coins': given,
    '_readCoins': given,
    '_readMaxCoins': maxCoins,
    '_readAccountId': account['id'],
    'fields': [
      {
        'key': 'multiply',
        'type': 'select',
        'options': options,
        'label': pluginTextFallback('coinCount'),
        'labelKey': 'coinCount',
      },
      {
        'key': 'selectLike',
        'type': 'boolean',
        'label': pluginTextFallback('coinSelectLike'),
        'labelKey': 'coinSelectLike',
      },
    ],
  };
}

Future<Map> biliVideoCoin(Map p, Map session, {bool confirmOnly = false}) async {
  final id = biliString(p['id']);
  final rawMultiply = '${p['multiply'] ?? ''}';
  final count = int.tryParse(rawMultiply);
  final selectLike = p['selectLike'] == true;
  final readCoins = p['_readCoins'], readMax = p['_readMaxCoins'];
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) ||
      count == null || count < 0 || count > 2 ||
      readCoins is! int || readCoins < 0 || readCoins > 2 ||
      readMax is! int || readMax < 1 || readMax > 2 ||
      !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', confirmOnly ? 'query' : 'write_rejected');
  final before = await biliVideoCoinInfo(p, session);
  if (biliFailed(before)) return confirmOnly ? before : biliReadRejected(before);
  if (before['_readAccountId'] != p['_readAccountId'])
    return biliError('identityMismatch', confirmOnly ? 'auth_changed' : 'write_rejected');
  final current = before['_readCoins'] as int;
  final target = (readCoins + count).clamp(0, readMax);
  if (confirmOnly)
    return {'confirmed': current >= target, 'coins': current};
  if (count == 0 || current >= readMax)
    return {'confirmed': true, 'writeStatus': 'notNeeded', 'coins': current};
  if (current != readCoins || current + count > readMax)
    return biliError('unconfirmed', 'write_rejected');
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest(
    '/x/web-interface/coin/add',
    session,
    data: {
      'bvid': id.substring(6),
      'multiply': count,
      'select_like': selectLike ? 1 : 0,
      'csrf': csrf,
    },
    raw: true,
    acceptedCodes: [-111, 34005],
  );
  final code = response['code'], acknowledged = code is int && (code == 0 || code == 34005);
  if (code is int && (code == -101 || code == -111))
    return biliError('authError', 'write_rejected');
  session['_prewriteRead'] = true;
  final after = await biliVideoCoinInfo(p, session);
  final afterCoins = !biliFailed(after) && after['_readCoins'] is int
      ? after['_readCoins'] as int
      : null;
  final confirmed = acknowledged && afterCoins != null &&
      after['_readAccountId'] == p['_readAccountId'] && afterCoins >= target;
  return {
    'confirmed': confirmed,
    'writeStatus': acknowledged ? 'acknowledged' : 'unconfirmed',
    if (afterCoins != null) 'coins': afterCoins,
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

Map biliVideoTripleAction() => {
  'id': 'videoTriple',
  'scope': 'work',
  'operation': 'videoTriple',
  'read': 'videoTripleInfo',
  'confirmOperation': 'confirmVideoTriple',
  'confirmedWrite': true,
  'accountCredential': 'userId',
  'confirmationParameters': [
    'confirm',
    '_readLiked',
    '_readCoins',
    '_readFavoured',
    '_readAid',
    '_readAccountId',
  ],
  'icon': 'triple',
  'mode': 'combo',
  'stateKey': 'tripled',
  'comboActionIds': ['videoLike', 'videoCoin', 'videoFavorite'],
  'label': pluginTextFallback('videoTriple'),
  'labelKey': 'videoTriple',
  'fields': [],
};

Future<Map> biliVideoTripleInfo(Map p, Map session) async {
  final id = biliString(p['id']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)))
    return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final bvid = id.substring(6);
  final video = await biliUgcView(bvid, session);
  if (biliFailed(video)) return video;
  final aid = biliString(video['aid']);
  final likeRes = await biliRequest(
    '/x/web-interface/archive/has/like',
    session,
    query: {'bvid': bvid},
    raw: true,
  );
  if (biliFailed(likeRes)) return likeRes;
  if (likeRes['code'] == -101) return biliError('authError', 'auth');
  if (likeRes['code'] != 0 || likeRes['data'] is! int)
    return biliError('protocolError', 'plugin');
  final coinRes = await biliRequest(
    '/x/web-interface/archive/coins',
    session,
    query: {'bvid': bvid},
    raw: true,
  );
  if (biliFailed(coinRes)) return coinRes;
  if (coinRes['code'] == -101) return biliError('authError', 'auth');
  final coins = biliMap(coinRes['data'])['multiply'];
  if (coinRes['code'] != 0 || coins is! int || coins < 0 || coins > 2)
    return biliError('protocolError', 'plugin');
  final favRes = await biliRequest(
    '/x/v2/fav/video/favoured',
    session,
    query: {'aid': aid},
    raw: true,
  );
  if (biliFailed(favRes)) return favRes;
  if (favRes['code'] == -101) return biliError('authError', 'auth');
  final favoured = biliMap(favRes['data'])['favoured'];
  if (favRes['code'] != 0 || favoured is! bool)
    return biliError('protocolError', 'plugin');
  final liked = likeRes['data'] == 1;
  return {
    'confirm': true,
    'tripled': liked && coins >= 1 && favoured,
    '_readLiked': liked,
    '_readCoins': coins,
    '_readFavoured': favoured,
    '_readAid': aid,
    '_readAccountId': account['id'],
    'fields': [
      {
        'key': 'confirm',
        'type': 'boolean',
        'label': pluginTextFallback('tripleConfirm'),
        'labelKey': 'tripleConfirm',
      },
    ],
  };
}

Future<Map> biliVideoTriple(Map p, Map session, {bool confirmOnly = false}) async {
  final id = biliString(p['id']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) ||
      p['confirm'] != true ||
      p['_readLiked'] is! bool ||
      p['_readCoins'] is! int ||
      p['_readFavoured'] is! bool ||
      !biliId(biliString(p['_readAid'])) ||
      !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', confirmOnly ? 'query' : 'write_rejected');
  final before = await biliVideoTripleInfo(p, session);
  if (biliFailed(before)) return confirmOnly ? before : biliReadRejected(before);
  if (before['_readAccountId'] != p['_readAccountId'] ||
      before['_readAid'] != p['_readAid'])
    return biliError('identityMismatch', confirmOnly ? 'auth_changed' : 'write_rejected');
  final alreadyTripled = before['tripled'] == true;
  if (confirmOnly)
    return {'confirmed': alreadyTripled, 'tripled': alreadyTripled};
  if (alreadyTripled)
    return {'confirmed': true, 'writeStatus': 'notNeeded', 'tripled': true};
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest(
    '/x/web-interface/archive/like/triple',
    session,
    data: {'bvid': id.substring(6), 'csrf': csrf},
    raw: true,
    acceptedCodes: [-111],
  );
  final code = response['code'], acknowledged = code is int && code == 0;
  if (code is int && (code == -101 || code == -111))
    return biliError('authError', 'write_rejected');
  session['_prewriteRead'] = true;
  final after = await biliVideoTripleInfo(p, session);
  final afterTripled = !biliFailed(after) && after['tripled'] == true;
  final confirmed = acknowledged &&
      afterTripled &&
      after['_readAccountId'] == p['_readAccountId'] &&
      after['_readAid'] == p['_readAid'];
  return {
    'confirmed': confirmed,
    'writeStatus': acknowledged ? 'acknowledged' : 'unconfirmed',
    if (!biliFailed(after)) 'tripled': afterTripled,
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

// The existing confirmed-form journal owns writes. Only a full UGC detail
// supplies this action in its declarative block; PGC and posts do not borrow it.
Map biliVideoLikeAction() => {
  'id': 'videoLike', 'scope': 'work', 'operation': 'videoLike',
  'read': 'videoLikeInfo', 'confirmOperation': 'confirmVideoLike',
  'confirmedWrite': true, 'accountCredential': 'userId',
  'confirmationParameters': ['value', '_readLiked', '_readAccountId'],
  'icon': 'thumbUp', 'mode': 'toggle', 'stateKey': 'isLiked', 'countKey': 'likes',
  'longPressAction': 'videoTriple', 'comboActionIds': ['videoLike', 'videoCoin', 'videoFavorite'],
  'label': pluginTextFallback('like'), 'labelKey': 'like', 'fields': [],
};

Future<Map> biliVideoLikeInfo(Map p, Map session) async {
  final id = biliString(p['id']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)))
    return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final response = await biliRequest('/x/web-interface/archive/has/like', session,
    query: {'bvid': id.substring(6)}, raw: true);
  if (biliFailed(response)) return response;
  if (response['code'] is! int) return biliError('protocolError', 'plugin');
  if (response['code'] == -101) return biliError('authError', 'auth');
  if (response['code'] != 0 || response['data'] is! int ||
      ![0, 1].contains(response['data']))
    return biliError('protocolError', 'plugin');
  final liked = response['data'] == 1;
  return {
    'value': liked, 'isLiked': liked, '_readLiked': liked,
    '_readAccountId': account['id'],
    'fields': [{'key': 'value', 'type': 'boolean', 'label': pluginTextFallback('like'), 'labelKey': 'like'}],
  };
}

Future<Map> biliVideoLike(Map p, Map session, {bool confirmOnly = false}) async {
  final id = biliString(p['id']), desired = p['value'];
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) ||
      desired is! bool || p['_readLiked'] is! bool ||
      !biliId(biliString(p['_readAccountId'])))
    return biliError('queryError', confirmOnly ? 'query' : 'write_rejected');
  final before = await biliVideoLikeInfo(p, session);
  if (biliFailed(before)) return confirmOnly ? before : biliReadRejected(before);
  if (before['_readAccountId'] != p['_readAccountId'])
    return biliError('identityMismatch', confirmOnly ? 'auth_changed' : 'write_rejected');
  if (confirmOnly) return {'confirmed': before['isLiked'] == desired, 'isLiked': before['isLiked']};
  if (before['isLiked'] == desired)
    return {'confirmed': true, 'writeStatus': 'notNeeded', 'isLiked': desired};
  if (before['isLiked'] != p['_readLiked'])
    return biliError('unconfirmed', 'write_rejected');
  final csrf = biliWriteCsrf(session);
  if (csrf.isEmpty) return biliError('authError', 'write_rejected');
  session.remove('_prewriteRead');
  final response = await biliRequest('/x/web-interface/archive/like', session,
    data: {'bvid': id.substring(6), 'like': desired ? 1 : 2, 'csrf': csrf},
    raw: true, acceptedCodes: [-111]);
  final code = response['code'], acknowledged = code is int && code == 0;
  if (code is int && (code == -101 || code == -111))
    return biliError('authError', 'write_rejected');
  // Preserve an explicit acknowledgement even when the independent GET fails.
  // The host retains the form's pending receipt; no write is repeated here.
  session['_prewriteRead'] = true;
  final after = await biliVideoLikeInfo(p, session);
  final confirmed = acknowledged && !biliFailed(after) &&
      after['_readAccountId'] == p['_readAccountId'] && after['isLiked'] == desired;
  return {
    'confirmed': confirmed,
    'writeStatus': acknowledged ? 'acknowledged' : 'unconfirmed',
    if (!biliFailed(after) && after['isLiked'] is bool) 'isLiked': after['isLiked'],
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

bool? biliSavingFlag(dynamic value) {
  if (value is bool) return value;
  return value is int && [0, 1].contains(value) ? value == 1 : null;
}

Map biliUgcSavingEvidence(Map data) {
  final rights = biliMap(data['rights']);
  final allowed = biliSavingFlag(rights['download']);
  // Qualified ordinary-UGC shape from the approved bounded rule. No meaning of
  // free_watch or collection-display flags is inferred from this shape check.
  final ordinary = ['movie', 'pay', 'ugc_pay', 'ugc_pay_preview', 'arc_pay',
    'free_watch', 'is_stein_gate'].every((key) => rights[key] is int && rights[key] == 0) &&
    ['is_upower_exclusive', 'is_upower_play', 'is_chargeable_season',
      'is_upower_preview'].every((key) => data[key] == false) &&
    data['is_season_display'] is bool;
  return {
    if (allowed != null) 'downloadAllowed': allowed,
    if (ordinary) 'previewExcluded': true,
  };
}

Map? biliDurationObservation(dynamic value, String unit, String source) {
  if (value is! int || value <= 0 || value > 9007199254740991) return null;
  return {'value': value, 'unit': unit, 'source': source,
    'quantization': 'wholeUnitUnknownRounding'};
}

Map biliSavingObservations(Map work, Map asset, Map data, bool pgc) {
  final source = biliMap(biliMap(work['extensions'])['bilibili']);
  final original = biliMap(source['saving']);
  final result = <String, dynamic>{
    for (final key in ['downloadAllowed', 'previewExcluded'])
      if (original[key] is bool) key: original[key],
  };
  // Keep each fresh endpoint's statement in its original integer unit. No
  // rounding direction, equality or complete-duration allowance is inferred.
  final assetDuration = biliMap(biliMap(asset['extensions'])['bilibili'])['savingDuration'];
  final playbackDuration = biliDurationObservation(data['timelength'], 'milliseconds', 'playbackResponse');
  if (assetDuration is Map) result['assetDuration'] = assetDuration;
  if (playbackDuration != null) result['playbackDuration'] = playbackDuration;
  if (pgc) {
    final season = biliSavingFlag(biliMap(source['seasonRights'])['allow_download']);
    final episode = biliSavingFlag(biliMap(source['episodeRights'])['allow_download']);
    if (season == false || episode == false) result['downloadAllowed'] = false;
    if (season == true && episode == true) result['downloadAllowed'] = true;
  }
  final preview = biliSavingFlag(data['is_preview']);
  if (preview != null) result['previewExcluded'] = !preview;
  if (data['is_preview'] != null && preview == null ||
      data['is_drm'] != null && data['is_drm'] is! bool)
    result.remove('previewExcluded');
  return result;
}

Map biliFormatMetadata(Map row, bool video) {
  final number = row['id'], codecs = row['codecs'];
  final mime = row['mimeType'] ?? row['mime_type'];
  if (number is! int || number <= 0 || number > 9007199254740991 ||
      codecs != null && (codecs is! String ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$').hasMatch(codecs)) ||
      mime != null && !(video ? ['video/mp4', 'video/webm'] : ['audio/mp4', 'audio/webm']).contains(mime))
    return biliError('protocolError', 'plugin');
  final result = <String, dynamic>{
    'id': '${video ? 'v' : 'a'}$number-${codecs ?? 'unknown'}',
    'kind': video ? 'video' : 'audio',
    if (video) 'profileId': 'q$number',
    if (codecs != null) 'codecs': codecs,
    if (mime != null) 'mimeType': mime,
  };
  final fields = video
    ? {'width': 'width', 'height': 'height', 'bandwidth': 'bitRate'}
    : {'sampleRate': 'sampleRate', 'channels': 'channels', 'bandwidth': 'bitRate'};
  for (final field in fields.entries) {
    final value = row[field.key];
    if (value == null) continue;
    final maximum = field.key == 'bandwidth' ? 9007199254740991 : 2147483647;
    if (value is! int || value <= 0 || value > maximum)
      return biliError('protocolError', 'plugin');
    result[field.value] = value;
  }
  final rate = row['frameRate'] ?? row['frame_rate'];
  if (video && rate != null) {
    if (rate is! String ||
        !RegExp(r'^(?:[1-9][0-9]{0,5}(?:/[1-9][0-9]{0,5})?|(?:0|[1-9][0-9]{0,5})\.[0-9]{1,6})$').hasMatch(rate) ||
        !rate.contains('/') && double.parse(rate) <= 0)
      return biliError('protocolError', 'plugin');
    result['frameRate'] = rate;
  }
  return result;
}

Future<Map> biliReadMediaOffers(Map p, Map session, {
  Map? loadedDetail, bool trace = false, bool reuseSigningKey = false,
  Map? routePlayurl,
}) async {
  final id = biliString(p['workId']), cid = biliString(p['assetId']);
  final profile = p['profileId'];
  final requested = profile is String ? RegExp(r'^q([1-9][0-9]{0,3})$').firstMatch(profile) : null;
  if (profile != null && (requested == null || p['quality'] != null)) return biliError('queryError', 'query');
  final quality = profile == null ? p['quality'] ?? 80 : int.parse(requested![1]!);
  final ugc = id.startsWith('video:') && biliBvid(id.substring(6));
  final pgc = id.startsWith('episode:') && biliId(id.substring(8));
  if (!(ugc || pgc) || !biliId(cid) ||
      quality is! int || quality < 1 || quality > 1000)
    return biliError('queryError', 'query');
  int? tick() => trace ? DateTime.now().millisecondsSinceEpoch : null;
  final verificationStarted = tick();
  final detail = ugc && profile == null && p['quality'] == null
    ? biliReusablePlaybackDetail(loadedDetail, id, cid) : null;
  final work = detail ?? await biliGetWork(id, session);
  if (biliFailed(work)) return work;
  final assets = biliList(work['assets']).where((row) => biliMap(row)['id'] == cid).toList();
  if (assets.length != 1) return biliError('contentError', 'content');
  final verificationFinished = tick();
  final query = <String, dynamic>{
    'qn': quality, 'fnver': 0, 'fnval': 4048, 'fourk': 1,
  };
  Map data;
  int? wbiMs;
  int? playurlStarted;
  final playurlTiming = trace ? <String, dynamic>{} : null;
  if (routePlayurl != null && detail != null) {
    data = routePlayurl;
  } else if (pgc) {
    playurlStarted = tick();
    final response = await biliRequest('/pgc/player/web/playurl', session,
      query: {...query, 'ep_id': id.substring(8)}, raw: true,
      timing: playurlTiming,
      reportSourceRejection: true);
    if (biliFailed(response)) return response;
    if (response['code'] == -101) return biliError('authError', 'auth');
    if (response['result'] is! Map) return biliError('protocolError', 'plugin');
    data = biliMap(response['result']);
  } else {
    final wbiStarted = tick();
    final signed = await biliSignedQuery({
      ...query, 'bvid': id.substring(6), 'cid': cid,
    }, session, reuseGuestKey: reuseSigningKey && profile == null && p['quality'] == null);
    if (biliFailed(signed)) return signed;
    playurlStarted = tick();
    if (wbiStarted != null) wbiMs = playurlStarted! - wbiStarted;
    data = await biliRequest('/x/player/wbi/playurl', session, query: signed,
      timing: playurlTiming,
      reportSourceRejection: true);
    if (biliFailed(data) || data['v_voucher'] != null) {
      await biliForgetRejectedWbiKey(session);
      if (biliFailed(data)) return data;
    }
  }
  final playurlFinished = tick();
  if (data['v_voucher'] != null) return biliError('riskError', 'verification_required');
  final dash = biliMap(data['dash']);
  final video = dash['video'], audio = dash['audio'];
  final actual = data['quality'], duration = data['timelength'];
  final advertised = data['accept_quality'];
  if (video is! List || video.isEmpty || video.length > 128 ||
      audio != null && (audio is! List || audio.length > 64) ||
      actual != null && (actual is! int || actual <= 0 || actual > 1000) ||
      duration != null && (duration is! int || duration <= 0 || duration > 9007199254740991) ||
      advertised != null && (advertised is! List || advertised.length > 64))
    return biliError('protocolError', 'plugin');
  final advertisedQualities = <int>[];
  for (final value in biliList(advertised)) {
    if (value is! int || value < 1 || value > 1000 || advertisedQualities.contains(value))
      return biliError('protocolError', 'plugin');
    advertisedQualities.add(value);
  }
  final dolby = dash['dolby'], flac = dash['flac'];
  final descriptions = data['accept_description'];
  if (advertised != null && descriptions != null &&
      (descriptions is! List || descriptions.length != advertisedQualities.length ||
       descriptions.any((value) => value is! String || value.trim().isEmpty || value.length > 256 || RegExp(r'[\x00-\x1f\x7f]').hasMatch(value))))
    return biliError('protocolError', 'plugin');
  String profileLabel(int i) {
    if (descriptions is List) return biliCatalogTitle(descriptions[i]);
    final labels = <int, String>{5:'144P',6:'240P',16:'360P',32:'480P',64:'720P',74:'720P60',80:'1080P',112:'1080P+',116:'1080P60',120:'4K',125:'HDR',126:'Dolby Vision',127:'8K'};
    return labels[advertisedQualities[i]] ?? biliText('qualityUnknown');
  }
  if (dolby != null && dolby is! Map || flac != null && flac is! Map)
    return biliError('protocolError', 'plugin');
  final dolbyAudio = biliMap(dolby)['audio'], flacAudio = biliMap(flac)['audio'];
  if (dolbyAudio != null && (dolbyAudio is! List || dolbyAudio.length > 64) ||
      flacAudio != null && flacAudio is! Map)
    return biliError('protocolError', 'plugin');
  final audioRows = <dynamic>[
    ...biliList(audio), ...biliList(dolbyAudio),
    if (flacAudio != null) flacAudio,
  ];
  if (audioRows.length > 64) return biliError('protocolError', 'plugin');
  final videoFormats = <Map>[], audioFormats = <Map>[], seen = <String>{};
  for (final rows in [video, audioRows]) {
    final isVideo = identical(rows, video);
    for (final row in rows) {
      if (row is! Map) return biliError('protocolError', 'plugin');
      final format = biliFormatMetadata(row, isVideo);
      if (biliFailed(format)) return format;
      if (!seen.add(format['id'])) return biliError('protocolError', 'plugin');
      (isVideo ? videoFormats : audioFormats).add(format);
    }
  }
  final saving = biliSavingObservations(work, biliMap(assets.single), data, pgc);
  final source = biliMap(biliMap(work['extensions'])['bilibili']);
  final ordinaryUgc = ugc && biliMap(source['saving'])['previewExcluded'] == true;
  // Only the reviewed normal DASH shape makes an explicit absence statement.
  // Missing/null audio, hybrid responses and restricted/unknown preview shapes
  // remain unknown, even if this parser happened to find no audio offers.
  final silent = audio is List && audio.isEmpty && audioRows.isEmpty &&
      actual != null && duration != null && saving['previewExcluded'] == true &&
      (data['is_drm'] == null || data['is_drm'] == false) &&
      data['durl'] == null &&
      (dolby == null || biliMap(dolby).containsKey('audio')) &&
      (flac == null || biliMap(flac).containsKey('audio'));
  if (session['_wbiCandidate'] != null) await biliRememberAcceptedWbiKey(session);
  return {'data': data, 'videoRows': video, 'audioRows': audioRows, 'catalog': {
    'workId': id, 'assetId': cid,
    if (actual != null) 'actualQuality': actual,
    if (advertised != null) 'advertisedQualities': advertisedQualities,
    if (advertised != null) 'profiles': [for (var i = 0; i < advertisedQualities.length; i++) {'id': 'q${advertisedQualities[i]}', 'label': profileLabel(i)}],
    if (duration != null) 'durationMs': duration,
    'videoFormats': videoFormats, 'audioFormats': audioFormats,
    if (silent) 'hasAudio': false,
    if (data['is_preview'] is bool) 'sourcePreview': data['is_preview'],
    if (data['is_preview'] is int && [0, 1].contains(data['is_preview']))
      'sourcePreview': data['is_preview'] == 1,
    if (data['is_drm'] is bool) 'sourceEncrypted': data['is_drm'],
    'saving': saving,
  }, 'ordinaryUgc': ordinaryUgc,
    if (verificationStarted != null) '_catalogTiming': {
      'detailReused': detail != null,
      'partVerificationMs': verificationFinished! - verificationStarted,
      'playurlMs': playurlFinished! - playurlStarted!,
      if (playurlTiming != null) 'playurlHttp': playurlTiming,
      if (wbiMs != null) 'wbiMs': wbiMs,
      if (wbiMs != null) 'wbiNav': biliMap(session['_wbiNavTiming']),
      if (wbiMs != null) 'wbiKeyCacheHit': session['_wbiKeyRevision'] is int,
    },
  };
}

Map? biliReusablePlaybackDetail(Map? detail, String id, String cid) {
  if (detail == null || detail['id'] != id) return null;
  final source = biliMap(biliMap(detail['extensions'])['bilibili']);
  final parts = biliList(detail['assets']);
  // Live playurl still decides preview/encryption and the current DASH tracks.
  if (source['kind'] != 'ugc' || source['bvid'] != id.substring(6) ||
      biliMap(source['saving'])['previewExcluded'] != true || parts.length != 1)
    return null;
  final part = biliMap(parts.single);
  return part['id'] == cid && part['formatCatalog'] == true ? detail : null;
}

Future<Map> biliMediaFormats(Map p, Map session, {
  Map? loadedDetail, bool trace = false, bool reuseSigningKey = true,
  bool preferDirectVideo = true, Map? routePlayurl,
}) async {
  final offers = await biliReadMediaOffers(p, session,
    loadedDetail: loadedDetail, trace: trace, reuseSigningKey: reuseSigningKey,
    routePlayurl: routePlayurl);
  if (biliFailed(offers)) return offers;
  final catalog = biliMap(offers['catalog']);
  final dashTiming = trace ? <String, dynamic>{} : null;
  final canPrepare = p['preparePlayback'] == true && p['profileId'] == null && p['quality'] == null;
  final prepared = canPrepare
    ? biliPrepareDashPlayback(offers, catalog, preferDirectVideo, dashTiming, 32) : null;
  final profiles = <String, dynamic>{};
  if (canPrepare && p['preparePlaybackByProfile'] == true) {
    final qualities = p['preparePlaybackProfileLimit'] == 5
      ? [64, 74, 80, 112, 116] : [64, 80];
    for (final quality in qualities) {
      final pair = biliPrepareDashPlayback(offers, catalog, preferDirectVideo, null, quality);
      if (pair != null) profiles['q$quality'] = pair;
    }
  }
  final usedIdentity = session.remove('_verifiedPlaybackMixin') is String;
  // Only the exact, public DASH offer can use the preceding identity check.
  // Other successful shapes still need the original live account check.
  if (usedIdentity && prepared == null && profiles.isEmpty) {
    final account = await biliAccount(session);
    if (biliFailed(account)) return account;
  }
  return {...catalog, if (prepared != null) 'preparedPlayback': prepared,
    if (profiles.isNotEmpty) 'preparedPlaybackByProfile': profiles,
    if (trace) '_catalogTiming': {
      ...biliMap(offers['_catalogTiming']),
      'identityReused': usedIdentity && (prepared != null || profiles.isNotEmpty),
      if (dashTiming != null) ...dashTiming,
    }};
}

// The route CID is enough to request offers. Only a matching ordinary detail
// can allow those offers to leave this operation.
Future<Map> biliRoutePlayurl(String bvid, String cid, Map session) async {
  try {
    final signed = await biliSignedQuery({
      'bvid': bvid, 'cid': cid, 'qn': 80, 'fnver': 0, 'fnval': 4048, 'fourk': 1,
    }, session);
    if (biliFailed(signed)) return {};
    final reply = await biliRequest('/x/player/wbi/playurl', session, query: signed);
    return biliFailed(reply) ? <String, dynamic>{} : reply;
  } catch (_) {
    return {};
  }
}

Future<Map> biliWorkWithRoutePlayback(String id, String cid, Map session) async {
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) || !biliId(cid))
    return await biliGetWork(id, session);
  final pending = biliRoutePlayurl(id.substring(6), cid, session);
  final work = await biliGetWork(id, session);
  if (biliFailed(work) || biliReusablePlaybackDetail(work, id, cid) == null)
    return work;
  // A slow optional playurl must not keep the detail page loading.
  try {
    final result = await pending.timeout(const Duration(milliseconds: 600),
        onTimeout: () => <String, dynamic>{});
    if (result.isEmpty) return work;
    final catalog = await biliMediaFormats({
      'workId': id, 'assetId': cid, 'preparePlayback': true,
      'preparePlaybackByProfile': true, 'preparePlaybackProfileLimit': 5,
    }, session, loadedDetail: work, routePlayurl: result);
    if (catalog['preparedPlayback'] is Map ||
        biliMap(catalog['preparedPlaybackByProfile']).isNotEmpty)
      work['_initialPlaybackCatalog'] = catalog;
  } catch (_) {
    // Preparing playback is optional. Preserve the verified detail for retry.
  }
  return work;
}

// Only actual AVC/AAC tracks from a verified ordinary UGC response can be
// prepared. A profile ID is independent of the dimensions of a cropped video.
Map? biliPrepareDashPlayback(Map offers, Map catalog, bool preferDirectVideo, Map? timing, int quality) {
  final data = biliMap(offers['data']);
  if (offers['ordinaryUgc'] != true ||
      biliMap(catalog['saving'])['previewExcluded'] != true ||
      data['is_drm'] != null && data['is_drm'] != false ||
      data['durl'] != null || catalog['durationMs'] == null ||
      catalog['actualQuality'] is! int || catalog['actualQuality'] < 32) return null;
  final tracks = <Map>[], now = DateTime.now().millisecondsSinceEpoch;
  int? validUntil;
  var directVideoPromoted = false;
  for (final kind in ['video', 'audio']) {
    final formats = biliList(catalog['${kind}Formats']);
    final rows = biliList(offers['${kind}Rows']);
    Map? selected;
    for (var i = 0; i < formats.length; i++) {
      final format = biliMap(formats[i]);
      // The response quality describes the requested/default stream. Only
      // concrete DASH rows, never advertised grades, can supply transport.
      final eligible = kind == 'video'
        ? format['profileId'] == 'q$quality' && (quality != 32 || format['height'] == 480) &&
          biliString(format['codecs']).startsWith('avc1.') && format['mimeType'] == 'video/mp4'
        : format['id'] == 'a30280-mp4a.40.2' && format['mimeType'] == 'audio/mp4';
      if (!eligible) continue;
      // Multiple eligible rows make this bounded offer ambiguous.
      if (selected != null) return null;
      final track = biliDashTrack(biliMap(rows[i]), format,
          playbackMirrors: preferDirectVideo);
      if (biliFailed(track)) return null;
      final valid = <Map>[];
      for (final resource in [track['resource'], ...biliList(track['backupResources'])]) {
        final expires = biliDashPlaybackDeadline(resource);
        if (expires == null || expires <= now) continue;
        if (validUntil == null || expires < validUntil) validUntil = expires;
        valid.add(resource);
      }
      if (valid.isEmpty) return null;
      if (kind == 'video' && preferDirectVideo) {
        final row = biliMap(rows[i]);
        final chosen = valid.first['locator'];
        directVideoPromoted = chosen != (row['baseUrl'] ?? row['base_url']) &&
            biliDashDirect(Uri.parse(chosen));
      }
      selected = {...track, 'resource': valid.first,
        'backupResources': valid.skip(1).toList()};
    }
    if (selected == null) return null;
    tracks.add(selected);
  }
  if (timing != null) timing['directVideoCdnPreferred'] = directVideoPromoted;
  return {'validUntilMs': validUntil, 'video': tracks[0], 'audio': tracks[1]};
}

int? biliDashPlaybackDeadline(Map resource) {
  try {
    final uri = Uri.parse(resource['locator']);
    final deadlines = uri.query.split('&').where((part) =>
      Uri.decodeQueryComponent(part.split('=').first) == 'deadline').toList();
    if (deadlines.length != 1) return null;
    final match = RegExp(r'^deadline=([0-9]{10})$').firstMatch(deadlines.single);
    // Leave time for the native player to establish its first CDN reads.
    return match == null ? null : int.parse(match[1]!) * 1000 - 60000;
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
}

String? biliDashFrameRate(String? value) {
  if (value == null || !value.contains('.')) return value;
  final parts = value.split('.');
  var numerator = int.parse(parts.join()),
      denominator = int.parse('1'.padRight(parts.last.length + 1, '0'));
  var a = numerator, b = denominator;
  while (b != 0) { final remainder = a % b; a = b; b = remainder; }
  numerator = numerator ~/ a; denominator = denominator ~/ a;
  if (numerator > 999999 || denominator > 999999) return null;
  return denominator == 1 ? '$numerator' : '$numerator/$denominator';
}

bool biliDashDirect(Uri uri) =>
    uri.host.startsWith('upos-') && !uri.host.split('.').first.contains('302') &&
    uri.path.startsWith('/upgcxcode/') && !uri.query.split('&').contains('os=mcdn');

// Only a playurl track row can supply a media path, never an HTTP Location.
// Preserve the entire signed path and query verbatim. Peer hosts and ports
// never become request destinations. Do not translate /v1/resource, arbitrary
// links, international CDN signatures or expired resources.
String? biliDashMirrorSuffix(String value, Uri uri) {
  // Bcache nodes can also redirect. Keep the signed track on a fixed
  // mirror even when there is no UPOS entry in the original list.
  final bili = uri.host.endsWith('.bilivideo.com') || uri.host.endsWith('.bilivideo.cn');
  final cdn = bili && uri.port == 443;
  final peer = (bili || uri.host.endsWith('.mountaintoys.cn')) &&
      uri.port == 4483 && uri.query.split('&').contains('os=mcdn');
  if ((!cdn && !peer) || uri.userInfo.isNotEmpty || uri.hasFragment ||
      uri.scheme != 'https' || !value.startsWith('https://') ||
      !RegExp(r'^/upgcxcode/[0-9]{2}/[0-9]{2}/[0-9]{1,20}/[0-9]{1,20}-[0-9]+-[0-9]+\.m4s$').hasMatch(uri.path) ||
      uri.query.split('&').where((p) => RegExp(r'^upsig=[0-9a-fA-F]{32}$').hasMatch(p)).length != 1)
    return null;
  final start = value.indexOf('/', 8);
  if (start < 0 || value.substring(start) != uri.path + '?' + uri.query) return null;
  final expires = biliDashPlaybackDeadline({'locator': value});
  if (expires == null || expires <= DateTime.now().millisecondsSinceEpoch) return null;
  return value.substring(start);
}

Map biliPlaybackLocators(Map row, {bool mp4 = false, bool playbackMirrors = false}) {
  final backups = <dynamic>[];
  for (final key in ['backupUrl', 'backup_url']) {
    final values = row[key];
    if (values == null) continue;
    if (values is! List || values.length > 8 || values.any((value) => value is! String))
      return biliError('protocolError', 'plugin');
    backups.addAll(values);
  }
  final locators = <String>[], direct = <String>[];
  String? mirrorSuffix;
  for (final value in [if (mp4) row['url'] else ...[row['baseUrl'], row['base_url']], ...backups]) {
    if (value is! String || value.length > 8192 || RegExp(r'[\x00-\x20\x7f]').hasMatch(value)) continue;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.hasFragment) continue;
    if (playbackMirrors && mirrorSuffix == null) {
      mirrorSuffix = biliDashMirrorSuffix(value, uri);
    }
    if (uri.port != 443 || !biliAllowedVideoHost(uri.host)) continue;
    final locator = uri.toString();
    if (locators.contains(locator) || direct.contains(locator)) continue;
    if (playbackMirrors && biliDashDirect(uri)) {
      direct.add(locator);
    } else {
      locators.add(locator);
    }
  }
  // Prefer the original direct resources. Fixed Bilibili mirrors keep the
  // same representation when all remaining endpoints are peers or redirects.
  if (mirrorSuffix != null) {
    for (final host in ['upos-sz-mirrorali.bilivideo.com', 'upos-sz-mirrorcos.bilivideo.com']) {
      final url = 'https://' + host + mirrorSuffix;
      if (url.length <= 8192 && !direct.contains(url) && !locators.contains(url)) direct.add(url);
    }
  }
  return {'locators': [...direct, ...locators].take(9).toList()};
}

Map biliDashTrack(Map row, Map format, {bool playbackMirrors = false}) {
  final video = format['kind'] == 'video';
  if (format['mimeType'] == null || format['codecs'] == null ||
      format['bitRate'] == null || video && (format['width'] == null || format['height'] == null))
    return biliError('unsupported', 'unsupported');
  final segment = biliMap(row['SegmentBase'] ?? row['segment_base']);
  final initialization = segment['Initialization'] ?? segment['initialization'],
      index = segment['indexRange'] ?? segment['index_range'];
  List<int>? range(dynamic value) {
    if (value is! String || !RegExp(r'^[0-9]{1,16}-[0-9]{1,16}$').hasMatch(value)) return null;
    final pair = value.split('-').map(int.parse).toList();
    return pair.first <= pair.last && pair.last <= 9007199254740991 ? pair : null;
  }
  final init = range(initialization), indexed = range(index);
  if (init == null || indexed == null || init.first != 0 || indexed.first <= init.last)
    return biliError('protocolError', 'plugin');
  final urls = biliPlaybackLocators(row, playbackMirrors: playbackMirrors);
  if (biliFailed(urls)) return urls;
  final locators = biliList(urls['locators']);
  final rate = biliDashFrameRate(format['frameRate']);
  if (format['frameRate'] != null && rate == null) return biliError('unsupported', 'unsupported');
  if (locators.isEmpty) return {...biliError('unsupported', 'unsupported'), '_missingLocator': true};
  Map resource(String locator) => {
    'kind': 'http', 'locator': locator, 'mimeType': format['mimeType'],
    'headers': {'Referer': 'https://www.bilibili.com/', 'User-Agent': 'Mozilla/5.0'},
  };
  return {
    'id': format['id'], 'codecs': format['codecs'], 'bandwidth': format['bitRate'],
    'initializationRange': initialization, 'indexRange': index,
    if (video) ...{'width': format['width'], 'height': format['height'], 'hdrType': null, 'profileId': format['profileId']},
    if (rate != null) 'frameRate': rate,
    if (format['sampleRate'] != null) 'sampleRate': format['sampleRate'],
    if (format['channels'] != null) 'channels': format['channels'],
    'resource': resource(locators.first),
    if (locators.length > 1) 'backupResources': [
      for (var i = 1; i < locators.length; i++) resource(locators[i]),
    ],
  };
}

// Resolve a single combined stream only for automatic, ordinary UGC playback.
// Do not translate MP4 locators, substitute manual choices or infer access
// from an advertised grade. Recheck the actual response and its full duration.
Future<Map> biliAutomaticMp4(Map p, Map session, int limit, int duration) async {
  final signed = await biliSignedQuery({
    'bvid': biliString(p['workId']).substring(6), 'cid': p['assetId'],
    'qn': limit >= 720 ? 64 : 16, 'fnver': 0, 'fnval': 1, 'platform': 'html5',
  }, session);
  if (biliFailed(signed)) return signed;
  final data = await biliRequest('/x/player/wbi/playurl', session, query: signed,
    reportSourceRejection: true);
  if (biliFailed(data)) return data;
  if (data['v_voucher'] != null) return biliError('riskError', 'verification_required');
  final parts = biliList(data['durl']);
  final height = data['quality'] == 64 ? 720 : data['quality'] == 16 ? 360 : 0;
  if (height == 0 || height > limit || data['format'] != 'mp4' ||
      data['video_codecid'] != 7 || data['dash'] != null || parts.length != 1 ||
      data['timelength'] != duration ||
      data['is_drm'] != null && data['is_drm'] != false ||
      data['is_preview'] != null && biliSavingFlag(data['is_preview']) != false)
    return biliError('unsupported', 'unsupported');
  final part = biliMap(parts.single);
  if (part['length'] != duration || part['order'] != 1 ||
      part['size'] is! int || part['size'] <= 0)
    return biliError('protocolError', 'plugin');
  final urls = biliPlaybackLocators(part, mp4: true);
  if (biliFailed(urls)) return urls;
  for (final locator in biliList(urls['locators'])) {
    final expires = biliDashPlaybackDeadline({'locator': locator});
    if (expires == null || expires <= DateTime.now().millisecondsSinceEpoch) continue;
    return {
      'kind': 'http', 'mimeType': 'video/mp4', 'locator': locator,
      'headers': {'Referer': 'https://www.bilibili.com/', 'User-Agent': 'Mozilla/5.0'},
      'workId': p['workId'], 'assetId': p['assetId'], 'durationMs': duration,
      'fallbackFor': p['variantId'], 'fallbackHeight': height,
    };
  }
  return biliError('unsupported', 'unsupported');
}

Future<Map> biliResolveDash(Map p, Map session, {bool forSaving = false}) async {
  final selection = biliMap(p['selection']), variant = p['variantId'];
  final videoId = selection['videoFormatId'], audioId = selection['audioFormatId'];
  final selected = videoId is String ? RegExp(r'^v([1-9][0-9]{0,3})-[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$').firstMatch(videoId) : null;
  if (p['purpose'] != (forSaving ? 'saveInspection' : 'playback') || selection.length != 2 ||
      !selection.containsKey('audioFormatId') || selected == null ||
      p['profileId'] != null && p['profileId'] != 'q${selected[1]}' ||
      audioId != null && (audioId is! String || audioId.length > 128 ||
        !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$').hasMatch(audioId)) ||
      variant is! String || variant.length > 128 ||
      !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$').hasMatch(variant))
    return biliError('queryError', 'query');
  final offers = await biliReadMediaOffers({
    'workId': p['workId'], 'assetId': p['assetId'], 'quality': int.parse(selected[1]!),
  }, session);
  if (biliFailed(offers)) return offers;
  final catalog = biliMap(offers['catalog']), data = biliMap(offers['data']);
  if (catalog['durationMs'] == null || data['is_drm'] == true) return biliError('unsupported', 'unsupported');
  if (audioId == null && (catalog['hasAudio'] != false ||
      biliList(catalog['audioFormats']).isNotEmpty)) return biliError('unsupported', 'unsupported');
  final saving = biliMap(catalog['saving']);
  if (forSaving && (saving['downloadAllowed'] != true ||
      saving['previewExcluded'] != true || catalog['sourcePreview'] == true ||
      catalog['sourceEncrypted'] == true)) return biliError('unsupported', 'unsupported');
  final tracks = <Map>[];
  final playbackMirrors = !forSaving && offers['ordinaryUgc'] == true &&
      saving['previewExcluded'] == true && catalog['sourcePreview'] != true &&
      (data['is_drm'] == null || data['is_drm'] == false) && data['durl'] == null;
  var missingLocator = false;
  for (final kind in ['video', 'audio']) {
    if (kind == 'audio' && audioId == null) continue;
    final formats = biliList(catalog['${kind}Formats']), rows = biliList(offers['${kind}Rows']);
    Map? track;
    for (var i = 0; i < formats.length; i++) {
      final format = biliMap(formats[i]);
      if (format['id'] == (kind == 'video' ? videoId : audioId))
        track = biliDashTrack(biliMap(rows[i]), format, playbackMirrors: playbackMirrors);
    }
    if (track == null) return biliError('unsupported', 'unsupported');
    if (track['_missingLocator'] == true) {
      missingLocator = true;
      continue;
    }
    if (biliFailed(track)) return track;
    tracks.add(track);
  }
  // A granted locator can still redirect outside the granted origins.
  // Only the host can report that every mirror of this track was denied.
  if (missingLocator || p['dashRedirectsExhausted'] == true) {
    final limit = p['automaticMp4MaxHeight'];
    if (forSaving || limit is! int || limit < 360 || audioId == null ||
        offers['ordinaryUgc'] != true || saving['previewExcluded'] != true ||
        data['is_drm'] != null && data['is_drm'] != false ||
        data['durl'] != null || catalog['sourcePreview'] == true)
      return biliError('unsupported', 'unsupported');
    return await biliAutomaticMp4(p, session, limit, catalog['durationMs']);
  }
  final media = {'kind': 'dash', 'variantId': variant, 'durationMs': catalog['durationMs'],
    'video': tracks[0], if (tracks.length == 2) 'audio': tracks[1]
      else 'hasAudio': false};
  // This permits only host inspection. Whole-object clear/timeline verification
  // and controlled publication remain separate host requirements.
  return forSaving ? {'catalog': catalog, 'media': media} : media;
}

Map biliPgcInput(String text) {
  if (text.startsWith('ep') && biliId(text.substring(2)))
    return {'kind': 'work', 'id': 'episode:${text.substring(2)}'};
  if (text.startsWith('ss') && biliId(text.substring(2)))
    return {'kind': 'season', 'id': text.substring(2)};
  return {};
}

String biliCatalogTitle(String value) => value.replaceAll(RegExp(r'<[^>]*>'), '');

Map biliVideoCardStats(Map row) {
  final stat = biliMap(row['stat']);
  return {
    for (final entry in {
      'views': stat['view'] ?? stat['play'] ?? row['play'],
      'replies': stat['reply'] ?? row['comment'],
      'danmaku': stat['danmaku'] ?? row['video_review'],
      'likes': stat['like'],
      'coins': stat['coin'],
      'bookmarks': stat['favorite'],
    }.entries)
      if (entry.value is int && (entry.value as int) >= 0)
        entry.key: entry.value,
  };
}

Map biliVideoSummary(Map row, {bool requireCreator = true, bool firstPartKnown = false}) {
  final bvid = biliString(row['bvid']), aid = biliString(row['aid']);
  final creator = biliCreator({'mid': row['mid'], 'name': row['author'], 'face': row['upic']});
  if (!biliBvid(bvid) || !biliId(aid) || requireCreator && creator.isEmpty ||
      row['title'] is! String || biliString(row['title']).length > 4096)
    return biliError('protocolError', 'plugin');
  final cover = biliImage({'url': row['pic']}, summary: true);
  final cid = biliString(row['cid']);
  final seconds = row['duration'];
  final dimensions = biliMap(row['dimension']);
  final width = dimensions['width'], height = dimensions['height'];
  return {
    'id': 'video:$bvid', 'type': 'video', 'title': biliCatalogTitle(row['title']),
    if (creator.isNotEmpty) 'creator': creator,
    'pageUrl': 'https://www.bilibili.com/video/$bvid/',
    'postedAt': biliPublished(row['pubdate'] ?? row['created']),
    'stats': biliVideoCardStats(row),
    if (firstPartKnown && biliId(cid)) 'initialPlaybackAssetId': cid,
    'assets': [if (cover.isNotEmpty) {
      'id': 'cover_$bvid', 'kind': 'http', 'mediaKind': 'video',
      'thumbnailUrl': cover['thumbnailUrl'],
      if (seconds is int && seconds > 0 && seconds <= 86400)
        'durationMs': seconds * 1000,
      if (width is int && height is int && width > 0 && height > 0 &&
          width <= 32768 && height <= 32768 &&
          (dimensions['rotate'] == null || dimensions['rotate'] == 0)) ...{
        'width': width, 'height': height,
      },
    }],
    'mediaComplete': false,
    'extensions': {'bilibili': {'kind': 'ugc', 'bvid': bvid, 'aid': aid}},
  };
}

List<String> biliBlockedKeywords(dynamic raw) {
  final out = <String>[];
  if (raw is List) {
    for (final v in raw) {
      final text = biliString(v).trim().toLowerCase();
      if (text.isNotEmpty) out.add(text);
    }
  } else if (raw is String && raw.trim().isNotEmpty) {
    for (final v in raw.split(RegExp(r'[,，\n]'))) {
      final text = v.trim().toLowerCase();
      if (text.isNotEmpty) out.add(text);
    }
  }
  return out;
}

bool biliTitleBlocked(String title, List<String> keywords) {
  if (keywords.isEmpty || title.isEmpty) return false;
  final lower = title.toLowerCase();
  for (final k in keywords) {
    if (lower.contains(k)) return true;
  }
  return false;
}

Future<Map> biliRecommendations(Map p, Map session) async {
  final page = biliMap(p['cursor'])['freshIndex'] ?? 0;
  if (page is! int || page < 0 || page > 1000)
    return biliError('queryError', 'query');
  const size = 20;
  final query = await biliSignedQuery({
    'plat': 1,
    'feed_version': 'V1',
    'ps': size,
    'fresh_idx': page,
    'fresh_type': page == 0 ? 0 : 4,
    'x_num': 3,
    'y_num': 4,
    'pc_wx_install': 0,
    'pc_wx_gm_install': 0,
  }, session);
  if (biliFailed(query)) return query;
  final result = await biliRequest('/x/web-interface/wbi/index/top/feed/rcmd',
    session, query: query);
  if (biliFailed(result)) return result;
  final rows = result['item'];
  if (rows is! List || rows.length > size)
    return biliError('protocolError', 'plugin');
  final cfg = biliMap(session['_config']);
  final hideAdCards = cfg['hideAdCards'] != false;
  final minDuration = cfg['rcmdMinDuration'] is num
      ? (cfg['rcmdMinDuration'] as num).toInt()
      : int.tryParse('${cfg['rcmdMinDuration'] ?? 0}') ?? 0;
  final minViews = int.tryParse('${cfg['rcmdMinViews'] ?? 0}') ?? 0;
  final blocked = biliBlockedKeywords(cfg['rcmdBlockedKeywords']);
  final items = <Map>[], seen = <String>{};
  for (final value in rows) {
    final row = biliMap(value);
    if (row['goto'] != 'av') continue;
    if (hideAdCards &&
        (row['is_ad'] == true || row['business_info'] != null)) {
      continue;
    }
    if (minDuration > 0 &&
        row['duration'] is num &&
        (row['duration'] as num) < minDuration) {
      continue;
    }
    final statViews = biliMap(row['stat'])['view'];
    if (minViews > 0 && statViews is num && statViews < minViews) {
      continue;
    }
    if (biliTitleBlocked(biliString(row['title']), blocked)) continue;
    final owner = biliMap(row['owner']);
    final item = biliVideoSummary({
      ...row,
      'aid': row['id'],
      'mid': owner['mid'],
      'author': owner['name'],
      'upic': owner['face'],
    }, firstPartKnown: true);
    if (biliFailed(item)) continue;
    if (seen.add(biliString(item['id']))) items.add(item);
  }
  return {
    'items': items,
    'cursor': rows.isNotEmpty && page < 1000 ? {'freshIndex': page + 1} : null,
  };
}

Map biliPopularRowSummary(Map row) {
  final owner = biliMap(row['owner']);
  return biliVideoSummary({
    ...row,
    'aid': row['aid'] ?? row['id'],
    'mid': owner['mid'] ?? row['mid'],
    'author': owner['name'] ?? row['author'],
    'upic': owner['face'] ?? row['upic'],
  }, requireCreator: false, firstPartKnown: true);
}

const biliPartitionOptions = [
  {'value': '0', 'rankId': 0, 'label': '全站', 'labelKey': 'partAll'},
  {'value': '1', 'rankId': 1005, 'label': '动画', 'labelKey': 'partAnime'},
  {'value': '3', 'rankId': 1003, 'label': '音乐', 'labelKey': 'partMusic'},
  {'value': '129', 'rankId': 1004, 'label': '舞蹈', 'labelKey': 'partDance'},
  {'value': '4', 'rankId': 1008, 'label': '游戏', 'labelKey': 'partGame'},
  {'value': '36', 'rankId': 1010, 'label': '知识', 'labelKey': 'partKnowledge'},
  {'value': '188', 'rankId': 1012, 'label': '科技', 'labelKey': 'partTech'},
  {'value': '234', 'rankId': 1018, 'label': '运动', 'labelKey': 'partSports'},
  {'value': '1013', 'rankId': 1013, 'label': '汽车', 'labelKey': 'partCars'},
  {'value': '211', 'rankId': 1020, 'label': '美食', 'labelKey': 'partFood'},
  {'value': '1024', 'rankId': 1024, 'label': '动物', 'labelKey': 'partAnimals'},
  {'value': '119', 'rankId': 1007, 'label': '鬼畜', 'labelKey': 'partKichiku'},
  {'value': '1014', 'rankId': 1014, 'label': '时尚', 'labelKey': 'partFashion'},
  {'value': '5', 'rankId': 1002, 'label': '娱乐', 'labelKey': 'partEnt'},
  {'value': '181', 'rankId': 1001, 'label': '影视', 'labelKey': 'partCinephile'},
];

Future<Map> biliRankedVideos(int rid, Map session) async {
  final data = await biliRequest(
    '/x/web-interface/ranking/v2',
    session,
    query: {'rid': rid, 'type': 'all'},
  );
  if (biliFailed(data)) return data;
  final rows = data['list'];
  if (rows is! List) return biliError('protocolError', 'plugin');
  final items = <Map>[], seen = <String>{};
  for (final raw in rows.take(100)) {
    final item = biliPopularRowSummary(biliMap(raw));
    if (!biliFailed(item) && seen.add(biliString(item['id']))) items.add(item);
  }
  return {'items': items, 'cursor': null};
}

Future<Map> biliPopularFeed(Map p, Map session) async {
  final kind = biliString(
    biliMap(p['filters'])['popularKind'] ?? p['popularKind'] ?? 'all',
  );
  if (!['all', 'weekly', 'precious', 'ranking'].contains(kind)) {
    return biliError('queryError', 'query');
  }
  if (kind == 'ranking') {
    if (p['cursor'] != null) return {'items': [], 'cursor': null};
    return await biliRankedVideos(0, session);
  }
  if (kind == 'weekly') {
    var number = biliMap(p['cursor'])['number'];
    if (number == null) {
      final listData = await biliRequest(
        '/x/web-interface/popular/series/list',
        session,
      );
      if (biliFailed(listData)) return listData;
      final series = biliList(listData['list']);
      if (series.isEmpty) return {'items': [], 'cursor': null};
      number = biliMap(series.first)['number'];
    }
    if (number is! int || number < 1 || number > 10000) {
      return biliError('queryError', 'query');
    }
    final one = await biliRequest(
      '/x/web-interface/popular/series/one',
      session,
      query: {'number': number},
    );
    if (biliFailed(one)) return one;
    final rows = one['list'];
    if (rows is! List) return biliError('protocolError', 'plugin');
    final items = <Map>[], seen = <String>{};
    for (final raw in rows.take(100)) {
      final item = biliPopularRowSummary(biliMap(raw));
      if (!biliFailed(item) && seen.add(biliString(item['id']))) items.add(item);
    }
    return {
      'items': items,
      'cursor': number > 1 ? {'number': number - 1} : null,
    };
  }
  if (kind == 'precious') {
    final page = biliMap(p['cursor'])['page'] ?? 1;
    if (page is! int || page < 1 || page > 20) {
      return biliError('queryError', 'query');
    }
    final data = await biliRequest(
      '/x/web-interface/popular/precious',
      session,
      query: {'page_size': 20, 'page': page},
    );
    if (biliFailed(data)) return data;
    final rows = data['list'];
    if (rows is! List) return biliError('protocolError', 'plugin');
    final items = <Map>[], seen = <String>{};
    for (final raw in rows.take(100)) {
      final item = biliPopularRowSummary(biliMap(raw));
      if (!biliFailed(item) && seen.add(biliString(item['id']))) items.add(item);
    }
    return {
      'items': items,
      'cursor': items.length >= 20 && page < 5 ? {'page': page + 1} : null,
    };
  }
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (page is! int || page < 1 || page > 50) {
    return biliError('queryError', 'query');
  }
  final data = await biliRequest(
    '/x/web-interface/popular',
    session,
    query: {'pn': page, 'ps': 20},
  );
  if (biliFailed(data)) return data;
  final rows = data['list'];
  if (rows is! List) return biliError('protocolError', 'plugin');
  final items = <Map>[], seen = <String>{};
  for (final raw in rows.take(50)) {
    final item = biliPopularRowSummary(biliMap(raw));
    if (!biliFailed(item) && seen.add(biliString(item['id']))) items.add(item);
  }
  final noMore = data['no_more'] == true;
  return {
    'items': items,
    'cursor': !noMore && items.isNotEmpty && page < 50
        ? {'page': page + 1}
        : null,
  };
}

Future<Map> biliPartitionFeed(Map p, Map session) async {
  final saved = biliString(biliMap(p['filters'])['rid'] ?? p['rid'] ?? '0');
  // The former Life bucket has no equivalent on the current ranking page.
  final selected = saved == '160' ? '0' : saved;
  var rankId = -1;
  for (final category in biliPartitionOptions) {
    if (category['value'] == selected ||
        biliString(category['rankId']) == selected) {
      rankId = category['rankId'] as int;
      break;
    }
  }
  if (rankId < 0) return biliError('queryError', 'query');
  if (p['cursor'] != null) return {'items': [], 'cursor': null};
  return await biliRankedVideos(rankId, session);
}

Future<Map> biliBangumiIndex(Map p, Map session) async {
  final seasonType = biliString(
    biliMap(p['filters'])['seasonType'] ?? p['seasonType'] ?? '1',
  );
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (!['1', '2', '3', '4', '5'].contains(seasonType) ||
      page is! int ||
      page < 1 ||
      page > 50) {
    return biliError('queryError', 'query');
  }
  final response = await biliRequest(
    '/pgc/season/index/result',
    session,
    query: {
      'season_type': seasonType,
      'type': 1,
      'page': page,
      'pagesize': 20,
      'order': 2,
      'sort': 0,
      'st': seasonType,
    },
    raw: true,
  );
  if (biliFailed(response)) return response;
  final data = biliMap(response['data'] ?? response['result']);
  final rows = data['list'];
  if (rows is! List) return biliError('protocolError', 'plugin');
  final records = <Map>[], seen = <String>{};
  for (final raw in rows.take(50)) {
    final row = biliMap(raw);
    final seasonId = biliString(row['season_id']);
    final title = biliCatalogTitle(biliString(row['title']));
    if (!biliId(seasonId) || title.isEmpty || !seen.add(seasonId)) continue;
    final cover = biliImage({'url': row['cover']}, summary: true);
    final subtitleParts = [
      biliString(row['index_show']),
      biliString(row['score']),
      biliString(row['order']),
    ].where((s) => s.trim().isNotEmpty).toList();
    records.add({
      'id': 'season:$seasonId',
      'kind': 'orderedCollection',
      'title': title,
      if (subtitleParts.isNotEmpty) 'subtitle': subtitleParts.join(' · '),
      'browseOperation': 'pgcSeason',
      'url': 'https://www.bilibili.com/bangumi/play/ss$seasonId',
      if (cover.isNotEmpty) 'preview': cover,
    });
  }
  final hasNext = data['has_next'] == 1 || data['has_next'] == true;
  return {
    'records': records,
    'cursor': hasNext && records.isNotEmpty && page < 50
        ? {'page': page + 1}
        : null,
  };
}

Future<Map> biliSiteHistory(Map p, Map session) async {
  if (biliString(biliMap(session['cookies'])['SESSDATA']).isEmpty) {
    return {
      'items': [],
      'cursor': null,
      'warning': pluginTextFallback('loginRequired'),
      'warningKey': 'loginRequired',
    };
  }
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final cursor = biliMap(p['cursor']);
  final max = cursor['max'] ?? 0;
  final viewAt = cursor['view_at'] ?? 0;
  final business = biliString(cursor['business']);
  if (max is! int || max < 0 || viewAt is! int || viewAt < 0) {
    return biliError('queryError', 'query');
  }
  final data = await biliRequest(
    '/x/web-interface/history/cursor',
    session,
    query: {
      'max': max,
      'view_at': viewAt,
      'ps': 20,
      if (business.isNotEmpty) 'business': business,
    },
  );
  if (biliFailed(data)) return data;
  final rows = data['list'];
  if (rows is! List) return biliError('protocolError', 'plugin');
  final items = <Map>[], records = <Map>[], seen = <String>{};
  for (final raw in rows.take(50)) {
    final row = biliMap(raw);
    final history = biliMap(row['history']);
    final itemBiz = biliString(history['business']);
    final bvid = biliString(history['bvid']);
    final oid = biliString(history['oid']);
    final epid = biliString(history['epid']);
    final cid = biliString(history['cid']);
    if (itemBiz == 'archive' && biliBvid(bvid) && biliId(oid)) {
      final item = biliVideoSummary({
        'bvid': bvid,
        'aid': oid,
        if (biliId(cid)) 'cid': cid,
        'title': row['title'],
        'pic': row['cover'],
        'duration': row['duration'],
        'pubdate': row['view_at'],
        'mid': row['author_mid'],
        'author': row['author_name'],
        'upic': row['author_face'],
      }, requireCreator: false, firstPartKnown: biliId(cid));
      if (!biliFailed(item) && seen.add(biliString(item['id']))) {
        items.add(item);
      }
    } else if (itemBiz == 'pgc' && biliId(epid)) {
      final workId = 'episode:$epid';
      if (!seen.add(workId)) continue;
      final cover = biliImage({'url': row['cover']}, summary: true);
      final title = biliCatalogTitle(biliString(row['title']));
      if (title.isEmpty) continue;
      items.add({
        'id': workId,
        'type': 'video',
        'title': title,
        'pageUrl': 'https://www.bilibili.com/bangumi/play/ep$epid',
        'postedAt': biliPublished(row['view_at']),
        'assets': [
          if (cover.isNotEmpty) {
            'id': 'cover_ep_$epid',
            'kind': 'http',
            'mediaKind': 'video',
            'thumbnailUrl': cover['thumbnailUrl'],
            if (row['duration'] is int && row['duration'] > 0)
              'durationMs': row['duration'] * 1000,
          },
        ],
        'mediaComplete': false,
        'extensions': {
          'bilibili': {'kind': 'pgc', 'episodeId': epid},
        },
      });
    } else {
      final title = biliCatalogTitle(biliString(row['title']));
      final uri = biliString(row['uri']);
      if (title.isNotEmpty) {
        records.add({
          'id': 'history:$itemBiz:${oid.isNotEmpty ? oid : title.hashCode}',
          'title': title,
          if (biliString(row['author_name']).isNotEmpty)
            'subtitle': biliString(row['author_name']),
          if (uri.startsWith('https://')) 'url': uri,
        });
      }
    }
  }
  final nextCursor = biliMap(data['cursor']);
  final nextMax = nextCursor['max'];
  final nextViewAt = nextCursor['view_at'];
  final nextBiz = biliString(nextCursor['business']);
  final moved = nextMax is int &&
      nextViewAt is int &&
      nextMax > 0 &&
      nextViewAt > 0 &&
      (nextMax != max || nextViewAt != viewAt);
  return {
    'items': items,
    if (records.isNotEmpty) 'records': records,
    'cursor': rows.isNotEmpty && moved
        ? {
            'max': nextMax,
            'view_at': nextViewAt,
            if (nextBiz.isNotEmpty) 'business': nextBiz,
          }
        : null,
  };
}

Future<Map> biliBangumiFollow(Map p, Map session) async {
  if (biliString(biliMap(session['cookies'])['SESSDATA']).isEmpty) {
    return {
      'records': [],
      'cursor': null,
      'warning': pluginTextFallback('loginRequired'),
      'warningKey': 'loginRequired',
    };
  }
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final followType = biliString(
    biliMap(p['filters'])['followType'] ?? p['followType'] ?? '1',
  );
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (!['1', '2'].contains(followType) ||
      page is! int ||
      page < 1 ||
      page > 50) {
    return biliError('queryError', 'query');
  }
  final data = await biliRequest(
    '/x/space/bangumi/follow/list',
    session,
    query: {
      'vmid': account['id'],
      'type': followType,
      'pn': page,
      'ps': 20,
    },
  );
  if (biliFailed(data)) return data;
  final rows = data['list'] ?? [];
  if (rows is! List) return biliError('protocolError', 'plugin');
  final records = <Map>[], seen = <String>{};
  for (final raw in rows.take(50)) {
    final row = biliMap(raw);
    final seasonId = biliString(row['season_id']);
    final title = biliCatalogTitle(biliString(row['title']));
    if (!biliId(seasonId) || title.isEmpty || !seen.add(seasonId)) continue;
    final cover = biliImage({'url': row['cover']}, summary: true);
    final newEp = biliMap(row['new_ep']);
    final subtitleParts = [
      biliString(row['progress']),
      biliString(newEp['index_show']),
    ].where((s) => s.trim().isNotEmpty).toList();
    records.add({
      'id': 'season:$seasonId',
      'kind': 'orderedCollection',
      'title': title,
      if (subtitleParts.isNotEmpty) 'subtitle': subtitleParts.join(' · '),
      'browseOperation': 'pgcSeason',
      'url': 'https://www.bilibili.com/bangumi/play/ss$seasonId',
      if (cover.isNotEmpty) 'preview': cover,
    });
  }
  final total = data['total'];
  final hasMore = total is int
      ? page * 20 < total && records.isNotEmpty && page < 50
      : records.length >= 20 && page < 50;
  return {
    'records': records,
    'cursor': hasMore ? {'page': page + 1} : null,
  };
}

Future<Map> biliAuthorVideos(Map p, Map session) async {
  final id = biliString(p['id']);
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (!biliId(id) || page is! int || page < 1 || page > 1000)
    return biliError('queryError', 'query');
  final query = await biliSignedQuery({
    'mid': id, 'pn': page, 'ps': 30, 'order': 'pubdate',
    'platform': 'web', 'web_location': 333.1387,
  }, session);
  if (biliFailed(query)) return query;
  final data = await biliRequest('/x/space/wbi/arc/search', session,
    query: query, referer: 'https://space.bilibili.com/$id');
  if (biliFailed(data)) return data;
  if (data['v_voucher'] != null) return biliError('riskError', 'verification_required');
  final metadata = biliMap(data['page']), rows = biliMap(data['list'])['vlist'];
  final count = metadata['count'];
  if (rows is! List || rows.length > 30 ||
      count is! int || count < 0 || count > 9007199254740991 ||
      metadata['pn'] != null && metadata['pn'] != page ||
      metadata['ps'] != null && metadata['ps'] != 30)
    return biliError('protocolError', 'plugin');
  final items = <Map>[], seen = <String>{};
  for (final raw in rows) {
    final row = biliMap(raw);
    // The WBI author catalogue can include cooperative submissions whose
    // primary uploader differs. Keep that returned uploader; never relabel it.
    if (biliString(row['mid']) != id &&
        !(row['is_union_video'] is int && row['is_union_video'] == 1))
      return biliError('protocolError', 'plugin');
    final work = biliVideoSummary(row);
    if (biliFailed(work)) return work;
    if (!seen.add(work['id'])) return biliError('protocolError', 'plugin');
    items.add(work);
  }
  final more = page * 30 < count;
  final limited = items.isEmpty && count > 0 || page == 1000 && more;
  return {
    'items': items,
    'cursor': items.isNotEmpty && more && page < 1000 ? {'page': page + 1} : null,
    if (limited) ...{
      'warning': pluginTextFallback('authorVideosLimited'), 'warningKey': 'authorVideosLimited',
    },
  };
}

Map biliDynamicVideo(Map value) {
  final id = biliString(value['id_str']);
  final modules = biliMap(value['modules']);
  final dynamic = biliMap(modules['module_dynamic']);
  final major = biliMap(dynamic['major']);
  final publisher = biliMap(modules['module_author']);
  final body = biliString(biliMap(dynamic['desc'])['text']);
  if (!biliId(id) || body.length > 65536) return {};
  Map work;
  if (value['type'] == 'DYNAMIC_TYPE_AV' && major['type'] == 'MAJOR_TYPE_ARCHIVE') {
    final video = biliMap(major['archive']);
    work = biliVideoSummary({
      'bvid': video['bvid'], 'aid': video['aid'], 'title': video['title'],
      'pic': video['cover'], 'mid': publisher['mid'], 'author': publisher['name'],
      'upic': publisher['face'],
    });
    if (biliFailed(work)) return {};
  } else if (value['type'] == 'DYNAMIC_TYPE_PGC' && major['type'] == 'MAJOR_TYPE_PGC') {
    final video = biliMap(major['pgc']);
    final episodeId = biliString(video['epid']), seasonId = biliString(video['season_id']);
    final title = biliString(video['title'] ?? 'ep$episodeId');
    if (!biliId(episodeId) || title.length > 4096) return {};
    final cover = biliImage({'url': video['cover']}, summary: true);
    work = {
      'id': 'episode:$episodeId', 'type': 'video', 'title': title,
      'pageUrl': 'https://www.bilibili.com/bangumi/play/ep$episodeId',
      'assets': [if (cover.isNotEmpty) {
        'id': 'cover_ep_$episodeId', 'kind': 'http', 'mediaKind': 'video',
        'thumbnailUrl': cover['thumbnailUrl'],
      }],
      'mediaComplete': false,
      'extensions': {'bilibili': {
        'kind': 'pgc', 'episodeId': episodeId,
        if (biliId(seasonId)) 'seasonId': seasonId,
      }},
    };
  } else {
    return {};
  }
  final context = biliMap(biliMap(work['extensions'])['bilibili']);
  final dynamicPostedAt = biliPublished(publisher['pub_ts']);
  work.remove('postedAt');
  return {
    ...work,
    'description': body, 'descriptionHtml': biliHtml(body).replaceAll('\n', '<br>'),
    'extensions': {'bilibili': {
      ...context, 'dynamicId': id,
      if (dynamicPostedAt.isNotEmpty) 'dynamicPostedAt': dynamicPostedAt,
      if (biliCreator(publisher).isNotEmpty) 'dynamicPublisher': biliCreator(publisher),
    }},
  };
}

Future<Map> biliWorkSearch(String input, Map p, Map session) async {
  final filters = biliMap(p['filters']);
  final type = filters['mediaType'] ?? p['mediaType'] ?? 'video';
  final order = biliString(filters['searchOrder'] ?? p['searchOrder'] ?? 'totalrank');
  final duration = biliString(filters['searchDuration'] ?? p['searchDuration'] ?? '0');
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (!['video', 'media_bangumi', 'media_ft'].contains(type) ||
      !['totalrank', 'click', 'pubdate', 'dm', 'stow'].contains(order) ||
      !['0', '1', '2', '3', '4'].contains(duration) ||
      page is! int || page < 1 || page > 1000)
    return biliError('queryError', 'query');
  final query = await biliSignedQuery({
    'search_type': type, 'keyword': input, 'page': page, 'page_size': 20,
    'platform': 'pc', 'web_location': 1430654,
    if (type == 'video' && order != 'totalrank') 'order': order,
    if (type == 'video' && duration != '0') 'duration': int.parse(duration),
  }, session);
  if (biliFailed(query)) return query;
  final data = await biliRequest(
    '/x/web-interface/wbi/search/type', session,
    query: query, referer: 'https://search.bilibili.com/',
  );
  if (biliFailed(data)) return data;
  if (data['v_voucher'] != null)
    return biliError('riskError', 'verification_required');
  final pages = data['numPages'];
  if (data['result'] is! List || biliList(data['result']).length > 100 ||
      pages is! int || pages < 0 || pages > 9007199254740991 ||
      data['page'] != null && data['page'] != page)
    return biliError('protocolError', 'plugin');
  final items = <Map>[], records = <Map>[];
  final ids = <String>{};
  for (final raw in biliList(data['result'])) {
    final row = biliMap(raw);
    if (row['type'] != type) return biliError('protocolError', 'plugin');
    if (type == 'video') {
      final work = biliVideoSummary(row);
      if (biliFailed(work)) return work;
      if (!ids.add(work['id'])) return biliError('protocolError', 'plugin');
      items.add(work);
    } else {
      final id = biliString(row['season_id']);
      if (!biliId(id) || !ids.add(id) || row['title'] is! String ||
          biliString(row['title']).length > 4096)
        return biliError('protocolError', 'plugin');
      final cover = biliImage({'url': row['cover']}, summary: true);
      records.add({
        'id': 'season:$id', 'kind': 'orderedCollection', 'title': biliCatalogTitle(row['title']),
        'browseOperation': 'pgcSeason',
        'url': 'https://www.bilibili.com/bangumi/play/ss$id',
        if (cover.isNotEmpty) 'preview': cover,
      });
    }
  }
  return {
    'items': items, 'records': records,
    'cursor': page < pages && page < 1000 ? {'page': page + 1} : null,
    if (page == 1000 && pages > page) ...{
      'warning': pluginTextFallback('searchLimited'), 'warningKey': 'searchLimited',
    },
  };
}

Future<Map> biliPgcSeasonData(Map query, Map session) async {
  final response = await biliRequest(
    '/pgc/view/web/season',
    session,
    query: query,
    raw: true,
  );
  if (biliFailed(response)) return response;
  if (response['code'] == -101) return biliError('authError', 'auth');
  if (response['result'] is! Map) return biliError('protocolError', 'plugin');
  return biliMap(response['result']);
}

Future<Map> biliEpisodeWork(String episodeId, Map session) async {
  if (!biliId(episodeId)) return biliError('queryError', 'query');
  final season = await biliPgcSeasonData({'ep_id': episodeId}, session);
  if (biliFailed(season)) return season;
  final seasonId = biliString(season['season_id']);
  if (!biliId(seasonId)) return biliError('protocolError', 'plugin');
  final directory = biliPgcDirectory(season);
  if (biliFailed(directory)) return directory;
  final matches = <Map>[];
  for (final group in [{'episodes': directory['episodes']}, ...directory['sections']]) {
    for (final raw in biliList(group['episodes'])) {
      final episode = biliMap(raw);
      if (biliPgcEpisodeId(episode) == episodeId) {
        matches.add({'episode': episode, 'sectionId': group['id']});
      }
    }
  }
  if (matches.length != 1) return biliError('protocolError', 'plugin');
  final episode = biliMap(matches.single['episode']);
  if (biliPgcMissingMedia(episode)) return biliError('pgcMediaUnknown', 'content');
  final work = biliEpisodeMetadata(season, episode, episodeId);
  if (biliFailed(work)) return work;
  final sectionId = biliString(matches.single['sectionId']);
  return {
    ...work,
    'episodeDirectory': {
      'id': 'season:$seasonId',
      if (sectionId.isNotEmpty) 'sectionId': sectionId,
    },
  };
}

Map biliPgcDirectory(Map season) {
  if (season['episodes'] != null && season['episodes'] is! List ||
      season['section'] != null && season['section'] is! List ||
      biliList(season['episodes']).length > 1000 || biliList(season['section']).length > 100)
    return biliError('protocolError', 'plugin');
  final sections = <Map>[], ids = <String>{};
  var total = biliList(season['episodes']).length;
  for (final raw in biliList(season['section'])) {
    final section = biliMap(raw), id = biliString(biliMap(raw)['id']);
    if (!biliId(id) || !ids.add(id) ||
        section['title'] != null && section['title'] is! String ||
        biliString(section['title']).length > 4096 ||
        section['episodes'] != null && section['episodes'] is! List ||
        biliList(section['episodes']).length > 1000)
      return biliError('protocolError', 'plugin');
    total += biliList(section['episodes']).length;
    if (total > 10000) return biliError('protocolError', 'plugin');
    sections.add(section);
  }
  return {'episodes': biliList(season['episodes']), 'sections': sections};
}

String biliPgcEpisodeId(Map episode) {
  final id = biliString(episode['id']);
  return biliId(id) && (episode['ep_id'] == null || biliString(episode['ep_id']) == id) ? id : '';
}

bool biliPgcMissingMedia(Map episode) =>
    ['', '0'].contains(biliString(episode['aid'])) ||
    ['', '0'].contains(biliString(episode['cid']));

Map biliPgcCatalogEntry(Map season, Map episode, String container) {
  final id = biliString(episode['id']);
  if (!biliId(id)) return biliError('protocolError', 'plugin');
  if (biliString(episode['ep_id']) == '0') {
    final aid = biliString(episode['aid']);
    return {
      'id': '$container:item:$id', 'kind': 'orderedEntry', 'contentType': 'text',
      'title': biliString(episode['title']), 'text': biliString(episode['long_title']),
      if (biliId(aid)) 'url': 'https://www.bilibili.com/video/av$aid/',
      'notice': pluginTextFallback('pgcExternalItem'), 'noticeKey': 'pgcExternalItem',
      'availability': {'status': 'unsupported', 'reason': 'notEpisode'},
    };
  }
  final episodeId = biliPgcEpisodeId(episode);
  if (episodeId.isEmpty) return biliError('protocolError', 'plugin');
  if (biliPgcMissingMedia(episode))
    return {
      'id': '$container:episode:$episodeId', 'kind': 'orderedEntry', 'contentType': 'text',
      'title': biliString(episode['title']), 'text': biliString(episode['long_title']),
      'url': 'https://www.bilibili.com/bangumi/play/ep$episodeId',
      'notice': pluginTextFallback('pgcMediaUnknown'), 'noticeKey': 'pgcMediaUnknown',
      'availability': {'status': 'unknown', 'reason': 'missingMediaIdentity'},
      if (episode['status'] != null) 'rawCatalogStatus': episode['status'],
    };
  final work = biliEpisodeMetadata(season, episode, episodeId);
  return biliFailed(work) ? work : {
    'id': '$container:episode:$episodeId', 'kind': 'orderedEntry', 'contentType': 'work', 'work': work,
  };
}

Map biliEpisodeMetadata(Map season, Map episode, String episodeId) {
  final seasonId = biliString(season['season_id']);
  final aid = biliString(episode['aid']), cid = biliString(episode['cid']);
  final bvid = biliString(episode['bvid']);
  if (!biliId(aid) || !biliId(cid) || bvid.isNotEmpty && !biliBvid(bvid))
    return biliError('protocolError', 'plugin');
  final title = [season['title'], episode['title'], episode['long_title']]
      .map((value) => biliString(value))
      .where((value) => value.isNotEmpty)
      .join(' · ');
  final body = biliString(season['evaluate']);
  final cover = biliUrl(episode['cover'] ?? season['cover']);
  final duration = episode['duration'];
  final savingDuration = biliDurationObservation(duration, 'milliseconds', 'selectedAsset');
  return {
    'id': 'episode:$episodeId',
    'type': 'video',
    'title': title,
    'description': body,
    'descriptionHtml': biliHtml(body).replaceAll('\n', '<br>'),
    'pageUrl': 'https://www.bilibili.com/bangumi/play/ep$episodeId',
    'assets': [
      {
        'id': cid,
        'kind': 'http',
        'mediaKind': 'video',
        'formatCatalog': true,
        'danmaku': true,
        'title': biliString(episode['long_title'] ?? episode['title']),
        if (cover.isNotEmpty) 'thumbnailUrl': cover,
        if (duration is num && duration > 0 && duration.isFinite)
          'durationMs': duration,
        if (savingDuration != null) 'extensions': {'bilibili': {'savingDuration': savingDuration}},
      },
    ],
    'mediaComplete': true,
    'pageCount': 1,
    'extensions': {
      'bilibili': {
        'kind': 'pgc',
        'seasonId': seasonId,
        'episodeId': episodeId,
        'aid': aid,
        if (bvid.isNotEmpty) 'bvid': bvid,
        if (season['rights'] is Map) 'seasonRights': season['rights'],
        if (episode['rights'] is Map) 'episodeRights': episode['rights'],
        if (episode['status'] != null) 'catalogStatus': episode['status'],
      },
    },
  };
}

Future<Map> biliSeasonPage(Map p, Map session) async {
  final reference = biliString(p['id']);
  if (!reference.startsWith('season:') || p['cursor'] != null)
    return biliError('queryError', 'query');
  final id = reference.substring(7);
  final sectionId = biliString(p['sectionId']);
  if (!biliId(id) || p['sectionId'] != null && !biliId(sectionId))
    return biliError('queryError', 'query');
  final season = await biliPgcSeasonData({'season_id': id}, session);
  if (biliFailed(season)) return season;
  if (biliString(season['season_id']) != id ||
      season['seasons'] != null && season['seasons'] is! List ||
      biliList(season['seasons']).length > 500)
    return biliError('protocolError', 'plugin');
  final directory = biliPgcDirectory(season);
  if (biliFailed(directory)) return directory;
  Map selected = season;
  if (sectionId.isNotEmpty) {
    final matches = directory['sections'].where((s) => biliString(s['id']) == sectionId).toList();
    if (matches.length != 1) return biliError('protocolError', 'plugin');
    selected = matches.single;
  }
  final container = sectionId.isEmpty ? reference : '$reference:section:$sectionId';
  final records = <Map>[
    {
      'id': container,
      'kind': 'orderedHeader',
      'title': biliString(selected['title']),
      if (sectionId.isEmpty) 'description': biliString(season['evaluate']),
      if (sectionId.isEmpty) 'actions': [biliSeasonFollowAction()],
      'url': 'https://www.bilibili.com/bangumi/play/ss$id',
      if (selected['episodes'] is! List) ...{
        'notice': pluginTextFallback('pgcEpisodesUnknown'), 'noticeKey': 'pgcEpisodesUnknown',
      },
    },
  ];
  final episodeIds = <String>[];
  for (final raw in biliList(selected['episodes'])) {
    final episode = biliMap(raw), episodeId = biliString(biliMap(raw)['id']);
    if (!biliId(episodeId) || episodeIds.contains(episodeId))
      return biliError('protocolError', 'plugin');
    final entry = biliPgcCatalogEntry(season, episode, container);
    if (biliFailed(entry)) return entry;
    episodeIds.add(episodeId);
    records.add(entry);
  }
  if (sectionId.isNotEmpty) return {'records': records, 'cursor': null};
  for (final section in directory['sections']) {
    final otherId = biliString(section['id']);
    records.add({
      'id': '$reference:section:$otherId', 'kind': 'orderedCollection',
      'collectionId': reference, 'parameters': {'sectionId': otherId},
      'title': biliString(section['title'] ?? otherId), 'browseOperation': 'pgcSeason',
    });
  }
  final seasonIds = <String>[];
  for (final raw in biliList(season['seasons'])) {
    final other = biliMap(raw), otherId = biliString(biliMap(raw)['season_id']);
    if (!biliId(otherId) || seasonIds.contains(otherId))
      return biliError('protocolError', 'plugin');
    seasonIds.add(otherId);
    if (otherId == id) continue;
    records.add({
      'id': 'season:$otherId',
      'kind': 'orderedCollection',
      'title': biliString(other['season_title'] ?? other['title'] ?? otherId),
      'browseOperation': 'pgcSeason',
    });
  }
  return {'records': records, 'cursor': null};
}

Future<Map> biliUgcView(String bvid, Map session) async {
  if (!biliBvid(bvid)) return biliError('queryError', 'query');
  final data = await biliRequest(
    '/x/web-interface/view',
    session,
    query: {'bvid': bvid},
  );
  if (biliFailed(data)) return data;
  // A redirected BV may identify a PGC episode, with different access rules.
  if (biliString(data['redirect_url']).isNotEmpty)
    return biliError('unsupported', 'unsupported');
  if (data['bvid'] != bvid || !biliId(biliString(data['aid'])))
    return biliError('protocolError', 'plugin');
  return data;
}

Future<Map> biliUgcCollection(Map p, Map session) async {
  final reference = biliString(p['id']);
  final match = RegExp(r'^ugc:([1-9][0-9]{0,24}):(BV[0-9A-Za-z]{10})$').firstMatch(reference);
  final sectionId = biliString(p['sectionId']);
  if (match == null || p['cursor'] != null ||
      p['sectionId'] != null && !biliId(sectionId))
    return biliError('queryError', 'query');
  final id = match.group(1)!, bvid = match.group(2)!;
  final data = await biliUgcView(bvid, session);
  if (biliFailed(data)) return data;
  final collection = biliMap(data['ugc_season']);
  if (biliString(collection['id']) != id ||
      data['season_id'] != null && biliString(data['season_id']) != id ||
      biliString(collection['title']).length > 4096 ||
      collection['sections'] != null && collection['sections'] is! List)
    return biliError('protocolError', 'plugin');
  final sections = biliList(collection['sections']), seen = <String>{};
  if (sections.length > 100) return biliError('protocolError', 'plugin');
  var total = 0;
  for (final raw in sections) {
    final section = biliMap(raw), sid = biliString(biliMap(raw)['id']);
    final episodes = section['episodes'];
    if (!biliId(sid) || !seen.add(sid) ||
        section['season_id'] != null && biliString(section['season_id']) != id ||
        biliString(section['title']).length > 4096 ||
        episodes != null && episodes is! List || biliList(episodes).length > 1000)
      return biliError('protocolError', 'plugin');
    total += biliList(episodes).length;
    if (total > 10000) return biliError('protocolError', 'plugin');
  }
  Map selected = collection;
  if (sectionId.isNotEmpty) {
    final matches = sections.where((s) => biliString(biliMap(s)['id']) == sectionId).toList();
    if (matches.length != 1) return biliError('protocolError', 'plugin');
    selected = biliMap(matches.single);
  }
  final container = sectionId.isEmpty ? reference : '$reference:section:$sectionId';
  final unknown = sectionId.isEmpty ? collection['sections'] is! List : selected['episodes'] is! List;
  final records = <Map>[{
    'id': container, 'kind': 'orderedHeader',
    'title': biliString(selected['title']),
    'url': 'https://www.bilibili.com/video/$bvid/',
    if (unknown) ...{
      'notice': pluginTextFallback('ugcDirectoryUnknown'), 'noticeKey': 'ugcDirectoryUnknown',
      'availability': {'status': 'unknown', 'reason': 'missingDirectory'},
    },
  }];
  if (sectionId.isEmpty) {
    for (final raw in sections) {
      final section = biliMap(raw), sid = biliString(biliMap(raw)['id']);
      records.add({
        'id': '$reference:section:$sid', 'kind': 'orderedCollection',
        'collectionId': reference, 'parameters': {'sectionId': sid},
        'title': biliString(section['title'] ?? sid), 'browseOperation': 'series',
      });
    }
    return {'records': records, 'cursor': null};
  }
  final entryIds = <String>{};
  for (final raw in biliList(selected['episodes'])) {
    final entry = biliMap(raw), eid = biliString(biliMap(raw)['id']);
    final arc = biliMap(entry['arc']);
    final aid = biliString(entry['aid']), cid = biliString(entry['cid']);
    final video = biliString(entry['bvid']);
    if (!biliId(eid) || !entryIds.add(eid) ||
        entry['season_id'] != null && biliString(entry['season_id']) != id ||
        entry['section_id'] != null && biliString(entry['section_id']) != sectionId ||
        biliId(aid) && biliId(biliString(arc['aid'])) && biliString(arc['aid']) != aid ||
        biliString(entry['title']).length > 4096)
      return biliError('protocolError', 'plugin');
    final title = biliString(entry['title'] ?? arc['title'] ?? eid);
    if (!biliBvid(video) || !biliId(aid) || !biliId(cid)) {
      records.add({
        'id': '$container:entry:$eid', 'kind': 'orderedEntry', 'contentType': 'text', 'title': title,
        if (biliBvid(video)) 'url': 'https://www.bilibili.com/video/$video/',
        'notice': pluginTextFallback('ugcMediaUnknown'), 'noticeKey': 'ugcMediaUnknown',
        'availability': {'status': 'unknown', 'reason': 'missingMediaIdentity'},
      });
      continue;
    }
    final owner = biliMap(arc['author']);
    final work = biliVideoSummary({
      'bvid': video, 'aid': aid, 'title': title, 'pic': arc['pic'], 'pubdate': arc['pubdate'],
      'stat': arc['stat'],
      'mid': owner['mid'], 'author': owner['name'], 'upic': owner['face'],
    }, requireCreator: false);
    if (biliFailed(work)) return work;
    records.add({
      'id': '$container:entry:$eid', 'kind': 'orderedEntry', 'contentType': 'work', 'work': work,
      // A catalog CID is a reference, not a playable selection or a full-media grant.
      'sourceEntry': {'kind': 'ugc', 'id': eid, 'aid': aid, 'cid': cid},
    });
  }
  return {'records': records, 'cursor': null};
}

Future<Map> biliRelatedVideos(Map p, Map session) async {
  final id = biliString(p['id']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) || p['cursor'] != null)
    return {'items': [], 'cursor': null};
  final result = await biliRequest('/x/web-interface/archive/related',
    session, query: {'bvid': id.substring(6)}, raw: true);
  if (biliFailed(result)) return result;
  final rows = result['data'];
  if (rows is! List) return biliError('protocolError', 'plugin');
  final items = <Map>[];
  final seen = {id};
  // Preserve the source ranking, even when optional card metadata is missing.
  for (final raw in rows.take(100)) {
    final row = biliMap(raw), owner = biliMap(biliMap(raw)['owner']);
    final item = biliVideoSummary({
      ...row, 'mid': owner['mid'], 'author': owner['name'], 'upic': owner['face'],
    }, requireCreator: false);
    if (!biliFailed(item) && seen.add(biliString(item['id']))) items.add(item);
  }
  return {'items': items, 'cursor': null};
}

Future<Map> biliVideoCommunitySegments(Map p, Map session) async {
  final id = biliString(p['workId']), cid = biliString(p['assetId']);
  if (!id.startsWith('video:') || !biliBvid(id.substring(6)) || !biliId(cid))
    return biliError('queryError', 'query');
  final work = await biliGetWork(id, session);
  if (biliFailed(work)) return work;
  Map asset = {};
  for (final raw in biliList(work['assets'])) {
    final candidate = biliMap(raw);
    if (candidate['id'] == cid) {
      asset = candidate;
      break;
    }
  }
  if (work['id'] != id || asset.isEmpty)
    return biliError('contentError', 'content');

  final bvid = id.substring(6);
  final hash = biliString(biliMap(await hostCall('crypto', {
    'kind': 'sha256', 'text': bvid,
  }))['value']);
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash))
    return biliError('protocolError', 'plugin');
  // Ask the community service for a hash bucket. No Bilibili cookie, full BV
  // or CID leaves the Bilibili domain, and the response cannot redirect.
  final customHosts = biliList(biliMap(session['_domainSlots'])['communityService']);
  var serviceHost = 'bsbsb.top';
  for (final candidate in customHosts) {
    final text = biliString(candidate).trim().toLowerCase();
    if (text.isNotEmpty && !text.contains('/') && !text.contains('*')) {
      serviceHost = text;
      break;
    }
  }
  final response = biliMap(await hostCall('http', {
    'url': 'https://$serviceHost/api/skipSegments/${hash.substring(0, 4)}',
    'method': 'GET',
    'headers': {'Origin': 'WowGallery', 'X-Ext-Version': '1.5.4'},
    'allowHttpErrors': true,
    'redirectPolicy': 'reject',
  }));
  if (response['status'] == 404) return {'assetId': cid, 'segments': []};
  if (response['status'] != 200) return biliError('networkError', 'network');
  final data = response['data'];
  if (data is! List) return biliError('protocolError', 'plugin');
  final segments = <Map>[];
  final seen = <String>{};
  final durationMs = asset['durationMs'];
  for (final raw in data.take(1000)) {
    final video = biliMap(raw);
    if (video['videoID'] != bvid) continue;
    for (final value in biliList(video['segments']).take(500)) {
      final row = biliMap(value);
      if (biliString(row['cid']) != cid) continue;
      final kind = const {'skip': 'skip', 'poi': 'point'}[row['actionType']];
      final times = biliList(row['segment']);
      final recordedDuration = row['videoDuration'];
      if (kind == null || times.length != 2 ||
          recordedDuration is num && (!recordedDuration.isFinite ||
            recordedDuration < 0 || recordedDuration > 0 && durationMs is num &&
              (recordedDuration * 1000 - durationMs).abs() > 2000)) continue;
      final start = times[0], end = times[1];
      if (start is! num || end is! num || !start.isFinite || !end.isFinite ||
          start < 0 || end < start || end > 86400) continue;
      final startMs = (start * 1000).round();
      final endMs = kind == 'point' ? startMs : (end * 1000).round();
      if (kind == 'skip' && endMs <= startMs ||
          durationMs is num && (startMs >= durationMs || endMs > durationMs + 100) ||
          !seen.add('$kind:$startMs:$endMs')) continue;
      segments.add({'startMs': startMs, 'endMs': endMs, 'kind': kind});
      if (segments.length == 200) return {'assetId': cid, 'segments': segments};
    }
  }
  return {'assetId': cid, 'segments': segments};
}

Future<Map> biliVideoDanmaku(Map p, Map session) async {
  final id = biliString(p['workId']), cid = biliString(p['assetId']);
  if ((!id.startsWith('video:') && !id.startsWith('episode:')) || !biliId(cid))
    return biliError('queryError', 'query');
  final work = await biliGetWork(id, session);
  if (biliFailed(work)) return work;
  if (work['id'] != id ||
      !biliList(work['assets']).any((asset) => biliMap(asset)['id'] == cid)) {
    return biliError('contentError', 'content');
  }
  // The public comment CDN only needs the resolved CID. Never send the session.
  final response = biliMap(await hostCall('http', {
    'url': 'https://comment.bilibili.com/$cid.xml',
    'method': 'GET',
    'responseType': 'xmlRecords',
    'redirectPolicy': 'reject',
  }));
  final records = biliMap(response['data']);
  if (records['root'] != 'i') return biliError('protocolError', 'plugin');
  final cues = <Map>[];
  for (final raw in biliList(records['elements'])) {
    final row = biliMap(raw);
    final text = biliString(row['text']).trim();
    if (row['name'] != 'd' || text.isEmpty || text.length > 200) continue;
    final values = biliString(biliMap(row['attributes'])['p']).split(',');
    if (values.length < 4) continue;
    final seconds = double.tryParse(values[0]);
    final color = int.tryParse(values[3]);
    final mode = const {'1': 'scroll', '2': 'scroll', '3': 'scroll',
      '4': 'bottom', '5': 'top'}[values[1]];
    if (seconds == null || !seconds.isFinite || seconds < 0 || seconds > 86400 ||
        color == null || color < 0 || color > 16777215 || mode == null) continue;
    cues.add({'atMs': (seconds * 1000).round(), 'text': text,
      'mode': mode, 'color': color});
  }
  return {'assetId': cid, 'cues': cues};
}

Future<Map> biliVideoSubtitles(Map p, Map session) async {
  final id = biliString(p['workId']), cid = biliString(p['assetId']);
  final ugc = id.startsWith('video:') && biliBvid(id.substring(6));
  final pgc = id.startsWith('episode:') && biliId(id.substring(8));
  final trackId = p['trackId'];
  if (!(ugc || pgc) || !biliId(cid) ||
      trackId != null && (trackId is! String || !biliId(trackId))) {
    return biliError('queryError', 'query');
  }
  final work = await biliGetWork(id, session);
  if (biliFailed(work)) return work;
  if (work['id'] != id ||
      !biliList(work['assets']).any((asset) => biliMap(asset)['id'] == cid)) {
    return biliError('contentError', 'content');
  }
  final episode = biliMap(biliMap(work['extensions'])['bilibili']);
  final episodeAid = biliString(episode['aid']);
  if (pgc && !biliId(episodeAid)) return biliError('protocolError', 'plugin');
  final signed = await biliSignedQuery({
    'cid': cid,
    if (ugc) 'bvid': id.substring(6),
    if (pgc) 'ep_id': id.substring(8),
    if (pgc) 'aid': episodeAid,
    if (pgc && biliId(biliString(episode['seasonId']))) 'season_id': episode['seasonId'],
  }, session);
  if (biliFailed(signed)) return signed;
  final data = await biliRequest('/x/player/wbi/v2', session, query: signed);
  if (biliFailed(data)) return data;
  final tracks = <Map>[];
  final locators = <String, Uri>{};
  for (final raw in biliList(biliMap(data['subtitle'])['subtitles']).take(64)) {
    final row = biliMap(raw);
    final key = biliString(row['id_str'] ?? row['id']);
    final language = biliString(row['lan']), label = biliString(row['lan_doc']);
    final locator = biliString(row['subtitle_url']);
    final url = Uri.tryParse(biliUrl(locator, allowBiliimg: true));
    if (!biliId(key) || locators.containsKey(key) ||
        language.isEmpty || language.length > 32 || label.isEmpty ||
        label.length > 120 || url == null || url.scheme != 'https' ||
        url.userInfo.isNotEmpty || url.port != 443 || url.hasFragment ||
        !(url.host.endsWith('.hdslb.com') || url.host.endsWith('.biliimg.com'))) {
      continue;
    }
    locators[key] = url;
    tracks.add({'id': key, 'language': language, 'label': label});
  }
  if (trackId == null) return {'assetId': cid, 'tracks': tracks};
  final url = locators[trackId];
  if (url == null) return biliError('unsupported', 'unsupported');
  // CDN reads use the authorized URL and never forward the account session.
  final response = biliMap(await hostCall('http', {
    'url': url.toString(),
    'method': 'GET',
    'redirectPolicy': 'reject',
  }));
  final rows = biliMap(response['data'])['body'];
  if (rows is! List || rows.length > 10000) {
    return biliError('protocolError', 'plugin');
  }
  final cues = <Map>[];
  for (final raw in rows) {
    final row = biliMap(raw);
    final start = row['from'], end = row['to'];
    final text = row['content'];
    if (start is! num || end is! num || !start.isFinite || !end.isFinite ||
        start < 0 || end <= start || end > 86400 || text is! String ||
        text.trim().isEmpty || text.length > 1000) continue;
    final startMs = (start * 1000).round(), endMs = (end * 1000).round();
    if (endMs <= startMs) continue;
    cues.add({'startMs': startMs, 'endMs': endMs, 'text': text});
  }
  return {'assetId': cid, 'trackId': trackId, 'cues': cues};
}

Map biliVideoDescription(Map data) {
  final v2 = data['desc_v2'];
  if (v2 is List && v2.isNotEmpty) {
    final plain = StringBuffer();
    final html = StringBuffer();
    for (final raw in v2) {
      if (raw is! Map) continue;
      final text = biliString(raw['raw_text']);
      if (text.isEmpty) continue;
      final type = raw['type'];
      final bizId = biliString(raw['biz_id']);
      if (type == 2 && biliId(bizId)) {
        final mention = text.startsWith('@') ? text : '@$text';
        plain.write(mention);
        html.write(
          '<a href="https://space.bilibili.com/$bizId">${biliHtml(mention)}</a>',
        );
      } else {
        plain.write(text);
        html.write(biliHtml(text).replaceAll('\n', '<br>'));
      }
    }
    final plainText = plain.toString();
    final trimmed = plainText.trim();
    if (trimmed.isNotEmpty && trimmed != '-') {
      return {'text': plainText, 'html': html.toString()};
    }
  }
  final fallback = biliString(data['desc']);
  final trimmed = fallback.trim();
  if (trimmed.isEmpty || trimmed == '-') {
    return {'text': '', 'html': ''};
  }
  return {
    'text': fallback,
    'html': biliHtml(fallback).replaceAll('\n', '<br>'),
  };
}

Future<Map> biliVideoWork(String bvid, Map session) async {
  final data = await biliUgcView(bvid, session);
  if (biliFailed(data)) return data;
  final aid = biliString(data['aid']);
  final pages = biliList(data['pages']);
  final creator = biliCreator(biliMap(data['owner']));
  if (data['bvid'] != bvid ||
      !biliId(aid) ||
      creator.isEmpty ||
      pages.isEmpty ||
      pages.length > 1000 ||
      data['pages'] is! List ||
      data['videos'] != null && data['videos'] != pages.length)
    return biliError('protocolError', 'plugin');
  final cover = biliUrl(data['pic']);
  final assets = <Map>[];
  final cids = <String>[];
  for (final raw in pages) {
    final page = biliMap(raw), cid = biliString(biliMap(raw)['cid']);
    if (!biliId(cid) || cids.contains(cid) || page['page'] != assets.length + 1)
      return biliError('protocolError', 'plugin');
    cids.add(cid);
    final duration = page['duration'];
    final savingDuration = biliDurationObservation(duration, 'seconds', 'selectedAsset');
    assets.add({
      'id': cid,
      'kind': 'http',
      'mediaKind': 'video',
      'formatCatalog': true,
      'danmaku': true,
      'communitySegments': true,
      'pageUrl': 'https://www.bilibili.com/video/$bvid/?p=${assets.length + 1}',
      'title': biliString(page['part']),
      if (cover.isNotEmpty) 'thumbnailUrl': cover,
      if (duration is num && duration > 0 && duration.isFinite)
        'durationMs': duration * 1000,
      if (savingDuration != null) 'extensions': {'bilibili': {'savingDuration': savingDuration}},
    });
  }
  final description = biliVideoDescription(data);
  final collection = biliMap(data['ugc_season']);
  final collectionId = biliString(collection['id']);
  final tags = <String>[];
  void addTag(String raw) {
    final name = raw.trim();
    if (name.isNotEmpty && name.length <= 40 && !tags.contains(name) && tags.length < 12) {
      tags.add(name);
    }
  }
  addTag(biliString(data['tname']));
  addTag(biliString(data['tname_v2']));
  for (final match in RegExp(r'#([^#\r\n]{1,40})#').allMatches(biliString(data['dynamic']))) {
    addTag(match[1]!);
  }
  return {
    'id': 'video:$bvid',
    'type': 'video',
    'title': biliString(data['title']),
    'description': description['text'],
    'descriptionHtml': description['html'],
    'pageUrl': 'https://www.bilibili.com/video/$bvid/',
    'creator': creator,
    'assets': assets,
    'mediaComplete': true,
    'pageCount': assets.length,
    if (tags.isNotEmpty) 'tags': [for (final tag in tags) {'name': tag}],
    'playbackSequence': {'assetIds': cids, 'autoAdvance': true, 'stableFormatIds': true},
    if (biliId(collectionId) && biliString(collection['title']).length <= 4096)
      'series': {'id': 'ugc:$collectionId:$bvid', 'title': biliString(collection['title'])},
    'postedAt': biliPublished(data['pubdate']),
    'stats': biliVideoCardStats(data),
    'extensions': {
      'bilibili': {'kind': 'ugc', 'bvid': bvid, 'aid': aid,
        'saving': biliUgcSavingEvidence(data),
        'videoActions': [
          biliVideoLikeAction(),
          biliVideoCoinAction(),
          biliVideoFavoriteAction(),
          biliVideoTripleAction(),
          biliVideoWatchLaterAction(),
        ]},
    },
  };
}
