const weAppId = 431960;

Map weMap(dynamic value) => value is Map ? value : {};
List weList(dynamic value) => value is List ? value : [];
String weStr(dynamic value) => value == null ? '' : '$value';
bool weValidId(String id) => RegExp(r'^[1-9][0-9]{0,19}$').hasMatch(id);
bool weFailed(dynamic value) => weMap(value)['_error'] != null;

Map weError(String key, String code) => {
  '_error': pluginTextFallback(key),
  'messageKey': key,
  'code': code,
};

String weDetectType(List<String> tags) {
  final lower = tags.map((t) => t.trim().toLowerCase()).toSet();
  if (lower.contains('video')) return 'video';
  if (lower.contains('web')) return 'web';
  if (lower.contains('scene')) return 'scene';
  return 'other';
}

String weTypeLabelKey(String type) {
  if (type == 'video') return 'typeVideo';
  if (type == 'web') return 'typeWeb';
  if (type == 'scene') return 'typeScene';
  return 'typeOther';
}

int? weSortDays(String sort, dynamic period) {
  if (sort != 'trend' && sort != 'toprated') return null;
  final raw = weStr(period);
  if (raw == 'all') return -1;
  final parsed = int.tryParse(raw);
  if (parsed != null && [1, 7, 30, 90, 365].contains(parsed)) return parsed;
  return sort == 'trend' ? 7 : -1;
}

List<String> weRequiredTags(Map params, String entry) {
  final required = <String>[];
  final typeFilter = weStr(params['type']).isNotEmpty
      ? weStr(params['type'])
      : (['video', 'web', 'scene'].contains(entry) ? entry : 'all');
  if (typeFilter == 'video') required.add('Video');
  if (typeFilter == 'web') required.add('Web');
  if (typeFilter == 'scene') required.add('Scene');
  final rating = weStr(params['rating']);
  if (rating == 'Everyone' || rating == 'Questionable' || rating == 'Mature') {
    required.add(rating);
  }
  final resolution = weStr(params['resolution']);
  if (resolution.isNotEmpty && resolution != 'all') {
    required.add(resolution);
  }
  return required;
}

List<String> weExcludedTags(Map params) {
  final rating = weStr(params['rating']);
  if (rating == 'Everyone') return ['Questionable', 'Mature'];
  if (params['includeRestricted'] != true && rating.isEmpty) {
    return ['Mature'];
  }
  return [];
}

Map? weDecodeBrowseSsr(String html, String sort, int page, int? days) {
  final match = RegExp(
    r'<script[^>]+id="valve-ssr-data"[^>]*>(.*?)</script>',
    dotAll: true,
  ).firstMatch(html);
  final raw = match?.group(1);
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = weMap(jsonDecode(raw));
    final queryDataRaw = weMap(decoded['renderContext'])['queryData'];
    if (queryDataRaw is! String || queryDataRaw.isEmpty) return null;
    final queryData = weMap(jsonDecode(queryDataRaw));
    for (final q in weList(queryData['queries'])) {
      final query = weMap(q);
      final key = weList(query['queryKey']);
      if (key.length < 2 || key[0] != 'workshop_browse') continue;
      final args = weMap(key[1]);
      if (args['appid'] != weAppId) continue;
      if (weStr(args['browse_sort']) != sort) continue;
      if (args['page'] != page) continue;
      if (days != null && days > 0 && args['trend_days'] != days) continue;
      final data = weMap(weMap(query['state'])['data']);
      if (data['eresult'] == 1 &&
          (data['results'] is List || data['total_count'] == 0)) {
        return data;
      }
    }
  } catch (_) {
    return null;
  }
  return null;
}

String weCleanDescription(String html) {
  final match = RegExp(
    r'id="highlightContent"[^>]*>(.*?)</div>',
    dotAll: true,
  ).firstMatch(html);
  final raw = match?.group(1) ?? '';
  if (raw.isEmpty) return '';
  return raw
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .trim();
}

Map weMapItem(Map row, Map creators) {
  final id = weStr(row['publishedfileid']);
  final tags = <String>[];
  for (final rawTag in weList(row['tags'])) {
    if (rawTag is Map) {
      final t = weStr(rawTag['tag']).trim();
      if (t.isNotEmpty) tags.add(t);
    } else if (rawTag is String && rawTag.trim().isNotEmpty) {
      tags.add(rawTag.trim());
    }
  }
  final type = weDetectType(tags);
  final creatorId = weStr(row['creator']);
  final creatorName = weStr(creators[creatorId]).isNotEmpty
      ? weStr(creators[creatorId])
      : creatorId;
  final previewUrl = weStr(row['preview_url']);
  final title = weStr(row['title']).trim().isNotEmpty
      ? weStr(row['title']).trim()
      : 'Workshop $id';
  final sizeBytes = row['file_size'] is int
      ? row['file_size'] as int
      : int.tryParse(weStr(row['file_size'])) ?? 0;
  final timeUpdated = row['time_updated'] is int
      ? row['time_updated'] as int
      : int.tryParse(weStr(row['time_updated'])) ?? 0;
  final isVideo = type == 'video';
  return {
    'id': id,
    'title': title,
    'caption': weStr(row['short_description']),
    'creator': {
      'id': creatorId,
      'name': creatorName,
    },
    'tags': tags,
    'coverUrl': previewUrl,
    'mediaType': isVideo ? 'video' : 'image',
    'badgeKey': weTypeLabelKey(type),
    'summary': [
      {
        'key': 'workshopType',
        'labelKey': 'title',
        'valueKey': weTypeLabelKey(type),
      },
      if (sizeBytes > 0)
        {
          'key': 'fileSize',
          'labelKey': 'cardSize',
          'value': '$sizeBytes',
        },
      if (timeUpdated > 0)
        {
          'key': 'timeUpdated',
          'labelKey': 'cardUpdated',
          'value': '$timeUpdated',
        },
    ],
    'assets': [
      {
        'id': id,
        'fileName': isVideo ? '$id.mp4' : '$id.jpg',
        'mimeType': isVideo ? 'video/mp4' : 'image/jpeg',
        'previewUrl': previewUrl,
        'originalUrl': isVideo ? 'steamworkshop:video:$id' : previewUrl,
        'width': 16,
        'height': 9,
      },
    ],
  };
}

Future<Map> weBrowseSsr({
  required String query,
  required int page,
  required int perPage,
  required String sort,
  required int? days,
  required List<String> requiredTags,
  required List<String> excludedTags,
}) async {
  final params = <String, dynamic>{
    'appid': '$weAppId',
    'p': '$page',
    'num_per_page': '$perPage',
    'l': 'schinese',
    'browsesort': sort,
    if (days != null && days > 0) 'days': '$days',
    if (query.isNotEmpty) 'searchtext': query,
    if (requiredTags.isNotEmpty) 'requiredtags[]': requiredTags,
    if (excludedTags.isNotEmpty) 'excludedtags[]': excludedTags,
  };
  final response = weMap(
    await hostCall('http', {
      'url': 'https://steamcommunity.com/workshop/browse/',
      'method': 'GET',
      'query': params,
      'responseType': 'text',
      'maxBytes': 1024 * 1024,
      'minimumIntervalMs': 250,
    }),
  );
  if (response['status'] != 200 || response['data'] is! String) {
    return weError('networkError', 'network');
  }
  final parsed = weDecodeBrowseSsr(
    response['data'] as String,
    sort,
    page,
    days,
  );
  if (parsed == null) return weError('parseError', 'content');
  final creators = <String, String>{};
  for (final raw in weList(parsed['creator_player_link_details'])) {
    final pub = weMap(weMap(raw)['public_data']);
    final sid = weStr(pub['steamid']);
    if (sid.isNotEmpty) creators[sid] = weStr(pub['persona_name']);
  }
  final items = <Map>[];
  for (final raw in weList(parsed['results'])) {
    final row = weMap(raw);
    if (row['consumer_appid'] != weAppId || row['banned'] == true) continue;
    final id = weStr(row['publishedfileid']);
    if (!weValidId(id)) continue;
    items.add(weMapItem(row, creators));
  }
  final totalPages = parsed['total_pages'] is int
      ? parsed['total_pages'] as int
      : page;
  return {
    'items': items,
    'cursor': page < totalPages ? {'page': page + 1} : null,
  };
}

Future<Map> weBrowseCm({
  required String query,
  required int page,
  required int perPage,
  required String sort,
  required int? days,
  required List<String> requiredTags,
  required List<String> excludedTags,
  required bool mobileOnly,
}) async {
  try {
    final res = weMap(
      await hostCall('steamWorkshop', {
        'action': 'query',
        'query': query,
        'page': page,
        'perPage': perPage,
        'sort': sort,
        if (days != null) 'days': days,
        'required': requiredTags,
        'excluded': excludedTags,
        'mobileOnly': mobileOnly,
      }),
    );
    final items = <Map>[];
    for (final raw in weList(res['results'])) {
      final row = weMap(raw);
      if (row['consumer_appid'] != weAppId) continue;
      final id = weStr(row['publishedfileid']);
      if (!weValidId(id)) continue;
      items.add(weMapItem(row, const {}));
    }
    final totalPages = res['total_pages'] is int
        ? res['total_pages'] as int
        : page;
    return {
      'items': items,
      'cursor': page < totalPages ? {'page': page + 1} : null,
    };
  } catch (_) {
    return weError('networkError', 'network');
  }
}

Future<Map> weBrowse(Map params, Map config, {required bool isSearch}) async {
  final entry = weStr(params['entry']).isNotEmpty
      ? weStr(params['entry'])
      : 'all';
  final query = isSearch ? weStr(params['query']).trim() : '';
  final cursor = weMap(params['cursor']);
  final page = cursor['page'] is int && (cursor['page'] as int) > 0
      ? cursor['page'] as int
      : 1;
  const perPage = 50;
  final sort = weStr(params['sort']).isNotEmpty
      ? weStr(params['sort'])
      : weStr(config['defaultSort']).isNotEmpty
      ? weStr(config['defaultSort'])
      : 'trend';
  final days = weSortDays(sort, params['period']);
  final requiredTags = weRequiredTags(params, entry);
  final excludedTags = weExcludedTags(params);
  final mobileOnly =
      params['mobileOnly'] == true || config['mobileOnly'] == true;
  final creds = weMap(await hostCall('credentials', {}));
  final signedIn = weStr(creds['refreshToken']).isNotEmpty;
  final cmOnly = sort == 'mostupvotes' || mobileOnly;

  if (signedIn || cmOnly) {
    final cm = await weBrowseCm(
      query: query,
      page: page,
      perPage: perPage,
      sort: sort,
      days: days,
      requiredTags: requiredTags,
      excludedTags: excludedTags,
      mobileOnly: mobileOnly,
    );
    if (!weFailed(cm) || cmOnly) return cm;
  }
  return await weBrowseSsr(
    query: query,
    page: page,
    perPage: perPage,
    sort: sort,
    days: days,
    requiredTags: requiredTags,
    excludedTags: excludedTags,
  );
}

Future<Map> weGetWork(String id) async {
  if (!weValidId(id)) return weError('queryError', 'query');
  final detailsRes = weMap(
    await hostCall('http', {
      'url':
          'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/',
      'method': 'POST',
      'contentType': 'application/x-www-form-urlencoded',
      'data': {'itemcount': '1', 'publishedfileids[0]': id},
    }),
  );
  final rows = weList(weMap(weMap(detailsRes['data'])['response'])['publishedfiledetails']);
  if (rows.isEmpty) return weError('networkError', 'network');
  final row = weMap(rows[0]);
  if (row['result'] != 1 || row['consumer_app_id'] != weAppId) {
    return weError('queryError', 'content');
  }
  final item = weMapItem(row, const {});
  String fullDesc = weStr(row['description']);
  final pageRes = weMap(
    await hostCall('http', {
      'url': 'https://steamcommunity.com/sharedfiles/filedetails/',
      'method': 'GET',
      'query': {'id': id, 'l': 'schinese'},
      'responseType': 'text',
      'maxBytes': 512 * 1024,
    }),
  );
  if (pageRes['status'] == 200 && pageRes['data'] is String) {
    final cleaned = weCleanDescription(pageRes['data'] as String);
    if (cleaned.isNotEmpty) fullDesc = cleaned;
  }
  item['description'] = fullDesc;
  item['sourceUrl'] = 'https://steamcommunity.com/sharedfiles/filedetails/?id=$id';
  try {
    final local = weMap(
      await hostCall('steamWorkshop', {'action': 'localStatus', 'id': id}),
    );
    if (local['downloaded'] == true) {
      item['downloaded'] = true;
      item['localType'] = weStr(local['type']);
      if (weStr(local['filePath']).isNotEmpty) {
        item['localFilePath'] = weStr(local['filePath']);
      }
      if (weStr(local['wallpaperId']).isNotEmpty) {
        item['wallpaperId'] = weStr(local['wallpaperId']);
      }
    }
  } catch (_) {
    // Local status lookup is optional on non-Android hosts.
  }
  return item;
}

Future<Map> weSaveCredentials(Map payload) async {
  final account = weStr(payload['accountName']).trim();
  final token = weStr(payload['refreshToken']).trim();
  final steamId = weStr(payload['steamId']).trim();
  if (account.isEmpty || token.isEmpty) {
    return weError('authError', 'auth');
  }
  await hostCall('secretWrite', {'field': 'username', 'value': account});
  await hostCall('secretWrite', {'field': 'refreshToken', 'value': token});
  await hostCall('secretWrite', {'field': 'accountName', 'value': account});
  if (steamId.isNotEmpty) {
    await hostCall('secretWrite', {'field': 'userId', 'value': steamId});
  }
  return {
    'ok': true,
    'accountName': account,
    'userId': steamId,
    'ownsWallpaperEngine': payload['ownsWallpaperEngine'] == true,
  };
}

Future<Map> wePollQrChallenge(String sessionId, int attempts) async {
  final polled = weMap(
    await hostCall('steamWorkshop', {
      'action': 'authPoll',
      'sessionId': sessionId,
    }),
  );
  if (weStr(polled['challengeUrl']).isNotEmpty ||
      weStr(polled['status']) == 'error' ||
      attempts <= 1) {
    return polled;
  }
  return await wePollQrChallenge(sessionId, attempts - 1);
}

Future<Map> weBeginQrAuth() async {
  final started = weMap(
    await hostCall('steamWorkshop', {'action': 'authBeginQr'}),
  );
  final sessionId = weStr(started['sessionId']);
  if (sessionId.isEmpty) return weError('authError', 'auth');
  final polled = await wePollQrChallenge(sessionId, 6);
  if (weStr(polled['status']) == 'error') {
    return weError('authError', 'auth');
  }
  return {
    'kind': 'qr',
    'url': weStr(polled['challengeUrl']),
    'sessionId': sessionId,
    'label': pluginTextFallback('qrWaiting'),
    'labelKey': 'qrWaiting',
  };
}

Future<Map> weCompleteAuth(Map params) async {
  final method = weStr(params['method']);
  if (method == 'qr' || weStr(params['sessionId']).isNotEmpty) {
    final sessionId = weStr(params['sessionId']);
    if (weStr(params['guardCode']).isNotEmpty) {
      await hostCall('steamWorkshop', {
        'action': 'authGuardCode',
        'sessionId': sessionId,
        'code': weStr(params['guardCode']).trim(),
      });
    }
    final polled = weMap(
      await hostCall('steamWorkshop', {
        'action': 'authPoll',
        'sessionId': sessionId,
      }),
    );
    final status = weStr(polled['status']);
    if (status == 'ready') return await weSaveCredentials(polled);
    if (status == 'error' || status == 'expired' || status == 'cancelled') {
      return weError('authError', 'auth');
    }
    return {
      'status': status.isEmpty ? 'pending' : 'pending',
      'messageKey': 'qrPending',
      'sessionId': sessionId,
    };
  }
  final username = weStr(params['username']).trim();
  final password = weStr(params['password']);
  if (username.isEmpty || password.isEmpty) {
    return weError('authError', 'auth');
  }
  final started = weMap(
    await hostCall('steamWorkshop', {
      'action': 'authBeginPassword',
      'username': username,
      'password': password,
    }),
  );
  final sessionId = weStr(started['sessionId']);
  if (sessionId.isEmpty) return weError('authError', 'auth');
  return {
    'status': 'pending',
    'sessionId': sessionId,
    'messageKey': 'qrPending',
  };
}

Future<Map> weAccountInfo() async {
  final creds = weMap(await hostCall('credentials', {}));
  final username = weStr(creds['username']);
  if (username.isEmpty) {
    return {'signedIn': false, 'ownsWallpaperEngine': false};
  }
  try {
    final status = weMap(
      await hostCall('steamWorkshop', {'action': 'authStatus'}),
    );
    return {
      'signedIn': status['signedIn'] == true,
      'accountName': weStr(status['accountName']).isNotEmpty
          ? weStr(status['accountName'])
          : username,
      'userId': weStr(status['steamId']),
      'ownsWallpaperEngine': status['ownsWallpaperEngine'] == true,
    };
  } catch (_) {
    return {'signedIn': false, 'accountName': username};
  }
}

Future<Map> weSignOut() async {
  try {
    await hostCall('steamWorkshop', {'action': 'authSignOut'});
  } catch (_) {}
  for (final field in ['username', 'refreshToken', 'accountName', 'userId']) {
    await hostCall('secretDelete', {'field': field});
  }
  return {'ok': true};
}

Future<Map> weDownload(Map params) async {
  final id = weStr(params['id']).isNotEmpty
      ? weStr(params['id'])
      : weStr(params['workId']);
  if (!weValidId(id)) return weError('queryError', 'query');
  final creds = weMap(await hostCall('credentials', {}));
  if (weStr(creds['refreshToken']).isEmpty) {
    return weError('loginRequired', 'auth');
  }
  final kind = weStr(params['kind']).toLowerCase();
  final title = weStr(params['title']).trim();
  try {
    final result = weMap(
      await hostCall('steamWorkshop', {
        'action': 'download',
        'id': id,
        if (title.isNotEmpty) 'title': title,
        if (['video', 'web', 'scene'].contains(kind)) 'kind': kind,
      }),
    );
    final outType = weStr(result['type']);
    final msgKey = outType == 'web'
        ? 'downloadedWeb'
        : outType == 'scene'
        ? 'downloadedScene'
        : 'downloadedVideo';
    return {...result, 'ok': true, 'messageKey': msgKey};
  } catch (_) {
    return weError('downloadError', 'network');
  }
}
