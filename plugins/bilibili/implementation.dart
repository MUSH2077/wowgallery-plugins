Map biliMap(dynamic value) => value is Map ? value : {};
List biliList(dynamic value) => value is List ? value : [];
bool biliFailed(dynamic value) => biliMap(value)['_error'] != null;
Map biliError(String key, String code) => {
  '_error': pluginTextFallback(key),
  'messageKey': key,
  'code': code,
};
String biliString(dynamic value) => value == null ? '' : '$value';
bool biliId(String value) => RegExp(r'^[1-9][0-9]{0,24}$').hasMatch(value);
String biliHtml(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
String biliUrl(dynamic raw, {bool allowBiliimg = false}) {
  var value = biliString(raw);
  if (value.startsWith('//')) value = 'https:$value';
  if (value.startsWith('http://')) value = 'https://' + value.substring(7);
  final uri = Uri.tryParse(value);
  final allowedHost = uri != null &&
      (uri.host.endsWith('.hdslb.com') ||
          (allowBiliimg && uri.host.endsWith('.biliimg.com')));
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.port != 443 ||
      uri.userInfo.isNotEmpty ||
      !allowedHost)
    return '';
  return uri.toString();
}

Map biliCookies(dynamic value) {
  final result = <String, dynamic>{};
  for (final name in [
    'SESSDATA',
    'bili_jct',
    'buvid3',
    'buvid4',
    'b_nut',
    'DedeUserID',
    'DedeUserID__ckMd5',
  ]) {
    final text = biliString(biliMap(value)[name]);
    if (text.isNotEmpty &&
        text.length <= 4096 &&
        !RegExp(r'[\x00-\x20\x7f;,]').hasMatch(text))
      result[name] = text;
  }
  return result;
}

Future<Map> biliRequest(
  String path,
  Map session, {
  Map query = const {},
  Map? data,
  bool raw = false,
  List acceptedCodes = const [],
  bool reportSourceRejection = false,
  bool jsonBody = false,
  bool diagnoseFailure = false,
  Map? timing,
  String referer = 'https://www.bilibili.com/',
}) async {
  final cookies = biliMap(session['cookies']);
  final response = biliMap(
    await hostCall('http', {
      'url': 'https://api.bilibili.com$path',
      if (timing != null) 'profileStartup': true,
      if (session['_prewriteRead'] == true && data == null)
        'readErrorAsResult': true,
      'method': data == null ? 'GET' : 'POST',
      'query': query,
      if (data != null) 'data': data,
      if (data != null)
        'contentType': jsonBody
            ? 'application/json'
            : 'application/x-www-form-urlencoded',
      'headers': {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140.0.0.0 Safari/537.36',
        'Referer': referer,
        if (cookies.isNotEmpty)
          'Cookie': cookies.entries
              .map((v) => '${v.key}=${v.value}')
              .join('; '),
        if (data != null) 'Origin': 'https://www.bilibili.com',
      },
      'redirectPolicy': 'reject',
      'allowHttpErrors': true,
      'minimumIntervalMs': 200,
    }),
  );
  if (timing != null) timing.addAll(biliMap(response['_timing']));
  final status = response['status'];
  final body = biliMap(response['data']);
  Map failure(String key, String category) => {
    ...biliError(key, category),
    if (diagnoseFailure && status is int && status >= 100 && status <= 599)
      '_httpStatus': status,
    if (diagnoseFailure && body['code'] is int &&
        body['code'] >= -2147483648 && body['code'] <= 2147483647)
      '_apiCode': body['code'],
  };
  if (status == 412 || body['code'] == -352 || body['code'] == -351)
    return failure('riskError', 'verification_required');
  if (status == 429 || body['code'] == -799)
    return failure('rateError', 'rate_limit');
  if (status == 403 || body['code'] == -403)
    return failure('blocked', 'permission');
  if (status == 401 || body['code'] == -101 || body['code'] == -111) {
    if (raw && status == 200 &&
        (body['code'] == -101 || acceptedCodes.contains(body['code'])))
      return body;
    return failure('authError', 'auth');
  }
  if (status != 200) return failure('networkError', 'network');
  if (body['code'] == -404 ||
      body['code'] == 19002003 ||
      body['code'] == 4101100)
    return failure('contentError', 'content');
  if (raw && acceptedCodes.contains(body['code'])) return body;
  if (body['code'] != 0) {
    // A source denial describes a completed read, never a write acknowledgement.
    if (reportSourceRejection && data == null && body['code'] is int &&
        body['code'] >= -9007199254740991 && body['code'] <= 9007199254740991) {
      final result = biliError('contentError', 'source_rejected');
      result['sourceCode'] = body['code'];
      final reason = body['message'] ?? body['msg'];
      if (reason is String && reason.length <= 512 && reason.trim().isNotEmpty &&
          !RegExp(r'[\x00-\x1f\x7f]').hasMatch(reason)) {
        result['_error'] = reason.trim();
        result.remove('messageKey');
      }
      return result;
    }
    return failure('protocolError', 'plugin');
  }
  return raw ? body : biliMap(body['data']);
}

Future<Map> biliSession({bool prewriteRead = false}) async {
  final credentials = biliMap(await hostCall('credentials', {}));
  Map cookies = {};
  final saved = biliString(credentials['authToken']);
  if (saved.isNotEmpty) {
    try {
      cookies = biliCookies(jsonDecode(saved));
    } catch (_) {
      return biliError('authError', 'auth');
    }
  }
  final session = <String, dynamic>{
    if (prewriteRead) '_prewriteRead': true,
    'cookies': cookies,
    'credentials': credentials,
  };
  if (biliString(cookies['buvid3']).isEmpty) {
    final guest = await biliRequest('/x/frontend/finger/spi', session);
    if (biliFailed(guest)) return guest;
    final incoming = biliCookies({
      'buvid3': guest['b_3'],
      'buvid4': guest['b_4'],
    });
    if (biliString(incoming['buvid3']).isEmpty)
      return biliError('guestError', 'network');
    cookies = {...cookies, ...incoming};
    session['cookies'] = cookies;
    await hostCall('secretWrite', {
      'field': 'authToken',
      'value': jsonEncode(cookies),
    });
  }
  return session;
}

Map biliImage(Map pic, {bool summary = false}) {
  final url = biliUrl(pic['url'] ?? pic['src']);
  if (url.isEmpty) return {};
  final uri = Uri.parse(url);
  final name = uri.path.split('/').last.split('@').first;
  final assetId = uri.path
      .split('@')
      .first
      .replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
  if (name.isEmpty ||
      name.length > 256 ||
      !RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(name))
    return {};
  final lower = name.toLowerCase();
  final mime = lower.endsWith('.png')
      ? 'image/png'
      : lower.endsWith('.gif')
      ? 'image/gif'
      : lower.endsWith('.webp')
      ? 'image/webp'
      : 'image/jpeg';
  return {
    'id': assetId,
    'kind': 'http',
    'mimeType': mime,
    'mediaKind': lower.endsWith('.gif') ? 'animatedImage' : 'image',
    if (pic['width'] is num) 'width': pic['width'],
    if (pic['height'] is num) 'height': pic['height'],
    'thumbnailUrl': url,
    if (!summary) ...{
      'url': url,
      'originalUrl': url,
      'largeUrl': url,
      'mediumUrl': url,
    },
  };
}

Map biliCreator(Map user, [String fallback = '']) {
  final id = biliString(user['mid'] ?? user['uid'] ?? fallback);
  if (!biliId(id)) return {};
  final name = biliString(user['name'] ?? user['uname']);
  final avatar = biliUrl(user['face'] ?? user['upic']);
  final fans = user['fans'] ?? user['follower'];
  final works = user['videos'] ?? user['archive_count'];
  final following = user['attention'] ?? user['following'];
  final likes = user['like_num'];
  return {
    'id': id,
    'lookupKey': id,
    'name': name.isEmpty ? 'UID $id' : name,
    'displayName': name.isEmpty ? 'UID $id' : name,
    'pageUrl': 'https://space.bilibili.com/$id',
    'profileUrl': 'https://space.bilibili.com/$id',
    if (avatar.isNotEmpty) 'avatarUrl': avatar,
    'description': biliString(user['sign'] ?? user['usign']),
    if (fans is num) 'totalFollowers': fans,
    if (works is num) 'totalWorks': works,
    if (following is num) 'totalFollowing': following,
    if (likes is num) 'totalLikes': likes,
    'identity': {'namespace': 'bilibili.user', 'id': id, 'verified': true},
  };
}

String biliPublished(dynamic raw) {
  final seconds = int.tryParse(biliString(raw));
  return seconds == null || seconds <= 0
      ? ''
      : DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000,
          isUtc: true,
        ).toIso8601String();
}

Map biliInput(String value) {
  final text = value.trim();
  if (biliBvid(text)) return {'kind': 'work', 'id': 'video:$text'};
  if (biliId(text)) return {'kind': 'creator', 'id': text};
  final pgc = biliPgcInput(text);
  if (pgc.isNotEmpty) return pgc;
  if (text.startsWith('UID:') && biliId(text.substring(4).trim()))
    return {'kind': 'creator', 'id': text.substring(4).trim()};
  final uri = Uri.tryParse(text);
  if (uri == null ||
      !['https', 'http'].contains(uri.scheme) ||
      uri.userInfo.isNotEmpty ||
      uri.port != (uri.scheme == 'https' ? 443 : 80))
    return {};
  final parts = uri.pathSegments;
  if (['www.bilibili.com', 'bilibili.com'].contains(uri.host) &&
      (parts.length == 3 || parts.length == 4 && parts.last.isEmpty) &&
      parts[0] == 'bangumi' && parts[1] == 'play')
    return biliPgcInput(parts[2]);
  if (['www.bilibili.com', 'bilibili.com'].contains(uri.host) &&
      (parts.length == 2 || parts.length == 3 && parts.last.isEmpty) &&
      parts.first == 'video' &&
      biliBvid(parts[1]))
    return {'kind': 'work', 'id': 'video:${parts[1]}'};
  if (uri.host == 'space.bilibili.com' &&
      parts.isNotEmpty &&
      biliId(parts.first))
    return {'kind': 'creator', 'id': parts.first};
  if (uri.host == 'm.bilibili.com' &&
      parts.length >= 2 &&
      parts.first == 'space' &&
      biliId(parts[1]))
    return {'kind': 'creator', 'id': parts[1]};
  if (uri.host == 't.bilibili.com' && parts.length == 1 && biliId(parts.first))
    return {'kind': 'work', 'id': parts.first};
  if (['www.bilibili.com', 'bilibili.com'].contains(uri.host) &&
      parts.length == 2 &&
      parts.first == 'opus' &&
      biliId(parts[1]))
    return {'kind': 'work', 'id': parts[1]};
  return {};
}

Future<Map> biliNav(Map session) async {
  if (session['nav'] is Map) return biliMap(session['nav']);
  final timing = session['_wbiNavTiming'] as Map?;
  if (timing != null) timing['requested'] = true;
  final response = await biliRequest(
    '/x/web-interface/nav',
    session,
    raw: true,
    timing: timing,
  );
  if (biliFailed(response)) return response;
  final data = biliMap(response['data']), cookies = biliMap(session['cookies']);
  if (biliString(cookies['SESSDATA']).isNotEmpty &&
      (data['isLogin'] != true || !biliId(biliString(data['mid']))))
    return biliError('authError', 'auth');
  final known = biliString(biliMap(session['credentials'])['userId']);
  if (data['isLogin'] == true &&
      known.isNotEmpty &&
      known != biliString(data['mid']))
    return biliError('identityMismatch', 'auth_changed');
  session['nav'] = data;
  return data;
}

Future<Map> biliAccount(Map session) async {
  if (biliString(biliMap(session['cookies'])['SESSDATA']).isEmpty)
    return biliError('loginRequired', 'auth_required');
  final nav = await biliNav(session);
  if (biliFailed(nav)) return nav;
  if (nav['isLogin'] != true || !biliId(biliString(nav['mid'])))
    return biliError('authError', 'auth');
  final mid = biliString(nav['mid']);
  final face = biliUrl(nav['face']);
  final level = biliMap(nav['level_info'])['current_level'];
  return {
    'id': mid,
    'name': biliString(nav['uname']),
    'profileUrl': 'https://space.bilibili.com/$mid',
    if (face.isNotEmpty) 'avatarUrl': face,
    if (level is num && level > 0) 'level': level.toInt(),
  };
}

Future<Map> biliCompleteAuth(Map p) async {
  var cookies = biliCookies(p['cookies']);
  if (biliString(cookies['SESSDATA']).isEmpty ||
      biliString(cookies['bili_jct']).isEmpty)
    return biliError('loginIncomplete', 'auth_required');
  final session = <String, dynamic>{'cookies': cookies, 'credentials': {}};
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final claimed = biliString(cookies['DedeUserID']);
  if (claimed.isNotEmpty && claimed != account['id'])
    return biliError('identityMismatch', 'auth_changed');
  if (biliString(cookies['buvid3']).isEmpty) {
    final guest = await biliRequest('/x/frontend/finger/spi', session);
    if (biliFailed(guest)) return guest;
    cookies = {
      ...cookies,
      ...biliCookies({'buvid3': guest['b_3'], 'buvid4': guest['b_4']}),
    };
    if (biliString(cookies['buvid3']).isEmpty)
      return biliError('guestError', 'network');
  }
  await hostCall('secretWrite', {
    'field': 'authToken',
    'value': jsonEncode(cookies),
  });
  await hostCall('secretWrite', {
    'field': 'csrfToken',
    'value': cookies['bili_jct'],
  });
  await hostCall('secretWrite', {
    'field': 'accountName',
    'value': account['name'],
  });
  await hostCall('secretWrite', {'field': 'userId', 'value': account['id']});
  return {'ok': true, ...account};
}

// Passport login never carries an existing account's Cookie or follows redirects.
Future<Map> biliPassport(String path, Map query, {bool cookies = false}) async {
  final response = biliMap(await hostCall('http', {
    'url': 'https://passport.bilibili.com$path',
    'method': 'GET', 'query': query,
    'headers': {'Referer': 'https://www.bilibili.com/', 'User-Agent': 'Mozilla/5.0'},
    'redirectPolicy': 'reject', 'allowHttpErrors': true,
    'minimumIntervalMs': 200,
    if (cookies) 'responseCookieNames': ['SESSDATA', 'bili_jct', 'DedeUserID', 'DedeUserID__ckMd5', 'buvid3', 'buvid4', 'b_nut'],
  }));
  final body = biliMap(response['data']);
  if (response['status'] == 412 || body['code'] == -352 || body['code'] == -351) return biliError('riskError', 'verification_required');
  if (response['status'] == 429 || body['code'] == -799) return biliError('rateError', 'rate_limit');
  if (response['status'] != 200) return biliError('networkError', 'network');
  if (body['code'] != 0) return biliError('protocolError', 'plugin');
  return {'data': biliMap(body['data']), 'cookies': biliCookies(response['cookies'])};
}

Future<Map> biliBeginQrAuth() async {
  final response = await biliPassport('/x/passport-login/web/qrcode/generate', {});
  if (biliFailed(response)) return response;
  final data = biliMap(response['data']);
  final key = biliString(data['qrcode_key']);
  final uri = Uri.tryParse(biliString(data['url']));
  if (!RegExp(r'^[a-zA-Z0-9_-]{16,128}$').hasMatch(key) || uri == null || uri.scheme != 'https' || uri.port != 443 || uri.userInfo.isNotEmpty || uri.hasFragment) return biliError('protocolError', 'plugin');
  final supportedPage = (uri.host == 'passport.bilibili.com' && uri.path == '/h5-app/passport/login/scan') || (uri.host == 'account.bilibili.com' && uri.path == '/h5/account-h5/auth/scan-web');
  if (!supportedPage || uri.queryParameters['qrcode_key'] != key) return biliError('protocolError', 'plugin');
  return {'kind': 'qr', 'label': '扫码登录', 'labelKey': 'qrLogin', 'url': uri.toString(), 'token': key, 'method': 'qrcode', 'expiresIn': 180};
}

Future<Map> biliCompleteQrAuth(Map p) async {
  final key = biliString(p['token']);
  if (!RegExp(r'^[a-zA-Z0-9_-]{16,128}$').hasMatch(key)) return biliError('qrExpired', 'auth_expired');
  final response = await biliPassport('/x/passport-login/web/qrcode/poll', {'qrcode_key': key}, cookies: true);
  if (biliFailed(response)) return response;
  final code = biliMap(response['data'])['code'];
  if (code == 86101) return biliError('qrWaiting', 'auth_pending');
  if (code == 86090) return biliError('qrScanned', 'auth_scanned');
  if (code == 86038) return biliError('qrExpired', 'auth_expired');
  if (code != 0) return biliError('protocolError', 'plugin');
  return await biliCompleteAuth({'cookies': response['cookies']});
}

Future<Map> biliCompleteCookieAuth(Map p) async {
  final raw = biliString(p['cookie']).trim();
  if (raw.isEmpty || raw.length > 32768 || RegExp(r'[\r\n\x00]').hasMatch(raw)) return biliError('loginIncomplete', 'auth_required');
  final values = <String, dynamic>{};
  for (final part in raw.split(';')) {
    final at = part.indexOf('=');
    if (at <= 0) continue;
    final name = part.substring(0, at).trim();
    final value = part.substring(at + 1).trim();
    if (values.containsKey(name) && values[name] != value) return biliError('loginIncomplete', 'auth_required');
    values[name] = value;
  }
  return await biliCompleteAuth({'cookies': biliCookies(values)});
}

const biliPlaybackWbiCacheKey = 'playback.wbi';
const biliPlaybackIdentityLifetimeMs = 5000;

String biliPlaybackIdentitySlot(String id) => 'playback.identity:$id';

Future<void> biliRememberPlaybackIdentity(Map work, Map session) async {
  final checkedAt = session['_playbackIdentityCheckedAt'];
  final id = biliString(work['id']);
  final source = biliMap(biliMap(work['extensions'])['bilibili']);
  if (checkedAt is! int || !id.startsWith('video:') ||
      !biliBvid(id.substring(6)) || source['bvid'] != id.substring(6) ||
      source['kind'] != 'ugc' ||
      biliMap(source['saving'])['previewExcluded'] != true) return;
  final nav = biliMap(session['nav']);
  final mid = biliString(biliMap(session['credentials'])['userId']);
  if (!biliId(mid) || mid != biliString(nav['mid']) || nav['isLogin'] != true)
    return;
  final mixinKey = biliWbiMixin(nav);
  if (!RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(mixinKey)) return;
  final age = DateTime.now().millisecondsSinceEpoch - checkedAt;
  if (age < 0 || age >= biliPlaybackIdentityLifetimeMs) return;
  final key = biliPlaybackIdentitySlot(id);
  final slot = biliMap(await hostCall('sessionCache', {'action': 'get', 'key': key}));
  if (slot['revision'] is! int || slot['hit'] == true) return;
  await hostCall('sessionCache', {
    'action': 'put',
    'key': key,
    'expectedRevision': slot['revision'],
    'ttlSeconds': 5,
    'value': {'mid': mid, 'mixin': mixinKey, 'checkedAt': checkedAt},
  });
}

Future<bool> biliClaimPlaybackIdentity(Map p, Map? detail, Map session) async {
  final id = biliString(p['workId']), cid = biliString(p['assetId']);
  final mid = biliString(biliMap(session['credentials'])['userId']);
  if (p['preparePlayback'] != true || p['profileId'] != null || p['quality'] != null ||
      !id.startsWith('video:') || !biliBvid(id.substring(6)) || !biliId(cid) ||
      !biliId(mid) || biliReusablePlaybackDetail(detail, id, cid) == null) return false;
  final key = biliPlaybackIdentitySlot(id);
  final slot = biliMap(await hostCall('sessionCache', {'action': 'get', 'key': key}));
  final receipt = biliMap(slot['value']);
  final mixinKey = biliString(receipt['mixin']), checkedAt = receipt['checkedAt'];
  if (slot['hit'] != true || slot['revision'] is! int || receipt['mid'] != mid ||
      checkedAt is! int || !RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(mixinKey)) return false;
  // The executor binds the cache to the live credential generation. Only
  // one catalog with the accepted work and exact part can consume the proof.
  final used = biliMap(await hostCall('sessionCache', {
    'action': 'remove',
    'key': key,
    'expectedRevision': slot['revision'],
  }));
  if (used['stored'] != true) return false;
  final age = DateTime.now().millisecondsSinceEpoch - checkedAt;
  if (age < 0 || age >= biliPlaybackIdentityLifetimeMs) return false;
  session['_verifiedPlaybackMixin'] = mixinKey;
  return true;
}

String biliWbiMixin(Map nav) {
  final images = biliMap(nav['wbi_img']);
  String key(dynamic value) {
    final uri = Uri.tryParse(biliString(value));
    return uri == null || uri.pathSegments.isEmpty
        ? ''
        : uri.pathSegments.last.split('.').first;
  }

  final raw = key(images['img_url']) + key(images['sub_url']);
  if (raw.length < 64 || raw.length > 256) return '';
  final indices = [
    46,
    47,
    18,
    2,
    53,
    8,
    23,
    32,
    15,
    50,
    10,
    31,
    58,
    3,
    45,
    35,
    27,
    43,
    5,
    49,
    33,
    9,
    42,
    19,
    29,
    28,
    14,
    39,
    12,
    38,
    41,
    13,
  ];
  return indices.map((i) => raw[i]).join();
}

Future<Map> biliSignedQuery(
  Map query,
  Map session, {
  bool reuseGuestKey = false,
}) async {
  // Signed-in operations still validate login through nav. Share only signing
  // material across guest starts through the host's credential-bound cache.
  final share = reuseGuestKey &&
      biliString(biliMap(session['cookies'])['SESSDATA']).isEmpty &&
      biliString(biliMap(session['credentials'])['userId']).isEmpty;
  final slot = share
      ? biliMap(await hostCall('sessionCache', {
          'action': 'get',
          'key': biliPlaybackWbiCacheKey,
        }))
      : <String, dynamic>{};
  final cached = slot['hit'] == true ? biliString(slot['value']) : '';
  final keyPattern = RegExp(r'^[a-fA-F0-9]{32}$');
  late final String mixed;
  final verified = session['_verifiedPlaybackMixin'];
  if (verified is String) {
    mixed = verified;
  } else if (keyPattern.hasMatch(cached) && slot['revision'] is int) {
    mixed = cached;
    session['_wbiKeyRevision'] = slot['revision'];
  } else {
    final nav = await biliNav(session);
    if (biliFailed(nav)) return nav;
    mixed = biliWbiMixin(nav);
    if (mixed.isEmpty) return biliError('protocolError', 'plugin');
    if (share && nav['isLogin'] == false && slot['revision'] is int &&
        keyPattern.hasMatch(mixed)) {
      session['_wbiCandidate'] = {'value': mixed, 'revision': slot['revision']};
    }
  }
  final values = <String, dynamic>{
    ...query,
    'wts': '${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
  };
  for (final name in values.keys.toList())
    values[name] = biliString(values[name]).replaceAll(RegExp("[!'()*]"), '');
  final keys = values.keys.toList()..sort();
  final text = keys
      .map(
        (name) =>
            '${Uri.encodeComponent(name)}=${Uri.encodeComponent(biliString(values[name]))}',
      )
      .join('&');
  final digest = biliMap(
    await hostCall('crypto', {'kind': 'md5', 'text': text + mixed}),
  );
  return {...values, 'w_rid': digest['value']};
}

Future<void> biliRememberAcceptedWbiKey(Map session) async {
  final candidate = biliMap(session.remove('_wbiCandidate'));
  if (candidate.isEmpty) return;
  // A rejected or malformed playurl never seeds another interpreter call.
  await hostCall('sessionCache', {
    'action': 'put',
    'key': biliPlaybackWbiCacheKey,
    'expectedRevision': candidate['revision'],
    'ttlSeconds': 60,
    'value': candidate['value'],
  });
}

Future<void> biliForgetRejectedWbiKey(Map session) async {
  final revision = session['_wbiKeyRevision'];
  if (revision is! int) return;
  // Preserve the server's rejection and normal rate limit. The next start
  // reads fresh nav, without evicting a concurrently refreshed key.
  await hostCall('sessionCache', {
    'action': 'remove',
    'key': biliPlaybackWbiCacheKey,
    'expectedRevision': revision,
  });
}

Future<Map> biliCreatorInfo(String input, Map session) async {
  final parsed = biliInput(input);
  if (parsed['kind'] != 'creator') return biliError('queryError', 'query');
  final data = await biliRequest(
    '/x/web-interface/card',
    session,
    query: {'mid': parsed['id'], 'photo': 'true'},
  );
  if (biliFailed(data)) return data;
  final user = biliMap(data['card']);
  if (biliString(user['mid']) != parsed['id'])
    return biliError('protocolError', 'plugin');
  return {
    ...biliCreator(user),
    'pages': [
      {
        'id': 'posts',
        'operation': 'creatorWorks',
        'label': pluginTextFallback('creatorPosts'),
        'labelKey': 'creatorPosts',
      },
      {
        'id': 'following',
        'operation': 'creatorFollowing',
        'label': pluginTextFallback('creatorFollowing'),
        'labelKey': 'creatorFollowing',
        'placement': 'profile',
      },
      {
        'id': 'fans',
        'operation': 'creatorFans',
        'label': pluginTextFallback('creatorFans'),
        'labelKey': 'creatorFans',
        'placement': 'profile',
      },
      {
        'id': 'videos', 'operation': 'creatorVideos',
        'label': pluginTextFallback('searchVideo'), 'labelKey': 'searchVideo',
      },
    ],
  };
}

Future<Map> biliSearch(Map p, Map session) async {
  final input = biliString(p['query'] ?? p['input']).trim();
  if (input.isEmpty || input.length > 2048)
    return biliError('queryError', 'query');
  final parsed = biliInput(input);
  if (parsed['kind'] == 'season') {
    final id = biliString(parsed['id']);
    final season = await biliPgcSeasonData({'season_id': id}, session);
    if (biliFailed(season)) return season;
    if (biliString(season['season_id']) != id)
      return biliError('protocolError', 'plugin');
    return {
      'records': [{
        'id': 'season:$id', 'kind': 'orderedCollection',
        'title': biliString(season['title'] ?? id),
        'browseOperation': 'pgcSeason',
      }],
      'cursor': null,
    };
  }
  if (parsed['kind'] == 'work') {
    final work = await biliGetWork(biliString(parsed['id']), session);
    return biliFailed(work)
        ? work
        : {
            'items': [work],
            'cursor': null,
          };
  }
  if (parsed['kind'] == 'creator') {
    final creator = await biliCreatorInfo(input, session);
    return biliFailed(creator)
        ? creator
        : {
            'creators': [creator],
            'cursor': null,
          };
  }
  if (input.contains('://')) return biliError('queryError', 'query');
  final target = p['resultType'] ?? p['target'] ?? 'creators';
  if (target == 'works') return await biliWorkSearch(input, p, session);
  if (target != 'creators') return biliError('queryError', 'query');
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (page is! int || page < 1 || page > 1000)
    return biliError('queryError', 'query');
  final query = await biliSignedQuery({
    'search_type': 'bili_user',
    'keyword': input,
    'page': page,
    'page_size': 20,
  }, session);
  if (biliFailed(query)) return query;
  final data = await biliRequest(
    '/x/web-interface/search/type',
    session,
    query: query,
  );
  if (biliFailed(data)) return data;
  if (data['result'] is! List || data['numPages'] is! num)
    return biliError('protocolError', 'plugin');
  return {
    'creators': [
      for (final user in biliList(data['result']))
        if (biliCreator(biliMap(user)).isNotEmpty) biliCreator(biliMap(user)),
    ],
    'cursor': page < data['numPages'] ? {'page': page + 1} : null,
  };
}

String biliParagraphText(Map paragraph) {
  var result = '';
  for (final raw in biliList(biliMap(paragraph['text'])['nodes'])) {
    final node = biliMap(raw);
    result += biliString(
      biliMap(node['word'])['words'] ??
          biliMap(node['rich'])['text'] ??
          biliMap(node['user'])['name'] ??
          node['text'],
    );
  }
  return result;
}

Future<Map> biliGetWork(String id, Map session) async {
  if (id.startsWith('episode:'))
    return await biliEpisodeWork(id.substring(8), session);
  if (id.startsWith('video:'))
    return await biliVideoWork(id.substring(6), session);
  if (!biliId(id)) return biliError('queryError', 'query');
  final data = await biliRequest(
    '/x/polymer/web-dynamic/v1/opus/detail',
    session,
    query: {'id': id},
  );
  if (biliFailed(data)) return data;
  final item = biliMap(data['item']),
      basic = biliMap(biliMap(data['item'])['basic']);
  if (biliString(item['id_str']) != id || item['modules'] is! List)
    return biliError('contentError', 'content');
  if (basic['comment_type'] == 12)
    return biliError('unsupported', 'unsupported');
  final images = <String, dynamic>{};
  void addPics(dynamic pics) {
    for (final raw in biliList(pics)) {
      final image = biliImage(biliMap(raw));
      if (image.isNotEmpty && !images.containsKey(image['id']))
        images[biliString(image['id'])] = image;
    }
  }

  var title = '';
  final paragraphs = <String>[];
  Map author = {}, stat = {};
  for (final raw in biliList(item['modules'])) {
    final module = biliMap(raw), type = module['module_type'];
    if ([
      'MODULE_TYPE_BLOCKED',
      'MODULE_TYPE_PAYWALL',
      'MODULE_TYPE_ITEM_NULL',
    ].contains(type))
      return biliError('contentError', 'content');
    if (type == 'MODULE_TYPE_TOP')
      addPics(
        biliMap(
          biliMap(biliMap(module['module_top'])['display'])['album'],
        )['pics'],
      );
    if (type == 'MODULE_TYPE_TITLE')
      title = biliString(biliMap(module['module_title'])['text']);
    if (type == 'MODULE_TYPE_AUTHOR') author = biliMap(module['module_author']);
    if (type == 'MODULE_TYPE_STAT') stat = biliMap(module['module_stat']);
    if (type == 'MODULE_TYPE_CONTENT') {
      for (final paragraph in biliList(
        biliMap(module['module_content'])['paragraphs'],
      )) {
        final value = biliMap(paragraph),
            text = biliParagraphText(biliMap(paragraph));
        if (text.isNotEmpty) paragraphs.add(text);
        addPics(biliMap(value['pic'])['pics']);
      }
    }
  }
  if (images.isEmpty) return biliError('contentError', 'content');
  final creator = biliCreator(author, biliString(basic['uid']));
  if (creator.isEmpty) return biliError('protocolError', 'plugin');
  final body = paragraphs.join('\n');
  final like = biliMap(stat['like']);
  final favorite = biliMap(stat['favorite']);
  return {
    'id': id,
    'type': 'post',
    'title': title.isEmpty ? body : title,
    'titleIsDescription': title.isEmpty || title == body,
    'description': body,
    'descriptionHtml': biliHtml(body).replaceAll('\n', '<br>'),
    'pageUrl': 'https://www.bilibili.com/opus/$id',
    'creator': creator,
    'assets': images.values.toList(),
    'mediaComplete': true,
    'pageCount': images.length,
    'postedAt': biliPublished(author['pub_ts']),
    'isOriginal': true,
    if (basic['aigc'] == true) 'isAiGenerated': true,
    'stats': {
      if (like['count'] is num) 'likes': like['count'],
      if (favorite['count'] is num) 'bookmarks': favorite['count'],
      if (biliMap(stat['forward'])['count'] is num)
        'reposts': biliMap(stat['forward'])['count'],
      if (biliMap(stat['comment'])['count'] is num)
        'replies': biliMap(stat['comment'])['count'],
    },
    if (biliString(biliMap(session['cookies'])['SESSDATA']).isNotEmpty &&
        like['status'] is bool)
      'isLiked': like['status'],
    if (biliString(biliMap(session['cookies'])['SESSDATA']).isNotEmpty &&
        favorite['status'] is bool)
      'isBookmarked': favorite['status'],
    'extensions': {
      'bilibili': {
        'dynamicId': id,
        'commentId': basic['comment_id_str'],
        'commentType': basic['comment_type'],
      },
    },
  };
}

Future<Map> biliResolveMedia(Map p, Map session) async {
  final workId = biliString(p['workId']);
  if (workId.startsWith('video:') || workId.startsWith('episode:')) {
    if (p['selection'] == null) return biliError('unsupported', 'unsupported');
    return biliResolveDash(p, session);
  }
  final work = await biliGetWork(biliString(p['workId']), session);
  if (biliFailed(work)) return work;
  if (work['type'] == 'video') return biliError('unsupported', 'unsupported');
  final quality = biliString(p['quality'] ?? 'original');
  if (!['thumbnail', 'medium', 'large', 'original'].contains(quality))
    return biliError('queryError', 'query');
  final matches = biliList(work['assets'])
      .where((value) => biliMap(value)['id'] == (p['assetId'] ?? p['id']))
      .toList();
  if (matches.isEmpty) return biliError('contentError', 'content');
  final asset = biliMap(matches.first);
  return {
    'kind': 'http',
    'locator': asset['originalUrl'],
    'mimeType': asset['mimeType'],
    'quality': quality,
    'headers': {'Referer': 'https://www.bilibili.com/'},
  };
}

Map biliRepostContext(Map raw, bool reposted) {
  final outer = biliMap(raw['modules']);
  return {
    'isOriginal': !reposted,
    if (reposted) ...{
      'repostedBy': biliCreator(biliMap(outer['module_author'])),
      'repostText': biliString(biliMap(biliMap(outer['module_dynamic'])['desc'])['text']),
      if (biliId(biliString(raw['id_str']))) 'repostPageUrl': 'https://t.bilibili.com/${raw['id_str']}',
    },
  };
}

Map biliDynamic(Map raw, Map session) {
  var value = raw;
  final visited = <String>{};
  for (var depth = 0; value['type'] == 'DYNAMIC_TYPE_FORWARD'; depth++) {
    if (depth >= 4 || !visited.add(biliString(value['id_str']))) return {};
    value = biliMap(value['orig']);
  }
  if (['DYNAMIC_TYPE_AV', 'DYNAMIC_TYPE_PGC'].contains(value['type'])) {
    final work = biliDynamicVideo(value);
    return work.isEmpty ? {'_unknownDynamicVideo': true} : {
      ...work, ...biliRepostContext(raw, visited.isNotEmpty),
    };
  }
  if (value['type'] == 'DYNAMIC_TYPE_ARTICLE') return {};
  final modules = biliMap(value['modules']),
      dynamic = biliMap(biliMap(value['modules'])['module_dynamic']);
  final major = biliMap(dynamic['major']),
      draw = biliMap(biliMap(dynamic['major'])['draw']);
  final opus = biliMap(major['opus']);
  final complete = draw['items'] is List && biliList(draw['items']).isNotEmpty;
  final pictures = complete ? biliList(draw['items']) : biliList(opus['pics']);
  final assets = <String, dynamic>{};
  for (final pic in pictures) {
    final asset = biliImage(biliMap(pic), summary: !complete);
    if (asset.isNotEmpty && !assets.containsKey(asset['id']))
      assets[biliString(asset['id'])] = asset;
  }
  final id = biliString(value['id_str']);
  final author = biliMap(modules['module_author']),
      creator = biliCreator(biliMap(modules['module_author']));
  if (!biliId(id) || creator.isEmpty || assets.isEmpty) return {};
  final body = biliString(
    biliMap(dynamic['desc'])['text'] ?? biliMap(opus['summary'])['text'],
  );
  final title = biliString(opus['title']);
  final like = biliMap(biliMap(modules['module_stat'])['like']);
  return {
    'id': id,
    'type': 'post',
    'title': title.isEmpty ? body : title,
    'titleIsDescription': title.isEmpty || title == body,
    'description': body,
    'descriptionHtml': biliHtml(body).replaceAll('\n', '<br>'),
    'pageUrl': 'https://www.bilibili.com/opus/$id',
    'creator': creator,
    'assets': assets.values.toList(),
    'mediaComplete': complete,
    if (complete) 'pageCount': assets.length,
    'postedAt': biliPublished(author['pub_ts']),
    ...biliRepostContext(raw, visited.isNotEmpty),
    'stats': {if (like['count'] is num) 'likes': like['count']},
    if (biliString(biliMap(session['cookies'])['SESSDATA']).isNotEmpty &&
        like['status'] is bool)
      'isLiked': like['status'],
  };
}

Future<Map> biliFollowing(Map p, Map session) async {
  final filters = biliMap(p['filters']);
  final defaultDynamic = biliString(
    biliMap(session['_config'])['defaultDynamicFilter'],
  );
  final fallbackDynamic = ['all', 'images'].contains(defaultDynamic)
      ? defaultDynamic
      : 'all';
  final type = filters['dynamicType'] ?? p['dynamicType'] ?? fallbackDynamic;
  final hostMid = biliString(filters['hostMid'] ?? p['hostMid']).trim();
  if (!['all', 'images', 'video'].contains(type) ||
      hostMid.isNotEmpty && !biliId(hostMid)) {
    return biliError('queryError', 'query');
  }
  if (biliString(biliMap(session['cookies'])['SESSDATA']).isEmpty)
    return {
      'items': [],
      'cursor': null,
      'warning': pluginTextFallback('loginRequired'),
      'warningKey': 'loginRequired',
    };
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final cursor = biliMap(p['cursor']);
  final data = await biliRequest(
    '/x/polymer/web-dynamic/v1/feed/all',
    session,
    query: {
      'type': 'all',
      if (hostMid.isNotEmpty) 'host_mid': hostMid,
      if (cursor['offset'] != null) 'offset': cursor['offset'],
    },
  );
  if (biliFailed(data)) return data;
  if (data['items'] is! List || biliList(data['items']).length > 1000 || data['has_more'] is! bool)
    return biliError('protocolError', 'plugin');
  final works = <String, dynamic>{};
  final stripCreators = <Map>[];
  final stripSeen = <String>{};
  final collectStrip = cursor.isEmpty && hostMid.isEmpty;
  var unknownVideos = false;
  for (final raw in biliList(data['items'])) {
    final rawMap = biliMap(raw);
    if (collectStrip && stripCreators.length < 30) {
      final author = biliCreator(
        biliMap(biliMap(rawMap['modules'])['module_author']),
      );
      if (author.isNotEmpty && stripSeen.add(biliString(author['id']))) {
        stripCreators.add({...author, 'hasUpdate': true});
      }
    }
    final work = biliDynamic(rawMap, session);
    if (work['_unknownDynamicVideo'] == true) {
      unknownVideos = true;
      continue;
    }
    if (type == 'video' && work['type'] != 'video' ||
        type == 'images' && work['type'] != 'post') continue;
    if (work.isNotEmpty && !works.containsKey(work['id']))
      works[biliString(work['id'])] = work;
  }
  final offset = biliString(data['offset']);
  if (data['has_more'] == true &&
      (offset.isEmpty || offset == biliString(cursor['offset'])))
    return biliError('protocolError', 'pagination');
  return {
    'items': works.values.toList(),
    if (stripCreators.isNotEmpty) 'creatorStrip': stripCreators,
    'cursor': data['has_more'] == true ? {'offset': offset} : null,
    if (unknownVideos && type != 'images') ...{
      'warning': pluginTextFallback('dynamicVideoUnknown'), 'warningKey': 'dynamicVideoUnknown',
    },
  };
}

Future<Map> biliFollowingUsers(Map p, Map session) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (page is! int || page < 1 || page > 1000)
    return biliError('queryError', 'query');
  final data = await biliRequest(
    '/x/relation/followings',
    session,
    query: {'vmid': account['id'], 'pn': page, 'ps': 50},
  );
  if (biliFailed(data)) return data;
  if (data['list'] is! List || data['total'] is! num)
    return biliError('protocolError', 'plugin');
  return {
    'creators': [
      for (final raw in biliList(data['list']))
        if (biliCreator(biliMap(raw)).isNotEmpty)
          {...biliCreator(biliMap(raw)), 'isFollowed': true},
    ],
    'cursor': page * 50 < data['total'] ? {'page': page + 1} : null,
  };
}

Future<Map> biliFollowInfo(String id, Map session) async {
  if (!biliId(id)) return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final data = await biliRequest('/x/relation', session, query: {'fid': id});
  if (biliFailed(data)) return data;
  final attribute = data['attribute'];
  return {
    if ([0, 1].contains(data['special'])) 'isSpecial': data['special'] == 1,
    'followState': attribute == 128
        ? 'blocked'
        : [2, 6].contains(attribute)
        ? 'following'
        : attribute == 0
        ? 'none'
        : 'unknown',
    if ([0, 2, 6, 128].contains(attribute))
      'isFollowed': [2, 6].contains(attribute),
  };
}

Future<Map> biliMutation(String operation, Map p, Map session) async {
  final id = biliString(p['id']), desired = p['value'];
  if (!biliId(id) || desired is! bool) return biliError('queryError', 'query');
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final csrf = biliString(biliMap(session['credentials'])['csrfToken']);
  if (csrf.isEmpty ||
      csrf != biliString(biliMap(session['cookies'])['bili_jct']))
    return biliError('authError', 'auth');
  if (operation == 'follow' && account['id'] == id)
    return biliError('blocked', 'permission');
  final key = operation == 'like'
      ? 'isLiked'
      : operation == 'bookmark'
      ? 'isBookmarked'
      : 'isFollowed';
  Future<Map> read() async => operation != 'follow'
      ? await biliGetWork(id, session)
      : await biliFollowInfo(id, session);
  final before = await read();
  if (biliFailed(before)) return before;
  if (before[key] == desired)
    return {
      'confirmed': true,
      'writeStatus': 'notNeeded',
      key: desired,
      if (before['stats'] != null) 'stats': before['stats'],
    };
  if (before['followState'] == 'blocked')
    return biliError('blocked', 'permission');
  if (before[key] is! bool)
    return {
      'confirmed': false,
      'message': pluginTextFallback('unconfirmed'),
      'messageKey': 'unconfirmed',
    };
  final write = await biliRequest(
    operation == 'like'
        ? '/x/dynamic/feed/dyn/thumb'
        : operation == 'bookmark'
        ? '/x/community/cosmo/interface/simple_action'
        : '/x/relation/modify',
    session,
    query: operation != 'follow' ? {'csrf': csrf} : {},
    jsonBody: operation != 'follow',
    referer: operation == 'like'
        ? 'https://t.bilibili.com'
        : 'https://www.bilibili.com/',
    data: <String, dynamic>{
      if (operation == 'like') ...{
        'dyn_id_str': id,
        'up': desired ? 1 : 2,
        'spmid': '333.1365.0.0',
      },
      if (operation == 'follow') ...{
        'fid': id,
        'act': desired ? 1 : 2,
        're_src': 11,
        'csrf': csrf,
      },
      if (operation == 'bookmark') ...{
        'entity': {
          'object_id_str': id,
          'type': {'biz': 2},
        },
        'action': desired ? 3 : 4,
      },
    },
  );
  if (biliFailed(write) &&
      ['auth', 'verification_required', 'rate_limit'].contains(write['code']))
    return write;
  final after = await read();
  final confirmed = !biliFailed(after) && after[key] == desired;
  return {
    'confirmed': confirmed,
    'writeStatus': biliFailed(write) ? 'unconfirmed' : 'acknowledged',
    if (after[key] is bool) key: after[key],
    if (after['stats'] != null) 'stats': after['stats'],
    if (operation == 'follow' && after['followState'] != null)
      'followState': after['followState'],
    if (!confirmed) 'message': pluginTextFallback('unconfirmed'),
    if (!confirmed) 'messageKey': 'unconfirmed',
  };
}

Future<Map> biliAuthorWorks(Map p, Map session) async {
  final id = biliString(p['id'] ?? p['creatorId']);
  if (!biliId(id)) return biliError('queryError', 'query');
  final cursor = biliMap(p['cursor']);
  final data = await biliRequest(
    '/x/polymer/web-dynamic/v1/opus/feed/space',
    session,
    query: {
      'host_mid': id,
      'type': 'dynamic',
      if (cursor['offset'] != null) 'offset': cursor['offset'],
    },
  );
  if (biliFailed(data)) return data;
  if (data['items'] is! List || data['has_more'] is! bool)
    return biliError('protocolError', 'plugin');
  final items = [];
  for (final raw in biliList(data['items'])) {
    final value = biliMap(raw), opus = biliString(value['opus_id']);
    final image = biliImage(biliMap(value['cover']), summary: true);
    if (!biliId(opus) || image.isEmpty) continue;
    final text = biliString(value['content']);
    items.add({
      'id': opus,
      'type': 'post',
      'title': text,
      'description': text,
      'descriptionHtml': biliHtml(text),
      'titleIsDescription': true,
      'pageUrl': 'https://www.bilibili.com/opus/$opus',
      'creator': biliCreator(biliMap(value['author']), id),
      'assets': [image],
      'mediaComplete': false,
      'isOriginal': true,
    });
  }
  final offset = biliString(data['offset']);
  if (data['has_more'] == true &&
      (offset.isEmpty || offset == biliString(cursor['offset'])))
    return biliError('protocolError', 'pagination');
  return {
    'items': items,
    'cursor': data['has_more'] == true ? {'offset': offset} : null,
  };
}

Future<Map> biliOwnWorks(Map p, Map session) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  return biliAuthorWorks({...p, 'id': account['id']}, session);
}

Future<Map> biliFavoriteOpusPage(Map p, Map session) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return account;
  final page = biliMap(p['cursor'])['page'] ?? 1;
  if (page is! int || page < 1 || page > 1000)
    return biliError('queryError', 'query');
  final data = await biliRequest(
    '/x/polymer/web-dynamic/v1/opus/feed/fav',
    session,
    query: {'page': page, 'page_size': 10},
  );
  if (biliFailed(data)) return data;
  final more = data['has_more'];
  final rows = data['items'] == null && more == false ? [] : data['items'];
  if (rows is! List || more is! bool || more && page == 1000)
    return biliError('protocolError', 'plugin');
  return {'items': rows, 'cursor': more ? {'page': page + 1} : null};
}

Future<Map> biliBackupImageFavorites(Map p, Map session) async {
  final data = await biliFavoriteOpusPage(p, session);
  if (biliFailed(data)) return data;
  final items = <Map>[], seen = <String>{};
  for (final raw in biliList(data['items'])) {
    final row = biliMap(raw), id = biliString(biliMap(raw)['opus_id']);
    if (!biliId(id)) return biliError('protocolError', 'plugin');
    if (seen.add(id)) {
      items.add({
        'id': id,
        if (row['content'] is String) 'title': row['content'],
      });
    }
  }
  return {'items': items, 'cursor': data['cursor']};
}

Future<Map> biliFavorites(Map p, Map session) async {
  final data = await biliFavoriteOpusPage(p, session);
  if (biliFailed(data)) return data;
  final items = [], seen = <String>{};
  for (final raw in biliList(data['items'])) {
    final id = biliString(biliMap(raw)['opus_id']);
    if (!biliId(id) || !seen.add(id)) continue;
    final work = await biliGetWork(id, session);
    if (biliFailed(work)) {
      if (['unsupported', 'content'].contains(work['code'])) continue;
      return work;
    }
    items.add(work);
  }
  return {
    'items': items,
    'cursor': data['cursor'],
  };
}
