// Pure WebView-session Pixiv Web Ajax plugin (P1, 0.3.1 host-aligned full parity).
// Zero embedded OAuth client credentials or third-party app secrets.
Map<String, dynamic> pwMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List pwList(dynamic v) => v is List ? v : [];
String pwStr(dynamic v) => v == null ? '' : '$v';
int? pwInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return v is String ? int.tryParse(v) : null;
}

bool pwDigits(dynamic v) => RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(pwStr(v));

Map<String, dynamic> pwError(String code) => {
  '_error': pluginTextFallback(code),
  'messageKey': code,
  'code': code,
};

Map<String, dynamic> pwMessageError(String key, String code) => {
  '_error': pluginTextFallback(key),
  'messageKey': key,
  'code': code,
};

Map<String, dynamic> pwMediaHeaders() => {'Referer': 'https://www.pixiv.net/'};

Map<String, dynamic> pwMediaResource(
  String url, {
  String mimeType = 'image/jpeg',
}) => {
  'kind': 'http',
  'locator': url,
  'headers': pwMediaHeaders(),
  'mimeType': mimeType,
};

String pwUpgradeThumbUrl(String url) {
  if (url.contains('/c/250x250_80_a2/img-master/') &&
      url.endsWith('_square1200.jpg')) {
    return url
        .replaceFirst('/c/250x250_80_a2/img-master/', '/c/540x540_70/img-master/')
        .replaceFirst(RegExp(r'_square1200\.jpg$'), '_master1200.jpg');
  }
  return url;
}

String pwMimeFromUrl(String url) {
  final lower = url.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

Map<String, dynamic> pwCreatorRef({
  required String uid,
  required String name,
  String? avatar,
  String? background,
  String? bio,
  bool? isFollowed,
}) {
  final cleanName = name.isEmpty ? uid : name;
  return {
    'id': uid,
    'name': cleanName,
    'displayName': cleanName,
    'lookupKey': uid,
    'canonicalKey': 'pixiv:$uid',
    'identity': {'namespace': 'pixiv', 'id': uid, 'verified': true},
    'profileUrl': 'https://www.pixiv.net/users/$uid',
    'sourceUrl': 'https://www.pixiv.net/users/$uid',
    if (bio != null && bio.isNotEmpty) 'bio': bio,
    if (bio != null && bio.isNotEmpty) 'description': bio,
    if (avatar != null) 'avatarUrl': avatar,
    if (avatar != null)
      'avatarResource': pwMediaResource(avatar, mimeType: pwMimeFromUrl(avatar)),
    if (background != null) 'backgroundUrl': background,
    if (background != null)
      'backgroundResource': pwMediaResource(
        background,
        mimeType: pwMimeFromUrl(background),
      ),
    if (isFollowed != null) 'isFollowed': isFollowed,
    'accounts': [
      {
        'sourceId': 'pixiv-web',
        'id': uid,
        'name': cleanName,
        'lookupKey': uid,
        'url': 'https://www.pixiv.net/users/$uid',
      },
    ],
  };
}

Map<String, dynamic> pwAssetRecord({
  required String id,
  required String kind,
  required String preview,
  String? squareMedium,
  String? medium,
  String? large,
  String? original,
  int? width,
  int? height,
  String? mimeType,
}) {
  final effMedium = (medium != null && medium.isNotEmpty) ? medium : preview;
  final effLarge = (large != null && large.isNotEmpty) ? large : effMedium;
  final effMime = (mimeType != null && mimeType.isNotEmpty)
      ? mimeType
      : pwMimeFromUrl(original ?? effLarge);
  return {
    'id': id,
    'kind': kind,
    'previewUrl': preview,
    'thumbnailUrl': preview,
    if (squareMedium != null && squareMedium.isNotEmpty)
      'squareMediumUrl': squareMedium,
    'mediumUrl': effMedium,
    'largeUrl': effLarge,
    if (original != null && original.isNotEmpty) 'originalUrl': original,
    if (width != null) 'width': width,
    if (height != null) 'height': height,
    'mimeType': effMime,
    'thumbnailResource': pwMediaResource(
      preview,
      mimeType: pwMimeFromUrl(preview),
    ),
  };
}

List<String> _pwActiveMediaMirrors = const [];

bool pwMatchesMediaMirror(String host) {
  final lower = host.toLowerCase();
  for (final pattern in _pwActiveMediaMirrors) {
    if (pattern.startsWith('*.')) {
      final suffix = pattern.substring(1);
      if (lower.endsWith(suffix) && lower.length > suffix.length) return true;
    } else if (pattern == lower) {
      return true;
    }
  }
  return false;
}

String? pwPreferredExactMirror() {
  for (final pattern in _pwActiveMediaMirrors) {
    if (!pattern.startsWith('*.') && pattern.isNotEmpty) return pattern;
  }
  return null;
}

String? pwPximgUrl(dynamic raw) {
  final text = pwStr(raw).trim();
  if (text.isEmpty || text.length > 1024) return null;
  final uri = Uri.tryParse(text);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.port != 443 ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      (!uri.host.endsWith('.pximg.net') && !pwMatchesMediaMirror(uri.host))) {
    return null;
  }
  if (uri.host == 'i.pximg.net') {
    final mirror = pwPreferredExactMirror();
    if (mirror != null) {
      return uri.replace(host: mirror).toString();
    }
  }
  return uri.toString();
}

String? pwSafeHttpUrl(dynamic raw) {
  final text = pwStr(raw).trim();
  if (text.isEmpty || text.length > 1024) return null;
  final uri = Uri.tryParse(text);
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri.toString();
}

String? pwWorkIdFrom(String value) {
  final trimmed = value.trim();
  if (pwDigits(trimmed)) return trimmed;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !['www.pixiv.net', 'pixiv.net'].contains(uri.host)) {
    return null;
  }
  final m = RegExp(r'/(?:[a-z-]+/)?artworks/([1-9][0-9]{0,18})').firstMatch(uri.path);
  if (m != null) return m.group(1);
  if (uri.path.endsWith('/member_illust.php')) {
    final id = pwStr(uri.queryParameters['illust_id']);
    if (pwDigits(id)) return id;
  }
  return null;
}

String? pwUserIdFrom(String value) {
  final trimmed = value.trim();
  if (pwDigits(trimmed)) return trimmed;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !['www.pixiv.net', 'pixiv.net'].contains(uri.host)) {
    return null;
  }
  final m = RegExp(r'/(?:[a-z-]+/)?(?:users|u)/([1-9][0-9]{0,18})').firstMatch(uri.path);
  if (m != null) return m.group(1);
  if (uri.path.endsWith('/member.php')) {
    final id = pwStr(uri.queryParameters['id']);
    if (pwDigits(id)) return id;
  }
  return null;
}

Map<String, dynamic> pwFilterCookies(dynamic raw) {
  final out = <String, dynamic>{};
  final map = pwMap(raw);
  for (final key in ['PHPSESSID', 'device_token', 'p_ab_id', 'p_ab_id_2']) {
    final val = pwStr(map[key]).trim();
    if (val.isNotEmpty &&
        val.length <= 2048 &&
        !RegExp(r'[\x00-\x20\x7f;,]').hasMatch(val)) {
      out[key] = val;
    }
  }
  return out;
}

Map<String, dynamic> pwParseCookieHeader(String raw) {
  final parsed = <String, dynamic>{};
  for (final part in raw.split(';')) {
    final idx = part.indexOf('=');
    if (idx <= 0) continue;
    final key = part.substring(0, idx).trim();
    final value = part.substring(idx + 1).trim();
    if (key.isNotEmpty && value.isNotEmpty) parsed[key] = value;
  }
  return pwFilterCookies(parsed);
}

String pwCookieHeader(Map cookies) =>
    cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

String pwExtractUserIdFromSession(String phpsessid) {
  final match = RegExp(r'^([1-9][0-9]{0,18})_').firstMatch(phpsessid);
  return match == null ? '' : (match.group(1) ?? '');
}

String pwExtractCsrfToken(dynamic raw) {
  final text = pwStr(raw);
  final patterns = [
    RegExp(r'"token"\s*:\s*"([a-f0-9]{32,128})"'),
    RegExp(r'\\"token\\"\s*:\s*\\"([a-f0-9]{32,128})\\"'),
    RegExp(r'&quot;token&quot;\s*:\s*&quot;([a-f0-9]{32,128})&quot;'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(text);
    if (m != null && (m.group(1) ?? '').isNotEmpty) return m.group(1)!;
  }
  return '';
}

Future<Map<String, dynamic>> pwSession() async {
  final creds = pwMap(await hostCall('credentials', {}));
  Map<String, dynamic> cookies = {};
  final raw = pwStr(creds['authToken']);
  if (raw.isNotEmpty) {
    try {
      cookies = pwFilterCookies(jsonDecode(raw));
    } catch (_) {
      cookies = {};
    }
  }
  final phpsessid = pwStr(cookies['PHPSESSID']);
  final userId = pwStr(creds['userId']).isNotEmpty
      ? pwStr(creds['userId'])
      : pwExtractUserIdFromSession(phpsessid);
  return {
    'cookies': cookies,
    'loggedIn': phpsessid.isNotEmpty,
    'userId': userId,
    'csrfToken': pwStr(creds['csrfToken']),
    'accountName': pwStr(creds['accountName']),
    'premium': creds['accountTier'] == 'premium',
  };
}

Future<Map<String, dynamic>> pwHttp(
  String path,
  Map session, {
  String method = 'GET',
  Map query = const {},
  dynamic data,
  String? contentType,
  bool includeCsrf = false,
  String responseType = 'json',
}) async {
  final cookies = pwMap(session['cookies']);
  final headers = <String, dynamic>{
    'Accept': responseType == 'json' ? 'application/json' : 'text/html',
    'Referer': 'https://www.pixiv.net/',
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140.0.0.0 Safari/537.36',
    if (cookies.isNotEmpty) 'Cookie': pwCookieHeader(cookies),
    if (includeCsrf && pwStr(session['csrfToken']).isNotEmpty)
      'x-csrf-token': pwStr(session['csrfToken']),
  };
  final res = pwMap(
    await hostCall('http', {
      'method': method,
      'url': 'https://www.pixiv.net$path',
      if (query.isNotEmpty) 'query': query,
      if (data != null) 'data': data,
      if (contentType != null) 'contentType': contentType,
      'headers': headers,
      'responseType': responseType,
      'allowHttpErrors': true,
      'redirectPolicy': 'reject',
      'minimumIntervalMs': 350,
    }),
  );
  final status = res['status'];
  if (status == 401 || status == 403) return pwError('auth');
  if (status == 404) return pwError('not_found');
  if (status == 429) return pwError('rate_limited');
  if (status is int && status >= 300 && status < 400) return pwError('blocked');
  if (status != 200) return pwError('network');
  return res;
}

String? pwRating(int xRestrict) {
  if (xRestrict >= 2) return 'r18g';
  if (xRestrict == 1) return 'r18';
  return null;
}

bool pwAllowedByConfig(Map work, Map config, {required bool isSearch}) {
  if (config['hideRestrictedWorks'] == true &&
      work['rating'] != null &&
      work['rating'] != 'g' &&
      work['rating'] != 'safe' &&
      work['rating'] != 'general') {
    return false;
  }
  final aiPolicy = pwStr(config['aiWorkPolicy']);
  final isAi = work['isAiGenerated'] == true;
  if (isAi &&
      (aiPolicy == 'hideAll' || (aiPolicy == 'hideSearch' && isSearch))) {
    return false;
  }
  return true;
}

List<Map<String, dynamic>> pwTagsFrom(dynamic rawTags, [Map? tagTranslation]) {
  final out = <Map<String, dynamic>>[];
  final translations = pwMap(tagTranslation);
  for (final t in pwList(rawTags).take(60)) {
    if (t is Map) {
      final name = pwStr(t['tag'] ?? t['name']).trim();
      if (name.isEmpty) continue;
      final trMap = pwMap(t['translation']);
      final translated = pwStr(
        trMap['zh'] ?? trMap['en'] ?? t['translated_name'] ?? pwMap(translations[name])['zh'] ?? pwMap(translations[name])['en'],
      ).trim();
      out.add({
        'name': name,
        if (translated.isNotEmpty) 'translatedName': translated,
        if (translated.isNotEmpty) 'category': translated,
      });
    } else {
      final name = pwStr(t).trim();
      if (name.isEmpty) continue;
      final translated = pwStr(
        pwMap(translations[name])['zh'] ?? pwMap(translations[name])['en'],
      ).trim();
      out.add({
        'name': name,
        if (translated.isNotEmpty) 'translatedName': translated,
        if (translated.isNotEmpty) 'category': translated,
      });
    }
  }
  return out;
}

Map<String, dynamic>? pwWorkFromAjaxSummary(dynamic raw, [Map? tagTranslation]) {
  final m = pwMap(raw);
  final id = pwStr(m['id'] ?? m['illustId']);
  if (!pwDigits(id)) return null;
  final urls = pwMap(m['urls']);
  final rawThumb = pwPximgUrl(
    urls['small'] ?? m['url'] ?? urls['thumb'] ?? urls['mini'],
  );
  if (rawThumb == null) return null;
  final square = pwPximgUrl(urls['thumb'] ?? m['url']) ?? rawThumb;
  final preview = pwPximgUrl(urls['small']) ?? pwUpgradeThumbUrl(rawThumb);
  final medium = pwPximgUrl(urls['small']) ?? preview;
  final large = pwPximgUrl(urls['regular']) ?? medium;
  final original = pwPximgUrl(urls['original']);
  final xRestrict = pwInt(m['xRestrict']) ?? 0;
  final aiType = pwInt(m['aiType']) ?? 0;
  final uid = pwStr(m['userId']);
  final uname = pwStr(m['userName']);
  final avatar = pwPximgUrl(m['profileImageUrl']);
  final rawTags = m['tags'] is Map ? pwMap(m['tags'])['tags'] : m['tags'];
  final tags = pwTagsFrom(rawTags, tagTranslation);
  final pageCount = (pwInt(m['pageCount']) ?? 1) > 0 ? (pwInt(m['pageCount']) ?? 1) : 1;
  final illustType = pwInt(m['illustType']) ?? 0;
  final workType = illustType == 2
      ? 'ugoira'
      : (illustType == 1 ? 'manga' : 'illust');
  final bookmarkCount = pwInt(m['bookmarkCount']);
  final viewCount = pwInt(m['viewCount']);
  final commentCount = pwInt(m['commentCount']);
  final seriesNav = pwMap(m['seriesNavData']);
  final rating = pwRating(xRestrict);
  final assetId = pageCount > 1 ? '$id-0' : id;
  return {
    'id': id,
    'sourceWorkId': id,
    'type': workType,
    'mediaComplete': false,
    'title': pwStr(m['title']).isEmpty ? 'Pixiv #$id' : pwStr(m['title']),
    if (rating != null) 'rating': rating,
    'isAiGenerated': aiType == 2,
    'pageCount': pageCount,
    'pageUrl': 'https://www.pixiv.net/artworks/$id',
    if (pwStr(m['createDate']).isNotEmpty) 'postedAt': pwStr(m['createDate']),
    if (pwStr(m['description']).isNotEmpty) 'description': pwStr(m['description']),
    if (bookmarkCount != null || viewCount != null)
      'stats': {
        if (bookmarkCount != null) 'bookmarks': bookmarkCount,
        if (viewCount != null) 'views': viewCount,
      },
    if (commentCount != null) 'totalComments': commentCount,
    if (seriesNav.isNotEmpty && pwStr(seriesNav['seriesId']).isNotEmpty)
      'series': {
        'id': pwStr(seriesNav['seriesId']),
        'title': pwStr(seriesNav['title']).isEmpty
            ? pluginTextFallback('pixivSeries')
            : pwStr(seriesNav['title']),
      },
    if (pwDigits(uid))
      'creator': pwCreatorRef(uid: uid, name: uname, avatar: avatar),
    if (pwDigits(uid)) 'canonicalCreatorKey': 'pixiv:$uid',
    'tags': tags,
    'isFavorite': m['bookmarkData'] is Map,
    'isFavorited': m['bookmarkData'] is Map,
    'assets': [
      pwAssetRecord(
        id: assetId,
        kind: illustType == 2 ? 'ugoira' : 'image',
        preview: preview,
        squareMedium: square,
        medium: medium,
        large: large,
        original: original,
        width: pwInt(m['width']),
        height: pwInt(m['height']),
      ),
    ],
  };
}

Map<String, dynamic>? pwWorkFromRankingRow(dynamic raw) {
  final m = pwMap(raw);
  final id = pwStr(m['illust_id']);
  if (!pwDigits(id)) return null;
  final thumb = pwPximgUrl(m['url']);
  if (thumb == null) return null;
  final uid = pwStr(m['user_id']);
  final uname = pwStr(m['user_name']);
  final avatar = pwPximgUrl(m['profile_img']);
  final contentType = pwMap(m['illust_content_type']);
  final sexual = pwInt(contentType['sexual']) ?? 0;
  final rating = sexual >= 2 ? 'r18g' : (sexual == 1 ? 'r18' : null);
  final aiType = pwInt(m['illust_ai_type']) ?? 0;
  final illustType = pwStr(m['illust_type']);
  final workType = illustType == '2'
      ? 'ugoira'
      : (illustType == '1' ? 'manga' : 'illust');
  final pageCount = (pwInt(m['illust_page_count']) ?? 1) > 0
      ? (pwInt(m['illust_page_count']) ?? 1)
      : 1;
  final assetId = pageCount > 1 ? '$id-0' : id;
  return {
    'id': id,
    'sourceWorkId': id,
    'type': workType,
    'mediaComplete': false,
    'title': pwStr(m['title']).isEmpty ? 'Pixiv #$id' : pwStr(m['title']),
    if (rating != null) 'rating': rating,
    'isAiGenerated': aiType == 2,
    'pageCount': pageCount,
    'pageUrl': 'https://www.pixiv.net/artworks/$id',
    if (pwStr(m['date']).isNotEmpty) 'postedAt': pwStr(m['date']),
    if (pwInt(m['view_count']) != null || pwInt(m['rating_count']) != null)
      'stats': {
        if (pwInt(m['rating_count']) != null) 'bookmarks': pwInt(m['rating_count']),
        if (pwInt(m['view_count']) != null) 'views': pwInt(m['view_count']),
      },
    if (pwDigits(uid))
      'creator': pwCreatorRef(uid: uid, name: uname, avatar: avatar),
    if (pwDigits(uid)) 'canonicalCreatorKey': 'pixiv:$uid',
    'tags': pwTagsFrom(m['tags']),
    'isFavorite': m['is_bookmarked'] == true,
    'isFavorited': m['is_bookmarked'] == true,
    'assets': [
      pwAssetRecord(
        id: assetId,
        kind: illustType == '2' ? 'ugoira' : 'image',
        preview: thumb,
        squareMedium: thumb,
        medium: thumb,
        large: thumb,
        width: pwInt(m['width']),
        height: pwInt(m['height']),
      ),
    ],
  };
}

List<Map<String, dynamic>> pwCommentEmojis() {
  final groups = [
    {'start': 101, 'names': ['normal', 'surprise', 'serious', 'heaven', 'happy', 'excited', 'sing', 'cry']},
    {'start': 201, 'names': ['normal2', 'shame2', 'love2', 'interesting2', 'blush2', 'fire2', 'angry2', 'shine2', 'panic2']},
    {'start': 301, 'names': ['normal3', 'satisfaction3', 'surprise3', 'smile3', 'shock3', 'gaze3', 'wink3', 'happy3', 'excited3', 'love3']},
    {'start': 401, 'names': ['normal4', 'surprise4', 'serious4', 'love4', 'shine4', 'sweat4', 'shame4', 'sleep4']},
    {'start': 501, 'names': ['heart', 'teardrop', 'star']},
  ];
  final result = <Map<String, dynamic>>[];
  for (final group in groups) {
    final start = group['start'] as int;
    final names = group['names'] as List;
    for (var i = 0; i < names.length; i++) {
      final id = start + i;
      result.add({
        'id': '$id',
        'token': '(${names[i]})',
        'resource': {
          'kind': 'http',
          'locator': 'https://s.pximg.net/common/images/emoji/$id.png',
          'headers': pwMediaHeaders(),
        },
      });
    }
  }
  return result;
}

String pwNormalizeRankingMode(String raw) {
  final map = {
    'day': 'daily',
    'daily': 'daily',
    'week': 'weekly',
    'weekly': 'weekly',
    'month': 'monthly',
    'monthly': 'monthly',
    'day_male': 'male',
    'male': 'male',
    'day_female': 'female',
    'female': 'female',
    'week_original': 'original',
    'original': 'original',
    'week_rookie': 'rookie',
    'rookie': 'rookie',
    'day_ai': 'daily_ai',
    'daily_ai': 'daily_ai',
    'day_r18': 'daily_r18',
    'daily_r18': 'daily_r18',
    'week_r18': 'weekly_r18',
    'weekly_r18': 'weekly_r18',
    'day_male_r18': 'male_r18',
    'male_r18': 'male_r18',
    'day_female_r18': 'female_r18',
    'female_r18': 'female_r18',
    'week_r18g': 'r18g',
    'r18g': 'r18g',
    'day_r18_ai': 'daily_r18_ai',
    'daily_r18_ai': 'daily_r18_ai',
  };
  return map[raw] ?? '';
}

bool pwIsRestrictedRanking(String mode) =>
    mode.contains('r18');

String pwNormalizeSearchTarget(String raw) {
  if (raw == 'exact_match_for_tags' || raw == 's_tag_full') return 's_tag_full';
  if (raw == 'title_and_caption' || raw == 's_tc') return 's_tc';
  return 's_tag';
}

String pwNormalizeSearchSort(String raw) {
  final map = {
    'date_desc': 'date_d',
    'date_d': 'date_d',
    'date_asc': 'date',
    'date': 'date',
    'popular_desc': 'popular_d',
    'popular_d': 'popular_d',
    'popular_male_desc': 'popular_male_d',
    'popular_male_d': 'popular_male_d',
    'popular_female_desc': 'popular_female_d',
    'popular_female_d': 'popular_female_d',
    'popular_preview': 'popular_preview',
  };
  return map[raw] ?? '';
}

List<Map<String, dynamic>> pwBrowseSpecs(bool premium) {
  final privacy = {
    'key': 'restrict',
    'type': 'select',
    'label': '可见性',
    'labelKey': 'visibility',
    'default': 'public',
    'options': [
      {'value': 'public', 'label': '公开', 'labelKey': 'public'},
      {'value': 'private', 'label': '私密', 'labelKey': 'private'},
    ],
  };
  final target = {
    'key': 'target',
    'type': 'select',
    'label': '匹配方式',
    'labelKey': 'matchMode',
    'default': 'partial_match_for_tags',
    'options': [
      {'value': 'partial_match_for_tags', 'label': '标签部分匹配', 'labelKey': 'targetPartial'},
      {'value': 'exact_match_for_tags', 'label': '标签精确匹配', 'labelKey': 'targetExact'},
      {'value': 'title_and_caption', 'label': '标题与简介', 'labelKey': 'targetTitle'},
    ],
  };
  final searchFilters = <Map<String, dynamic>>[
    {
      'key': 'resultType',
      'type': 'select',
      'label': '搜索对象',
      'labelKey': 'searchTarget',
      'default': 'works',
      'options': [
        {'value': 'works', 'label': '作品', 'labelKey': 'work'},
        {'value': 'creators', 'label': '作者', 'labelKey': 'creator'},
      ],
    },
    {...target, 'when': {'resultType': 'works'}},
    {
      'key': 'start_date',
      'type': 'date',
      'label': '开始日期',
      'labelKey': 'startDate',
      'rangeEnd': 'end_date',
      'when': {'resultType': 'works'},
      'presets': [
        {'days': 1, 'label': '一天', 'labelKey': 'oneDay'},
        {'days': 7, 'label': '一周', 'labelKey': 'oneWeek'},
        {'days': 30, 'label': '一月', 'labelKey': 'oneMonth'},
        {'days': 180, 'label': '半年', 'labelKey': 'sixMonths'},
        {'days': 365, 'label': '一年', 'labelKey': 'oneYear'},
      ],
    },
    {
      'key': 'end_date',
      'type': 'date',
      'label': '结束日期',
      'labelKey': 'endDate',
      'when': {'resultType': 'works'},
    },
    {
      'key': 'bookmark_num_min',
      'type': 'number',
      'label': '最少收藏数',
      'labelKey': 'minBookmarks',
      'when': {'resultType': 'works'},
    },
    {
      'key': 'bookmark_num_max',
      'type': 'number',
      'label': '最多收藏数',
      'labelKey': 'maxBookmarks',
      'when': {'resultType': 'works'},
    },
    {
      'key': 'search_ai_type',
      'type': 'select',
      'label': 'AI 作品',
      'labelKey': 'aiWorks',
      'default': '0',
      'when': {'resultType': 'works'},
      'options': [
        {'value': '0', 'label': '允许', 'labelKey': 'allow'},
        {'value': '1', 'label': '隐藏', 'labelKey': 'hide'},
      ],
    },
  ];
  final searchSorts = <Map<String, dynamic>>[
    {
      'value': 'date_desc',
      'reverse': 'date_asc',
      'label': '发布时间',
      'labelKey': 'publicationTime',
      'when': {'resultType': 'works'},
    },
    if (premium)
      {
        'value': 'popular_desc',
        'label': '人气',
        'labelKey': 'popular',
        'when': {'resultType': 'works'},
      },
    if (premium)
      {
        'value': 'popular_male_desc',
        'label': '男性人气',
        'labelKey': 'popularWithMen',
        'when': {'resultType': 'works'},
      },
    if (premium)
      {
        'value': 'popular_female_desc',
        'label': '女性人气',
        'labelKey': 'popularWithWomen',
        'when': {'resultType': 'works'},
      },
    if (!premium)
      {
        'value': 'popular_preview',
        'label': '人气预览（独立结果，不应用其他筛选）',
        'labelKey': 'popularPreview',
        'when': {'resultType': 'works'},
      },
  ];
  return [
    {'entry': 'home'},
    {'entry': 'manga'},
    {
      'entry': 'ranking',
      'defaults': {'sort': 'daily'},
      'filters': [
        {
          'key': 'date',
          'type': 'date',
          'label': '排行日期',
          'labelKey': 'rankingDate',
        },
      ],
      'sorts': [
        {'value': 'daily', 'label': '每日', 'labelKey': 'daily'},
        {'value': 'weekly', 'label': '每周', 'labelKey': 'weekly'},
        {'value': 'monthly', 'label': '每月', 'labelKey': 'monthly'},
        {'value': 'male', 'label': '男性向', 'labelKey': 'forMen'},
        {'value': 'female', 'label': '女性向', 'labelKey': 'forWomen'},
        {'value': 'original', 'label': '原创', 'labelKey': 'originalWorks'},
        {'value': 'rookie', 'label': '新人', 'labelKey': 'rookies'},
        {'value': 'daily_ai', 'label': 'AI', 'labelKey': 'rankingAi'},
        {'value': 'daily_r18', 'label': 'R18 每日', 'labelKey': 'r18Daily'},
        {'value': 'weekly_r18', 'label': 'R18 每周', 'labelKey': 'r18Weekly'},
        {'value': 'male_r18', 'label': 'R18 男性向', 'labelKey': 'r18Male'},
        {'value': 'female_r18', 'label': 'R18 女性向', 'labelKey': 'r18Female'},
        {'value': 'r18g', 'label': 'R18G 每周', 'labelKey': 'r18gWeekly'},
        {'value': 'daily_r18_ai', 'label': 'R18 AI', 'labelKey': 'rankingAiRestricted'},
      ],
    },
    {
      'entry': 'favorites',
      'refreshOn': ['favorite', 'editFavorite'],
      'filters': [
        privacy,
        {'key': 'tag', 'label': '收藏标签', 'labelKey': 'favoriteTags'},
      ],
    },
    {
      'entry': 'following',
      'refreshOn': ['follow', 'editFollow'],
      'filters': [
        {
          'key': 'restrict',
          'type': 'select',
          'label': '关注范围',
          'labelKey': 'followScope',
          'default': 'all',
          'options': [
            {'value': 'all', 'label': '全部', 'labelKey': 'all'},
            {'value': 'public', 'label': '公开关注', 'labelKey': 'publicFollows'},
            {'value': 'private', 'label': '私密关注', 'labelKey': 'privateFollows'},
          ],
        },
      ],
    },
    {
      'operation': 'search',
      'defaults': {'sort': 'date_desc'},
      'filters': searchFilters,
      'sorts': searchSorts,
    },
    {
      'operation': 'creatorWorks',
      'filters': [
        {
          'key': 'type',
          'type': 'select',
          'label': '作品类型',
          'labelKey': 'workType',
          'default': 'illust',
          'options': [
            {'value': 'illust', 'label': '插画', 'labelKey': 'illustrations'},
            {'value': 'manga', 'label': '漫画', 'labelKey': 'manga'},
          ],
        },
      ],
    },
    {
      'operation': 'creatorBookmarks',
      'refreshOn': ['favorite', 'editFavorite'],
      'filters': [
        {'key': 'tag', 'label': '收藏标签', 'labelKey': 'favoriteTags'},
      ],
    },
    {
      'operation': 'followingCreators',
      'refreshOn': ['follow', 'editFollow'],
      'filters': [privacy],
    },
    {
      'operation': 'bookmarkTags',
      'refreshOn': ['favorite', 'editFavorite'],
      'filters': [privacy],
    },
    {'operation': 'series'},
    {'operation': 'related'},
    {'operation': 'watchlist', 'refreshOn': ['watchSeries']},
  ];
}

Map<String, dynamic> pwDescribe(bool premium, {bool loggedIn = false}) => {
  'creatorIntegration': {
    'inputs': [
      {'type': 'creator', 'kind': 'numeric'},
      {'type': 'creator', 'kind': 'url', 'hosts': ['pixiv.net', 'www.pixiv.net'], 'pathMarker': 'users'},
      {'type': 'creator', 'kind': 'url', 'hosts': ['pixiv.net', 'www.pixiv.net'], 'pathMarker': 'u'},
      {'type': 'creator', 'kind': 'url', 'hosts': ['pixiv.net', 'www.pixiv.net'], 'queryKey': 'id', 'paths': ['/member.php']},
    ],
    'streams': [
      {
        'id': 'illust',
        'label': '插画',
        'labelKey': 'illustrations',
        'operation': 'creatorWorks',
        'backgroundCheck': true,
        'timestampKind': 'published',
        'parameters': {'type': 'illust'},
      },
      {
        'id': 'manga',
        'label': '漫画',
        'labelKey': 'manga',
        'operation': 'creatorWorks',
        'backgroundCheck': true,
        'timestampKind': 'published',
        'parameters': {'type': 'manga'},
      },
    ],
  },
  'operations': [
    'browse',
    'search',
    'searchSuggestions',
    'getWork',
    'resolveMedia',
    'creator',
    'creatorWorks',
    'creatorBookmarks',
    'favorite',
    'editFavorite',
    'bookmarkInfo',
    'bookmarkTags',
    'follow',
    'editFollow',
    'followInfo',
    'related',
    'series',
    'watchlist',
    'watchSeries',
    'comments',
    'commentReplies',
    'sendComment',
    'recommendedCreators',
    'followingCreators',
    'trendingTags',
    'articles',
    'article',
    'creatorCollections',
    'collection',
    'resolveCreator',
    'beginAuth',
    'completeAuth',
    'accountInfo',
    'signOut',
  ],
  'entries': [
    {'id': 'articles', 'label': '特辑', 'labelKey': 'features', 'operation': 'articles'},
    {'id': 'home', 'label': '插画推荐', 'labelKey': 'recommendedIllustrations', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'manga', 'label': '漫画推荐', 'labelKey': 'recommendedManga', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'recommendedCreators', 'label': '推荐作者', 'labelKey': 'recommendedCreators', 'operation': 'recommendedCreators'},
    {'id': 'watchlist', 'label': '系列追更', 'labelKey': 'followSeriesUpdates', 'operation': 'watchlist'},
    {'id': 'bookmarkTags', 'label': '收藏标签', 'labelKey': 'favoriteTags', 'operation': 'bookmarkTags'},
    {'id': 'following', 'label': '关注新作', 'labelKey': 'following', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'ranking', 'label': '排行', 'labelKey': 'ranking', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'favorites', 'label': '收藏', 'labelKey': 'favorites', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'followingCreators', 'label': '关注用户', 'labelKey': 'followingUsers', 'operation': 'followingCreators'},
    {'id': 'trendingTags', 'label': '热门标签', 'labelKey': 'popularTags', 'operation': 'trendingTags'},
  ],
  'presentation': {
    'chrome': {
      'headerStyle': 'largeCollapsible',
      'floatingNav': false,
      'searchBarStyle': 'pill',
      'browseTabsStyle': 'swipeableTabs',
    },
    'workDetail': {'preset': 'standard'},
    'actionPolicy': {
      'primaryOrder': ['favorite', 'download', 'host-star', 'host-import'],
    },
  },
  'navigation': {
    'startDestination': loggedIn ? 'home' : 'discover',
    'destinations': [
      {
        'id': 'home',
        'label': '推荐',
        'labelKey': 'recommended',
        'icon': 'home',
        'entries': ['home', 'manga', 'recommendedCreators'],
      },
      {
        'id': 'discover',
        'label': '发现',
        'labelKey': 'discover',
        'icon': 'discover',
        'entries': ['ranking', 'trendingTags', 'articles'],
      },
      {
        'id': 'following',
        'section': 'activity',
        'label': '关注新作',
        'labelKey': 'following',
        'icon': 'following',
        'entries': ['following', 'watchlist'],
      },
      {
        'id': 'followingCreators',
        'section': 'activity',
        'label': '关注用户',
        'labelKey': 'followingUsers',
        'icon': 'people',
        'entries': ['followingCreators'],
      },
      {
        'id': 'favorites',
        'section': 'personal',
        'label': '收藏',
        'labelKey': 'favorites',
        'icon': 'favorites',
        'entries': ['favorites', 'bookmarkTags'],
      },
      {
        'id': 'settings',
        'label': '设置',
        'labelKey': 'settings',
        'icon': 'settings',
        'kind': 'settings',
      },
    ],
  },
  'browseSpecs': pwBrowseSpecs(premium),
  'commentEmojis': pwCommentEmojis(),
  'searchHints': [
    for (final count in [100, 500, 1000, 5000, 10000])
      {
        'label': '$count 收藏',
        'labelKey': 'favoritesHint',
        'labelArgs': {'p0': count},
        'suffix': '${count}users入り',
      },
  ],
  'search': {
    'defaultEntry': 'ranking',
    'suggestions': true,
    'scope': pluginTextFallback('scope'),
    'scopeKey': 'scope',
    'urlQueries': [
      for (final locale in [
        '', 'en', 'ja', 'zh', 'zh-cn', 'zh-tw', 'ko',
        'de', 'fr', 'es', 'it', 'pt', 'ru', 'th',
      ])
        {
          'object': 'works',
          'hosts': ['www.pixiv.net', 'pixiv.net'],
          'pathPrefix': '/${locale.isEmpty ? '' : '$locale/'}collections/',
        },
    ],
    'targets': [
      {'id': 'works', 'label': '作品', 'labelKey': 'work', 'parameters': {'resultType': 'works'}},
      {'id': 'creators', 'label': '作者', 'labelKey': 'creator', 'parameters': {'resultType': 'creators'}},
    ],
    'inputs': [
      {'type': 'work', 'kind': 'numeric'},
      {'type': 'creator', 'kind': 'numeric'},
      {'type': 'work', 'kind': 'url', 'hosts': ['www.pixiv.net', 'pixiv.net'], 'pathMarker': 'artworks'},
      {'type': 'creator', 'kind': 'url', 'hosts': ['www.pixiv.net', 'pixiv.net'], 'pathMarker': 'users'},
    ],
  },
  'auth': {
    'kind': 'webview',
    'label': '登录 Pixiv 网页版',
    'labelKey': 'signInTitle',
    'requiredFields': ['authToken'],
    'credentialKeys': ['authToken', 'csrfToken', 'userId', 'accountName', 'accountTier'],
    'identityOperation': 'accountInfo',
    'identityCredential': 'userId',
    'methods': [
      {'id': 'webview', 'label': '网页登录', 'labelKey': 'webLogin'},
      {'id': 'cookie', 'label': 'Cookie 登录', 'labelKey': 'cookieLogin'},
    ],
    'publicReads': [
      {'operation': 'browse', 'parameters': {'entry': 'ranking'}},
      {'operation': 'getWork'},
      {'operation': 'creator'},
      {'operation': 'creatorWorks'},
      {'operation': 'creatorBookmarks'},
      {'operation': 'creatorCollections'},
      {'operation': 'collection'},
      {'operation': 'articles'},
      {'operation': 'article'},
      {'operation': 'search', 'urlQueryObject': 'works', 'parameters': {'resultType': 'works'}},
      {'operation': 'searchSuggestions'},
      {'operation': 'related'},
      {'operation': 'series'},
      {'operation': 'comments'},
      {'operation': 'commentReplies'},
      {'operation': 'resolveMedia'},
    ],
  },
  'mediaQualities': ['medium', 'large', 'original'],
  'settings': [
    {
      'key': 'defaultSearchTarget',
      'group': 'search',
      'type': 'select',
      'default': 'partial_match_for_tags',
      'label': '默认搜索匹配方式',
      'labelKey': 'settingDefaultSearchTarget',
      'options': [
        {'value': 'partial_match_for_tags', 'label': '标签部分匹配', 'labelKey': 'targetPartial'},
        {'value': 'exact_match_for_tags', 'label': '标签精确匹配', 'labelKey': 'targetExact'},
        {'value': 'title_and_caption', 'label': '标题与简介', 'labelKey': 'targetTitle'},
      ],
    },
    {
      'key': 'defaultSearchSort',
      'group': 'search',
      'type': 'select',
      'default': 'date_desc',
      'label': '默认搜索排序',
      'labelKey': 'settingDefaultSearchSort',
      'options': [
        {'value': 'date_desc', 'label': '发布时间', 'labelKey': 'publicationTime'},
        {'value': 'popular_desc', 'label': '人气', 'labelKey': 'popular'},
        {'value': 'popular_preview', 'label': '人气预览（独立结果，不应用其他筛选）', 'labelKey': 'popularPreview'},
      ],
    },
    {
      'key': 'defaultMinBookmarks',
      'group': 'search',
      'type': 'select',
      'default': '',
      'label': '搜索默认最少收藏数',
      'labelKey': 'settingDefaultMinBookmarks',
      'options': [
        {'value': '', 'label': '不限', 'labelKey': 'settingDefaultMinBookmarksAny'},
        {'value': '100', 'label': '100+'},
        {'value': '500', 'label': '500+'},
        {'value': '1000', 'label': '1000+'},
        {'value': '5000', 'label': '5000+'},
      ],
    },
    {
      'key': 'aiWorkPolicy',
      'group': 'content',
      'type': 'select',
      'default': 'allow',
      'label': 'AI 作品过滤策略',
      'labelKey': 'settingAiWorkPolicy',
      'options': [
        {'value': 'allow', 'label': '正常显示', 'labelKey': 'settingAiWorkPolicyAllow'},
        {'value': 'hideSearch', 'label': '仅在搜索中默认隐藏', 'labelKey': 'settingAiWorkPolicyHideSearch'},
        {'value': 'hideAll', 'label': '推荐、排行与搜索全部隐藏', 'labelKey': 'settingAiWorkPolicyHideAll'},
      ],
    },
    {
      'key': 'hideRestrictedWorks',
      'group': 'content',
      'type': 'boolean',
      'default': false,
      'label': '隐藏 R-18 / R-18G 作品',
      'labelKey': 'settingHideRestrictedWorks',
      'hint': '在推荐流、关注流、排行与搜索结果中过滤限制级作品',
      'hintKey': 'settingHideRestrictedWorksHint',
    },
    {
      'key': 'defaultRankingMode',
      'group': 'content',
      'type': 'select',
      'default': 'daily',
      'label': '默认排行榜类型',
      'labelKey': 'settingDefaultRankingMode',
      'options': [
        {'value': 'daily', 'label': '每日', 'labelKey': 'daily'},
        {'value': 'weekly', 'label': '每周', 'labelKey': 'weekly'},
        {'value': 'monthly', 'label': '每月', 'labelKey': 'monthly'},
        {'value': 'male', 'label': '男性向', 'labelKey': 'forMen'},
        {'value': 'female', 'label': '女性向', 'labelKey': 'forWomen'},
        {'value': 'original', 'label': '原创', 'labelKey': 'originalWorks'},
        {'value': 'rookie', 'label': '新人', 'labelKey': 'rookies'},
      ],
    },
    {
      'key': 'privateBookmark',
      'group': 'content',
      'type': 'boolean',
      'label': '新增收藏默认私密',
      'labelKey': 'privateBookmark',
    },
    {
      'key': 'defaultBookmarkTags',
      'group': 'content',
      'type': 'tags',
      'valueFormat': 'csv',
      'label': '默认收藏标签（逗号分隔）',
      'labelKey': 'defaultBookmarkTags',
      'hint': '一键收藏时自动附加的常用标签',
      'hintKey': 'defaultBookmarkTagsHint',
    },
    {
      'key': 'bookmarkWithWorkTags',
      'group': 'content',
      'type': 'boolean',
      'label': '收藏时自动加入作品标签',
      'labelKey': 'bookmarkWithWorkTags',
    },
    {
      'key': 'downloadAfterBookmark',
      'group': 'download',
      'type': 'boolean',
      'label': '收藏后下载',
      'labelKey': 'downloadAfterBookmark',
    },
    {
      'key': 'bookmarkAfterDownload',
      'group': 'download',
      'type': 'boolean',
      'label': '下载时收藏',
      'labelKey': 'bookmarkAfterDownload',
    },
    {
      'key': 'followAfterBookmark',
      'group': 'download',
      'type': 'boolean',
      'label': '收藏后关注作者',
      'labelKey': 'followAfterBookmark',
    },
  ],
  'actions': [
    {'id': 'favorite', 'label': '收藏', 'labelKey': 'favorite', 'toggle': true},
    {
      'id': 'editFavorite',
      'label': '收藏设置',
      'labelKey': 'favoriteSettings',
      'trigger': 'longPress',
      'target': 'favorite',
      'read': 'bookmarkInfo',
      'fields': [
        {
          'key': 'restrict',
          'type': 'select',
          'label': '收藏可见性',
          'labelKey': 'favoriteVisibility',
          'options': [
            {'value': 'public', 'label': '公开', 'labelKey': 'public'},
            {'value': 'private', 'label': '私密', 'labelKey': 'private'},
          ],
        },
        {
          'key': 'tags',
          'type': 'tags',
          'label': '收藏标签',
          'labelKey': 'favoriteTags',
          'candidatesKey': 'tagCandidates',
        },
      ],
    },
    {
      'id': 'editFollow',
      'label': '关注设置',
      'labelKey': 'followSettings',
      'trigger': 'longPress',
      'target': 'follow',
      'scope': 'creator',
      'read': 'followInfo',
      'fields': [
        {'key': 'value', 'type': 'boolean', 'label': '关注作者', 'labelKey': 'followCreator'},
        {
          'key': 'restrict',
          'type': 'select',
          'label': '关注可见性',
          'labelKey': 'followVisibility',
          'options': [
            {'value': 'public', 'label': '公开关注', 'labelKey': 'publicFollows'},
            {'value': 'private', 'label': '悄悄关注', 'labelKey': 'followPrivately'},
          ],
        },
      ],
    },
    {'id': 'related', 'label': '相关作品', 'labelKey': 'related', 'page': true},
    {'id': 'comments', 'label': '评论', 'labelKey': 'comments', 'page': true},
  ],
};

Future<Map<String, dynamic>> pwCompleteAuth(Map p) async {
  Map<String, dynamic> cookies = {};
  if (p['cookies'] is Map) {
    cookies = pwFilterCookies(p['cookies']);
  } else if (p['cookie'] is String) {
    cookies = pwParseCookieHeader(p['cookie'] as String);
  }
  final phpsessid = pwStr(cookies['PHPSESSID']);
  if (phpsessid.isEmpty) return pwError('auth');
  final session = {'cookies': cookies, 'loggedIn': true};
  final probe = await pwHttp(
    '/ajax/user/extra',
    session,
    query: {'lang': 'zh'},
  );
  if (probe['_error'] != null) return probe;
  final body = pwMap(probe['data']);
  if (body['error'] == true) return pwError('auth');
  final extraBody = pwMap(body['body']);
  final premium = extraBody['is_premium'] == true;
  var userId = pwExtractUserIdFromSession(phpsessid);
  var accountName = '';
  var csrfToken = '';
  final home = await pwHttp('/', session, responseType: 'text');
  if (home['_error'] == null) {
    csrfToken = pwExtractCsrfToken(home['data']);
  }
  if (userId.isEmpty) {
    final uid = pwStr(extraBody['userId']);
    if (pwDigits(uid)) userId = uid;
  }
  if (userId.isEmpty) return pwError('auth');
  final profile = await pwHttp('/ajax/user/$userId', session, query: {'lang': 'zh'});
  if (profile['_error'] == null) {
    final pBody = pwMap(pwMap(profile['data'])['body']);
    final realName = pwStr(pBody['name']).trim();
    if (realName.isNotEmpty) accountName = realName;
  }
  for (final entry in {
    'authToken': jsonEncode(cookies),
    'userId': userId,
    'accountTier': premium ? 'premium' : 'free',
    if (accountName.isNotEmpty) 'accountName': accountName,
    if (csrfToken.isNotEmpty) 'csrfToken': csrfToken,
  }.entries) {
    await hostCall('secretWrite', {'field': entry.key, 'value': entry.value});
  }
  return {'ok': true, 'userId': userId, 'premium': premium};
}

Future<Map<String, dynamic>> pwEnsureCsrf(Map session) async {
  if (pwStr(session['csrfToken']).isNotEmpty) return pwMap(session);
  final home = await pwHttp('/', session, responseType: 'text');
  if (home['_error'] != null) return home;
  final token = pwExtractCsrfToken(home['data']);
  if (token.isEmpty) return pwError('auth');
  final next = pwMap(session);
  next['csrfToken'] = token;
  await hostCall('secretWrite', {'field': 'csrfToken', 'value': token});
  return next;
}

Map<String, dynamic> pwBuildAssetVariants(Map asset) {
  final preview = pwStr(asset['previewUrl']);
  final medium = pwStr(asset['mediumUrl']).isNotEmpty ? pwStr(asset['mediumUrl']) : preview;
  final large = pwStr(asset['largeUrl']).isNotEmpty ? pwStr(asset['largeUrl']) : medium;
  final original = pwStr(asset['originalUrl']).isNotEmpty ? pwStr(asset['originalUrl']) : large;
  final copy = pwMap(asset);
  if (copy['thumbnailResource'] == null && preview.isNotEmpty) {
    copy['thumbnailResource'] = pwMediaResource(
      preview,
      mimeType: pwMimeFromUrl(preview),
    );
  }
  copy['variants'] = [
    if (medium.isNotEmpty)
      {
        'id': 'medium',
        'quality': 'medium',
        'resource': pwMediaResource(medium, mimeType: pwMimeFromUrl(medium)),
      },
    if (large.isNotEmpty)
      {
        'id': 'large',
        'quality': 'large',
        'resource': pwMediaResource(large, mimeType: pwMimeFromUrl(large)),
      },
    if (original.isNotEmpty)
      {
        'id': 'original',
        'quality': 'original',
        'resource': pwMediaResource(
          original,
          mimeType: pwStr(asset['mimeType']).isNotEmpty
              ? pwStr(asset['mimeType'])
              : pwMimeFromUrl(original),
        ),
      },
  ];
  return copy;
}

Future<Map<String, dynamic>> pwGetWork(String id, Map session) async {
  if (!pwDigits(id)) return pwError('query');
  final res = await pwHttp('/ajax/illust/$id', session, query: {'lang': 'zh'});
  if (res['_error'] != null) return res;
  final data = pwMap(res['data']);
  if (data['error'] == true) return pwError('not_found');
  final body = pwMap(data['body']);
  final base = pwWorkFromAjaxSummary({
    ...body,
    'tags': pwList(pwMap(body['tags'])['tags']),
  });
  if (base == null) return pwError('content');
  final illustType = pwInt(body['illustType']) ?? 0;
  final pageCount = pwInt(base['pageCount']) ?? 1;
  final pagesRes = await pwHttp(
    '/ajax/illust/$id/pages',
    session,
    query: {'lang': 'zh'},
  );
  if (pagesRes['_error'] == null) {
    final pData = pwMap(pagesRes['data']);
    final rows = pwList(pData['body']);
    final assets = <Map<String, dynamic>>[];
    final multi = rows.length > 1;
    for (var i = 0; i < rows.length && i < 200; i++) {
      final row = pwMap(rows[i]);
      final urls = pwMap(row['urls']);
      final square = pwPximgUrl(urls['thumb_mini']);
      final small = pwPximgUrl(urls['small']);
      final regular = pwPximgUrl(urls['regular']);
      final original = pwPximgUrl(urls['original']);
      final preview = small ?? regular ?? square ?? original;
      final medium = small ?? regular ?? preview;
      final large = regular ?? original ?? medium;
      final orig = original ?? large;
      if (preview == null || orig == null) continue;
      assets.add(
        pwBuildAssetVariants(
          pwAssetRecord(
            id: multi ? '$id-$i' : id,
            kind: illustType == 2 ? 'ugoira' : 'image',
            preview: preview,
            squareMedium: square ?? preview,
            medium: medium,
            large: large,
            original: orig,
            width: pwInt(row['width']) ?? pwInt(body['width']),
            height: pwInt(row['height']) ?? pwInt(body['height']),
            mimeType: pwMimeFromUrl(orig),
          ),
        ),
      );
    }
    if (assets.isNotEmpty) {
      base['assets'] = assets;
      base['pageCount'] = assets.length;
      base['mediaComplete'] = true;
    }
  } else {
    base['assets'] = [
      for (final a in pwList(base['assets'])) pwBuildAssetVariants(pwMap(a)),
    ];
    base['mediaComplete'] =
        pwList(base['assets']).length >= pageCount && illustType != 2;
  }
  if (illustType == 2) {
    final ugoiraRes = await pwHttp(
      '/ajax/illust/$id/ugoira_meta',
      session,
      query: {'lang': 'zh'},
    );
    if (ugoiraRes['_error'] == null) {
      final uBody = pwMap(pwMap(ugoiraRes['data'])['body']);
      final archive = pwPximgUrl(uBody['src'] ?? uBody['originalSrc']);
      final frames = <Map<String, dynamic>>[];
      for (final f in pwList(uBody['frames'])) {
        final fm = pwMap(f);
        final file = pwStr(fm['file']);
        if (file.isEmpty) continue;
        final delay = (pwInt(fm['delay']) ?? 100).clamp(16, 10000);
        frames.add({'file': file, 'delayMs': delay});
      }
      if (archive != null && frames.isNotEmpty) {
        base['animation'] = {
          'assetId': 'animation',
          'archiveUrl': archive,
          'resource': pwMediaResource(archive, mimeType: 'application/zip'),
          'frames': frames,
        };
      }
    }
  }
  return base;
}

Future<Map<String, dynamic>> pwCreator(String rawId, Map session) async {
  final uid = pwUserIdFrom(rawId) ?? rawId.trim();
  if (!pwDigits(uid)) return pwError('query');
  final res = await pwHttp('/ajax/user/$uid', session, query: {'full': '1', 'lang': 'zh'});
  if (res['_error'] != null) return res;
  final body = pwMap(pwMap(res['data'])['body']);
  if (pwStr(body['userId']).isEmpty) return pwError('not_found');
  final avatar = pwPximgUrl(body['imageBig'] ?? body['image']);
  final bgMap = pwMap(body['background']);
  final background = pwPximgUrl(bgMap['url']);
  final name = pwStr(body['name']).isEmpty ? uid : pwStr(body['name']);
  final followingCount = pwInt(body['following']);
  int? totalIllusts;
  int? totalManga;
  final allRes = await pwHttp('/ajax/user/$uid/profile/all', session, query: {'lang': 'zh'});
  if (allRes['_error'] == null) {
    final allBody = pwMap(pwMap(allRes['data'])['body']);
    if (allBody['illusts'] is Map) totalIllusts = pwMap(allBody['illusts']).length;
    if (allBody['manga'] is Map) totalManga = pwMap(allBody['manga']).length;
  }
  final region = pwStr(pwMap(body['region'])['name']);
  final birth = pwStr(pwMap(body['birthDay'])['name']);
  final gender = pwStr(pwMap(body['gender'])['name']);
  final job = pwStr(pwMap(body['job'])['name']);
  final webpage = pwSafeHttpUrl(body['webpage']);
  final social = pwMap(body['social']);
  final twitterUrl = pwSafeHttpUrl(pwMap(social['twitter'])['url']);
  final pawooUrl = pwSafeHttpUrl(pwMap(social['pawoo'])['url']);
  final profileFields = <Map<String, dynamic>>[
    {'label': '作者 ID', 'labelKey': 'creatorId', 'value': uid},
    if (webpage != null) {'label': '网站', 'labelKey': 'website', 'value': webpage, 'url': webpage},
    if (gender.isNotEmpty) {'label': '性别', 'labelKey': 'gender', 'value': gender},
    if (birth.isNotEmpty) {'label': '生日', 'labelKey': 'birthday', 'value': birth},
    if (region.isNotEmpty) {'label': '地区', 'labelKey': 'region', 'value': region},
    if (job.isNotEmpty) {'label': '职业', 'labelKey': 'occupation', 'value': job},
    if (twitterUrl != null) {'label': 'X', 'labelKey': 'xLabel', 'value': twitterUrl, 'url': twitterUrl},
    if (pawooUrl != null) {'label': 'Pawoo', 'labelKey': 'pawooLabel', 'value': pawooUrl, 'url': pawooUrl},
  ];
  return {
    ...pwCreatorRef(
      uid: uid,
      name: name,
      avatar: avatar,
      background: background,
      bio: pwStr(body['comment']),
      isFollowed: body['isFollowed'] == true,
    ),
    if (totalIllusts != null) 'totalWorks': totalIllusts,
    if (totalManga != null) 'totalManga': totalManga,
    if (followingCount != null) 'totalFollowing': followingCount,
    'canonicalCreatorKey': 'pixiv:$uid',
    'statistics': [
      {'key': 'totalWorks', 'label': '作品', 'labelKey': 'work', 'value': totalIllusts ?? '-'},
      {'key': 'totalManga', 'label': '漫画', 'labelKey': 'manga', 'value': totalManga ?? '-'},
      {'key': 'totalFollowing', 'label': '关注', 'labelKey': 'follow', 'value': followingCount ?? '-'},
    ],
    'profileFields': profileFields,
    'mediaActions': {
      'avatar': {'workId': 'creator-avatar-$uid', 'assetId': 'creator-avatar'},
      'background': {'workId': 'creator-background-$uid', 'assetId': 'creator-background'},
    },
    'pages': [
      {
        'operation': 'creatorWorks',
        'label': '作品',
        'labelKey': 'work',
        'parameters': {'type': 'illust'},
        'variants': [
          {'label': '插画', 'labelKey': 'illustrations', 'parameters': {'type': 'illust'}},
          {'label': '漫画', 'labelKey': 'manga', 'parameters': {'type': 'manga'}},
        ],
      },
      {
        'operation': 'creatorBookmarks',
        'label': '收藏',
        'labelKey': 'favorites',
        'parameters': {'restrict': 'public'},
      },
      {
        'operation': 'followingCreators',
        'label': '关注用户',
        'labelKey': 'followingUsers',
        'placement': 'profile',
      },
      {
        'operation': 'creatorCollections',
        'label': '合集',
        'labelKey': 'collectionsLabel',
        'placement': 'profile',
      },
    ],
  };
}

Map<String, dynamic> pwCreatorCard(Map user, List previewWorks) {
  final uid = pwStr(user['userId'] ?? user['id']);
  final name = pwStr(user['userName'] ?? user['name']).isEmpty
      ? uid
      : pwStr(user['userName'] ?? user['name']);
  final avatar = pwPximgUrl(
    user['profileImageUrl'] ?? user['imageBig'] ?? user['image'],
  );
  return {
    ...pwCreatorRef(
      uid: uid,
      name: name,
      avatar: avatar,
      bio: pwStr(user['userComment'] ?? user['comment']),
      isFollowed: user['following'] == true || user['isFollowed'] == true,
    ),
    'canonicalCreatorKey': 'pixiv:$uid',
    'previewWorks': previewWorks,
  };
}

Map<String, dynamic> pwCommentJson(Map raw) {
  final uid = pwStr(raw['userId']);
  final avatar = pwPximgUrl(raw['img']);
  final stampId = pwStr(raw['stampId']);
  final stampUrl = pwDigits(stampId)
      ? 'https://s.pximg.net/common/images/stamp/generated-stamps/${stampId}_s.jpg'
      : pwPximgUrl(raw['stampLink']);
  final parent = raw['parentComment'] is Map
      ? pwCommentJson(pwMap(raw['parentComment']))
      : null;
  return {
    'id': pwStr(raw['id']),
    'text': pwStr(raw['comment']),
    if (pwStr(raw['commentDate']).isNotEmpty) 'postedAt': pwStr(raw['commentDate']),
    if (pwDigits(uid))
      'author': {
        'id': uid,
        'name': pwStr(raw['userName']).isEmpty ? uid : pwStr(raw['userName']),
        if (avatar != null) 'avatarUrl': avatar,
        if (avatar != null)
          'avatarResource': pwMediaResource(
            avatar,
            mimeType: pwMimeFromUrl(avatar),
          ),
      },
    'hasReplies': raw['hasReplies'] == true,
    if (stampUrl != null) 'stampUrl': stampUrl,
    if (stampUrl != null)
      'stampResource': pwMediaResource(
        stampUrl,
        mimeType: pwMimeFromUrl(stampUrl),
      ),
    if (parent != null) 'parent': parent,
  };
}

Map<String, dynamic> pwSeriesSummary(Map raw, String fallbackId) {
  final id = pwStr(raw['id']).isEmpty ? fallbackId : pwStr(raw['id']);
  final cover = pwPximgUrl(raw['coverImage'] ?? raw['url'] ?? raw['coverImageUrl']);
  final uid = pwStr(raw['userId']);
  final uname = pwStr(raw['userName']);
  final avatar = pwPximgUrl(raw['profileImageUrl']);
  final count = pwInt(raw['total'] ?? raw['publishedContentCount'] ?? raw['seriesWorkCount']);
  return {
    'id': id,
    'title': pwStr(raw['title']).isEmpty ? 'Pixiv #$id' : pwStr(raw['title']),
    if (pwStr(raw['caption']).isNotEmpty) 'description': pwStr(raw['caption']),
    if (count != null) 'count': count,
    if (pwStr(raw['updateDate'] ?? raw['lastPublishedContentDatetime']).isNotEmpty)
      'updatedAt': pwStr(raw['updateDate'] ?? raw['lastPublishedContentDatetime']),
    if (pwDigits(uid))
      'creator': pwCreatorRef(uid: uid, name: uname, avatar: avatar),
    if (cover != null) 'coverUrl': cover,
    if (cover != null)
      'coverResource': pwMediaResource(cover, mimeType: pwMimeFromUrl(cover)),
    if (raw['isWatched'] != null) 'isWatched': raw['isWatched'] == true,
    if (pwDigits(raw['latestContentId'])) 'latestWorkId': pwStr(raw['latestContentId']),
  };
}

Future<Map<String, dynamic>> pwBookmarksPage({
  required String uid,
  required Map p,
  required Map config,
  required Map session,
  required bool allowPrivate,
}) async {
  if (!pwDigits(uid)) return pwError('auth');
  final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
  if (page < 1 || page > 200) return pwError('query');
  final filters = pwMap(p['filters']);
  final rawRestrict = pwStr(p['restrict'] ?? filters['restrict']);
  final isPrivate = allowPrivate && (rawRestrict == 'private' || p['private'] == true);
  final tag = pwStr(p['tag'] ?? filters['tag']).trim();
  final offset = (page - 1) * 48;
  final res = await pwHttp(
    '/ajax/user/$uid/illusts/bookmarks',
    session,
    query: {
      'tag': tag,
      'offset': '$offset',
      'limit': '48',
      'rest': isPrivate ? 'hide' : 'show',
      'lang': 'zh',
    },
  );
  if (res['_error'] != null) return res;
  final body = pwMap(pwMap(res['data'])['body']);
  final works = pwList(body['works']);
  final total = pwInt(body['total']) ?? 0;
  final items = <Map<String, dynamic>>[];
  for (final raw in works) {
    final w = pwWorkFromAjaxSummary(raw);
    if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
      items.add(w);
    }
  }
  return {
    'items': items,
    'cursor': offset + works.length < total && works.isNotEmpty ? {'page': page + 1} : null,
  };
}

Future<dynamic> sourcePlugin(Map request) async {
  _pwActiveMediaMirrors = [
    for (final host in pwList(pwMap(request['domainSlots'])['mediaMirrors']))
      if (host is String && host.trim().isNotEmpty) host.trim().toLowerCase(),
  ];
  final op = pwStr(request['operation']);
  if (op == 'describe') {
    if (request['validateOnly'] == true) return pwDescribe(false);
    final session = await pwSession();
    return pwDescribe(
      session['premium'] == true,
      loggedIn: session['loggedIn'] == true,
    );
  }

  final p = pwMap(request['parameters']);
  final config = pwMap(request['config']);

  // Public unauthenticated routes: collections & Pixivision articles.
  if (op == 'creatorCollections') return await pixivCreatorCollections(p);
  if (op == 'collection') return await pixivCollection(p);
  if (op == 'articles') return await pwArticles(p);
  if (op == 'article') return await pwArticle(p);

  if (op == 'beginAuth') {
    final method = pwStr(p['method']);
    if (method == 'cookie') {
      return {
        'kind': 'form',
        'label': 'Cookie 登录',
        'labelKey': 'cookieLogin',
        'fields': [
          {
            'key': 'cookie',
            'label': 'Pixiv Cookie（含 PHPSESSID）',
            'labelKey': 'cookieField',
            'secret': true,
            'required': true,
          },
        ],
      };
    }
    return {
      'kind': 'webview',
      'url': 'https://accounts.pixiv.net/login?return_to=https%3A%2F%2Fwww.pixiv.net%2F',
      'captureCookies': true,
      'autoComplete': true,
      'cookieDomain': 'https://www.pixiv.net',
      'requiredCookies': ['PHPSESSID'],
      'label': '登录 Pixiv 网页版',
      'labelKey': 'signInTitle',
    };
  }
  if (op == 'completeAuth') return await pwCompleteAuth(p);
  if (op == 'signOut') {
    for (final key in ['authToken', 'csrfToken', 'userId', 'accountName', 'accountTier']) {
      await hostCall('secretWrite', {'field': key, 'value': ''});
    }
    return {'ok': true};
  }

  final session = await pwSession();
  final premium = session['premium'] == true;

  if (op == 'accountInfo') {
    if (session['loggedIn'] != true) return pwError('auth');
    final uid = pwStr(session['userId']);
    if (!pwDigits(uid)) return pwError('auth');
    final res = await pwHttp('/ajax/user/$uid', session, query: {'lang': 'zh'});
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final name = pwStr(body['name']).isNotEmpty
        ? pwStr(body['name'])
        : (pwStr(session['accountName']).isNotEmpty ? pwStr(session['accountName']) : uid);
    final avatar = pwPximgUrl(body['imageBig'] ?? body['image']);
    return {
      'id': uid,
      'name': name,
      'displayName': name,
      if (avatar != null) 'avatarUrl': avatar,
      if (avatar != null)
        'avatarResource': pwMediaResource(
          avatar,
          mimeType: pwMimeFromUrl(avatar),
        ),
    };
  }

  if (op == 'browse') {
    final entry = pwStr(p['entry']).isEmpty ? 'ranking' : pwStr(p['entry']);
    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final filters = pwMap(p['filters']);

    if (entry == 'ranking') {
      final rawMode = pwStr(
        p['sort'] ?? p['ranking'] ?? filters['mode'] ?? config['defaultRankingMode'] ?? 'daily',
      );
      var mode = pwNormalizeRankingMode(rawMode);
      if (mode.isEmpty) return pwError('query');
      if (pwIsRestrictedRanking(mode)) {
        if (config['hideRestrictedWorks'] == true) {
          mode = 'daily';
        } else if (session['loggedIn'] != true) {
          return pwError('auth');
        }
      }
      final dateRaw = pwStr(p['date'] ?? filters['date']).trim();
      final dateCompact = dateRaw.replaceAll('-', '');
      if (dateCompact.isNotEmpty && !RegExp(r'^[0-9]{8}$').hasMatch(dateCompact)) {
        return pwError('query');
      }
      final supportsIllustContent = const [
        'daily',
        'weekly',
        'monthly',
        'rookie',
        'daily_r18',
        'weekly_r18',
      ].contains(mode);
      final res = await pwHttp(
        '/ranking.php',
        session,
        query: {
          'mode': mode,
          if (supportsIllustContent) 'content': 'illust',
          'format': 'json',
          'p': '$page',
          if (dateCompact.isNotEmpty) 'date': dateCompact,
        },
      );
      if (res['_error'] != null) return res;
      final data = pwMap(res['data']);
      final contents = pwList(data['contents']);
      final items = <Map<String, dynamic>>[];
      for (final row in contents) {
        final w = pwWorkFromRankingRow(row);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(w);
        }
      }
      final next = pwInt(data['next']);
      return {
        'items': items,
        'cursor': next != null && next > page ? {'page': next} : null,
      };
    }

    if (session['loggedIn'] != true) return pwError('auth');

    if (entry == 'home' || entry == 'manga') {
      final isManga = entry == 'manga';
      if (page == 1) {
        final res = await pwHttp(
          isManga ? '/ajax/top/manga' : '/ajax/top/illust',
          session,
          query: {'mode': 'all', 'lang': 'zh'},
        );
        if (res['_error'] != null) return res;
        final body = pwMap(pwMap(res['data'])['body']);
        final thumbs = pwMap(body['thumbnails']);
        final rawList = thumbs['illust'] is Map
            ? pwMap(thumbs['illust']).values.toList()
            : pwList(thumbs['illust']);
        final byId = <String, dynamic>{};
        for (final raw in rawList) {
          final rid = pwStr(pwMap(raw)['id'] ?? pwMap(raw)['illustId']);
          if (rid.isNotEmpty) byId[rid] = raw;
        }
        final orderedIds = pwList(
          pwMap(pwMap(body['page'])['recommend'])['ids'],
        ).map((e) => '$e').toList();
        final translations = pwMap(body['tagTranslation']);
        final items = <Map<String, dynamic>>[];
        final seen = <String>{};
        for (final rid in orderedIds) {
          final raw = byId[rid];
          if (raw == null || !seen.add(rid)) continue;
          final w = pwWorkFromAjaxSummary(raw, translations);
          if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
            items.add(w);
          }
        }
        for (final raw in rawList) {
          final rid = pwStr(pwMap(raw)['id'] ?? pwMap(raw)['illustId']);
          if (rid.isNotEmpty && !seen.add(rid)) continue;
          final w = pwWorkFromAjaxSummary(raw, translations);
          if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
            items.add(w);
          }
        }
        return {
          'items': items,
          'cursor': items.isNotEmpty ? {'page': 2} : null,
        };
      }
      final discRes = await pwHttp(
        isManga ? '/ajax/manga/discovery' : '/ajax/illust/discovery',
        session,
        query: {'mode': 'all', 'limit': '60', 'lang': 'zh'},
      );
      if (discRes['_error'] != null) return discRes;
      final body = pwMap(pwMap(discRes['data'])['body']);
      final rawList = pwList(pwMap(body['thumbnails'])['illust']);
      final items = <Map<String, dynamic>>[];
      for (final raw in rawList) {
        final w = pwWorkFromAjaxSummary(raw);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(w);
        }
      }
      return {
        'items': items,
        'cursor': items.isNotEmpty && page < 10 ? {'page': page + 1} : null,
      };
    }

    if (entry == 'following') {
      final res = await pwHttp(
        '/ajax/follow_latest/illust',
        session,
        query: {'p': '$page', 'mode': config['hideRestrictedWorks'] == true ? 'safe' : 'all', 'lang': 'zh'},
      );
      if (res['_error'] != null) return res;
      final body = pwMap(pwMap(res['data'])['body']);
      final rawList = pwList(pwMap(body['thumbnails'])['illust']);
      final byId = <String, dynamic>{};
      for (final raw in rawList) {
        final rid = pwStr(pwMap(raw)['id'] ?? pwMap(raw)['illustId']);
        if (rid.isNotEmpty) byId[rid] = raw;
      }
      final orderedIds = pwList(pwMap(body['page'])['ids']).map((e) => '$e').toList();
      final items = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final rid in orderedIds) {
        final raw = byId[rid];
        if (raw == null || !seen.add(rid)) continue;
        final w = pwWorkFromAjaxSummary(raw);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(w);
        }
      }
      for (final raw in rawList) {
        final rid = pwStr(pwMap(raw)['id'] ?? pwMap(raw)['illustId']);
        if (rid.isNotEmpty && !seen.add(rid)) continue;
        final w = pwWorkFromAjaxSummary(raw);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(w);
        }
      }
      return {
        'items': items,
        'cursor': rawList.isNotEmpty ? {'page': page + 1} : null,
      };
    }

    if (entry == 'favorites') {
      return await pwBookmarksPage(
        uid: pwStr(session['userId']),
        p: p,
        config: config,
        session: session,
        allowPrivate: true,
      );
    }

    return pwError('query');
  }

  if (op == 'search') {
    final queryText = pwStr(p['query']).trim();
    if (queryText.isEmpty || queryText.length > 256) return pwError('query');
    final filters = pwMap(p['filters']);
    final resultType = pwStr(p['resultType'] ?? filters['resultType']);

    // Collection URL queries always stay unauthenticated public reads.
    if (resultType != 'creators') {
      final collectionId = pixivCollectionId(queryText);
      if (collectionId != null) {
        return await pixivCollection({...p, 'id': collectionId});
      }
      final uri = Uri.tryParse(queryText);
      if (uri != null &&
          ['www.pixiv.net', 'pixiv.net'].contains(uri.host) &&
          RegExp(r'^/(?:[a-z]{2}(?:-[a-z]{2})?/)?collections(?:/|$)').hasMatch(uri.path)) {
        return pixivCollectionFailure('collectionInvalidInput', 'input');
      }
    }

    // Creator URL resolution inside search.
    if (queryText.contains('pixiv.net/users/') ||
        queryText.contains('pixiv.net/u/') ||
        queryText.contains('pixiv.net/member.php')) {
      final creator = await pwCreator(queryText, session);
      if (creator['_error'] != null) return creator;
      return {'creators': [creator], 'cursor': null};
    }

    // Creator search.
    if (resultType == 'creators') {
      if (session['loggedIn'] != true) return pwError('auth');
      final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
      if (page < 1 || page > 100) return pwError('query');
      final res = await pwHttp(
        '/ajax/search/users',
        session,
        query: {
          'nick': queryText,
          's_mode': 's_usr',
          'i': '0',
          'p': '$page',
          'lang': 'zh',
        },
      );
      if (res['_error'] != null) return res;
      final body = pwMap(pwMap(res['data'])['body']);
      final users = pwList(body['users']);
      final creators = <Map<String, dynamic>>[];
      for (final u in users) {
        final um = pwMap(u);
        final previews = <Map<String, dynamic>>[];
        for (final wRaw in pwList(um['illusts'])) {
          final w = pwWorkFromAjaxSummary(wRaw);
          if (w != null && pwAllowedByConfig(w, config, isSearch: true)) {
            previews.add(w);
          }
        }
        creators.add(pwCreatorCard(um, previews));
      }
      final total = pwInt(body['total']) ?? 0;
      return {
        'creators': creators,
        'cursor': page * 20 < total && users.isNotEmpty ? {'page': page + 1} : null,
      };
    }

    // Direct work ID or artwork URL lookup.
    final workId = p['inputMode'] == 'keyword' ? null : pwWorkIdFrom(queryText);
    if (workId != null) {
      final w = await pwGetWork(workId, session);
      if (w['_error'] != null) return w;
      return {'items': [w], 'cursor': null};
    }

    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final rawSort = pwStr(
      p['sort'] ?? filters['sort'] ?? config['defaultSearchSort'] ?? 'date_desc',
    );
    var effectiveSort = pwNormalizeSearchSort(rawSort);
    if (effectiveSort.isEmpty) {
      return pwMessageError('invalidSortMode', 'input');
    }
    if (!premium &&
        p['sort'] == null &&
        filters['sort'] == null &&
        effectiveSort.startsWith('popular_') &&
        effectiveSort != 'popular_preview') {
      effectiveSort = 'date_d';
    }
    if (effectiveSort.startsWith('popular_') &&
        effectiveSort != 'popular_preview' &&
        !premium) {
      return pwMessageError('premiumRequired', 'permission');
    }

    final rawTarget = pwStr(
      p['target'] ?? filters['target'] ?? config['defaultSearchTarget'] ?? 'partial_match_for_tags',
    );
    final sMode = effectiveSort == 'popular_preview'
        ? 's_tag'
        : pwNormalizeSearchTarget(rawTarget);
    final queryParams = <String, dynamic>{
      'word': queryText,
      'order': effectiveSort == 'popular_preview' ? 'date_d' : effectiveSort,
      'mode': config['hideRestrictedWorks'] == true ? 'safe' : 'all',
      'p': '$page',
      's_mode': sMode,
      'type': 'all',
      'lang': 'zh',
    };
    if (effectiveSort != 'popular_preview') {
      final startDate = pwStr(p['start_date'] ?? filters['start_date']).trim();
      final endDate = pwStr(p['end_date'] ?? filters['end_date']).trim();
      final minBm = pwStr(
        p['bookmark_num_min'] ?? filters['bookmark_num_min'] ?? config['defaultMinBookmarks'],
      ).trim();
      final maxBm = pwStr(p['bookmark_num_max'] ?? filters['bookmark_num_max']).trim();
      var aiType = pwStr(p['search_ai_type'] ?? filters['search_ai_type']).trim();
      if (aiType.isEmpty && ['hideSearch', 'hideAll'].contains(config['aiWorkPolicy'])) {
        aiType = '1';
      }
      if (startDate.isNotEmpty) queryParams['scd'] = startDate;
      if (endDate.isNotEmpty) queryParams['ecd'] = endDate;
      if (pwDigits(minBm)) queryParams['blt'] = minBm;
      if (pwDigits(maxBm)) queryParams['bgt'] = maxBm;
      if (aiType == '1') queryParams['ai_type'] = '1';
    }

    final encoded = Uri.encodeComponent(queryText);
    final res = await pwHttp(
      '/ajax/search/artworks/$encoded',
      session,
      query: queryParams,
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final translations = pwMap(body['tagTranslation']);
    if (effectiveSort == 'popular_preview') {
      final pop = pwMap(body['popular']);
      final combined = <dynamic>[...pwList(pop['recent']), ...pwList(pop['permanent'])];
      final seen = <String>{};
      final items = <Map<String, dynamic>>[];
      for (final row in combined) {
        final w = pwWorkFromAjaxSummary(row, translations);
        if (w != null &&
            seen.add(pwStr(w['id'])) &&
            pwAllowedByConfig(w, config, isSearch: true)) {
          items.add(w);
        }
      }
      return {
        'items': items,
        'cursor': null,
        'warning': pluginTextFallback('popularPreviewWarning'),
        'warningKey': 'popularPreviewWarning',
      };
    }

    final illustManga = pwMap(body['illustManga']);
    final rows = pwList(illustManga['data']);
    final total = pwInt(illustManga['total']) ?? 0;
    final items = <Map<String, dynamic>>[];
    for (final row in rows) {
      final w = pwWorkFromAjaxSummary(row, translations);
      if (w != null && pwAllowedByConfig(w, config, isSearch: true)) {
        items.add(w);
      }
    }
    return {
      'items': items,
      'cursor': page * 60 < total && rows.isNotEmpty ? {'page': page + 1} : null,
    };
  }

  if (op == 'searchSuggestions') {
    final q = pwStr(p['query']).trim();
    if (q.isEmpty || q.length > 128) return {'tags': []};
    final res = await pwHttp('/rpc/cps.php', session, query: {'keyword': q, 'lang': 'zh'});
    if (res['_error'] != null) return res;
    final candidates = pwList(pwMap(res['data'])['candidates']);
    return {
      'tags': [
        for (final c in candidates.take(15))
          if (pwStr(pwMap(c)['tag_name']).isNotEmpty)
            {
              'name': pwStr(pwMap(c)['tag_name']),
              'value': pwStr(pwMap(c)['tag_name']),
              if (pwStr(pwMap(c)['tag_translation']).isNotEmpty)
                'translatedName': pwStr(pwMap(c)['tag_translation']),
            },
      ],
    };
  }

  if (op == 'trendingTags') {
    if (session['loggedIn'] != true) return pwError('auth');
    final res = await pwHttp('/ajax/top/illust', session, query: {'mode': 'all', 'lang': 'zh'});
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final translations = pwMap(body['tagTranslation']);
    final rawIllusts = pwMap(body['thumbnails'])['illust'];
    final thumbs = <String, dynamic>{};
    if (rawIllusts is Map) {
      for (final e in rawIllusts.entries) {
        thumbs['${e.key}'] = e.value;
      }
    } else if (rawIllusts is List) {
      for (final raw in rawIllusts) {
        final rid = pwStr(pwMap(raw)['id'] ?? pwMap(raw)['illustId']);
        if (rid.isNotEmpty) thumbs[rid] = raw;
      }
    }
    final rawTags = pwList(pwMap(body['page'])['tags']);
    final tags = <Map<String, dynamic>>[];
    for (final row in rawTags) {
      final m = pwMap(row);
      final name = pwStr(m['tag'] ?? row).trim();
      if (name.isEmpty) continue;
      final tr = pwStr(
        pwMap(translations[name])['zh'] ?? pwMap(translations[name])['en'],
      ).trim();
      final previewId = pwStr(pwList(m['ids']).isNotEmpty ? pwList(m['ids']).first : '');
      final previewWork = previewId.isNotEmpty ? pwWorkFromAjaxSummary(thumbs[previewId], translations) : null;
      tags.add({
        'name': name,
        if (tr.isNotEmpty) 'translatedName': tr,
        if (previewWork != null) 'work': previewWork,
      });
    }
    return {'tags': tags};
  }

  if (op == 'getWork') return await pwGetWork(pwStr(p['id']), session);

  if (op == 'resolveMedia') {
    final workId = pwStr(p['workId']);
    final assetId = pwStr(p['assetId'] ?? p['id']);
    if (['creator-avatar', 'creator-background'].contains(assetId)) {
      final creatorId = workId.replaceFirst(RegExp(r'^creator-(avatar|background)-'), '');
      if (!pwDigits(creatorId)) {
        return pwMessageError('creatorImageInvalid', 'media');
      }
      final creator = await pwCreator(creatorId, session);
      if (creator['_error'] != null) return creator;
      final url = assetId == 'creator-avatar'
          ? pwStr(creator['avatarUrl'])
          : pwStr(creator['backgroundUrl']);
      final verified = pwPximgUrl(url);
      if (verified == null) {
        return pwMessageError('creatorNoSuchImage', 'media');
      }
      return {
        'kind': 'http',
        'locator': verified,
        'headers': pwMediaHeaders(),
        'mimeType': pwMimeFromUrl(verified),
      };
    }
    final quality = pwStr(p['quality']);
    final work = await pwGetWork(workId, session);
    if (work['_error'] != null) return work;
    if (assetId == 'animation' ||
        assetId == '$workId-ugoira' ||
        quality == 'animation') {
      final anim = pwMap(work['animation']);
      final archive = pwPximgUrl(anim['archiveUrl']);
      if (archive == null) return pwError('not_found');
      return {
        'kind': 'http',
        'quality': 'animation',
        'locator': archive,
        'mimeType': 'application/zip',
        'headers': pwMediaHeaders(),
      };
    }
    final assets = pwList(work['assets']);
    Map<String, dynamic>? selected;
    for (var i = 0; i < assets.length; i++) {
      final m = pwMap(assets[i]);
      final cid = pwStr(m['id']);
      if (cid == assetId ||
          assetId == '$workId-$i' ||
          assetId == '${workId}_p$i' ||
          (assets.length == 1 && assetId == workId)) {
        selected = m;
        break;
      }
    }
    selected ??= assets.isNotEmpty ? pwMap(assets.first) : null;
    if (selected == null) return pwError('not_found');
    String locator;
    String actualQuality;
    if (quality == 'original') {
      if (pwStr(selected['originalUrl']).isNotEmpty) {
        locator = pwStr(selected['originalUrl']);
        actualQuality = 'original';
      } else {
        locator = pwStr(selected['largeUrl'] ?? selected['mediumUrl'] ?? selected['previewUrl']);
        actualQuality = 'large';
      }
    } else if (quality == 'large') {
      locator = pwStr(selected['largeUrl'] ?? selected['mediumUrl'] ?? selected['previewUrl']);
      actualQuality = 'large';
    } else if (quality == 'thumbnail' || quality == 'small') {
      locator = pwStr(selected['previewUrl'] ?? selected['mediumUrl']);
      actualQuality = quality;
    } else {
      locator = pwStr(selected['mediumUrl'] ?? selected['previewUrl']);
      actualQuality = 'medium';
    }
    final verified = pwPximgUrl(locator);
    if (verified == null) return pwError('content');
    return {
      'kind': 'http',
      'quality': actualQuality,
      'locator': verified,
      'mimeType': actualQuality == 'original'
          ? (pwStr(selected['mimeType']).isNotEmpty
              ? pwStr(selected['mimeType'])
              : pwMimeFromUrl(verified))
          : pwMimeFromUrl(verified),
      'headers': pwMediaHeaders(),
    };
  }

  if (op == 'creator') return await pwCreator(pwStr(p['id']), session);

  if (op == 'resolveCreator') {
    final target = pwStr(p['url'] ?? p['id'] ?? p['query']);
    final uid = pwUserIdFrom(target);
    if (uid == null) return {'creator': null};
    final creator = await pwCreator(uid, session);
    if (creator['_error'] != null) return creator;
    return {'creator': creator};
  }

  if (op == 'creatorWorks') {
    final uid = pwUserIdFrom(pwStr(p['id'])) ?? pwStr(p['id']);
    if (!pwDigits(uid)) return pwError('query');
    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final filters = pwMap(p['filters']);
    final type = pwStr(p['type'] ?? filters['type']);
    final allRes = await pwHttp('/ajax/user/$uid/profile/all', session, query: {'lang': 'zh'});
    if (allRes['_error'] != null) return allRes;
    final body = pwMap(pwMap(allRes['data'])['body']);
    final allIds = <String>[
      if (type != 'manga') ...pwMap(body['illusts']).keys.map((k) => '$k').where(pwDigits),
      if (type != 'illust') ...pwMap(body['manga']).keys.map((k) => '$k').where(pwDigits),
    ];
    allIds.sort((a, b) => int.parse(b).compareTo(int.parse(a)));
    final start = (page - 1) * 48;
    if (start >= allIds.length) return {'items': [], 'cursor': null};
    final slice = allIds.skip(start).take(48).toList();
    final batchRes = await pwHttp(
      '/ajax/user/$uid/profile/illusts',
      session,
      query: {
        'ids[]': slice,
        'work_category': type == 'manga'
            ? 'manga'
            : (type == 'illust' ? 'illust' : 'illustManga'),
        'is_first_page': page == 1 ? '1' : '0',
        'lang': 'zh',
      },
    );
    if (batchRes['_error'] != null) return batchRes;
    final worksMap = pwMap(pwMap(pwMap(batchRes['data'])['body'])['works']);
    final items = <Map<String, dynamic>>[];
    for (final id in slice) {
      final w = pwWorkFromAjaxSummary(worksMap[id]);
      if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
        items.add(w);
      }
    }
    return {
      'items': items,
      'cursor': start + slice.length < allIds.length ? {'page': page + 1} : null,
    };
  }

  if (op == 'creatorBookmarks') {
    final uid = pwUserIdFrom(pwStr(p['id'])) ?? pwStr(p['id']);
    return await pwBookmarksPage(
      uid: uid,
      p: p,
      config: config,
      session: session,
      allowPrivate: false,
    );
  }

  if (op == 'followingCreators') {
    final targetId = pwStr(p['id']).isEmpty ? pwStr(session['userId']) : pwStr(p['id']);
    if (!pwDigits(targetId)) return pwError('auth');
    final filters = pwMap(p['filters']);
    final isSelf = targetId == pwStr(session['userId']);
    final isPrivate = isSelf && (pwStr(p['restrict'] ?? filters['restrict']) == 'private');
    if (isPrivate && session['loggedIn'] != true) return pwError('auth');
    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final offset = (page - 1) * 24;
    final res = await pwHttp(
      '/ajax/user/$targetId/following',
      session,
      query: {
        'offset': '$offset',
        'limit': '24',
        'rest': isPrivate ? 'hide' : 'show',
        'tag': '',
        'acceptingRequests': '0',
        'lang': 'zh',
      },
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final users = pwList(body['users']);
    final total = pwInt(body['total']) ?? 0;
    final creators = <Map<String, dynamic>>[];
    for (final u in users) {
      final um = pwMap(u);
      final previews = <Map<String, dynamic>>[];
      for (final wRaw in pwList(um['illusts'])) {
        final w = pwWorkFromAjaxSummary(wRaw);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          previews.add(w);
        }
      }
      creators.add(pwCreatorCard(um, previews));
    }
    return {
      'creators': creators,
      'cursor': offset + users.length < total && users.isNotEmpty ? {'page': page + 1} : null,
    };
  }

  if (op == 'recommendedCreators') {
    if (session['loggedIn'] != true) return pwError('auth');
    final uid = pwStr(session['userId']);
    if (!pwDigits(uid)) return pwError('auth');
    final res = await pwHttp(
      '/ajax/user/$uid/recommends',
      session,
      query: {
        'userNum': '20',
        'workNum': '3',
        'isR18': config['hideRestrictedWorks'] == true ? 'false' : 'true',
        'lang': 'zh',
      },
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final thumbs = <String, Map<String, dynamic>>{};
    for (final raw in pwList(pwMap(body['thumbnails'])['illust'])) {
      final m = pwMap(raw);
      final wid = pwStr(m['id']);
      if (wid.isNotEmpty) thumbs[wid] = m;
    }
    final usersMap = <String, Map<String, dynamic>>{};
    for (final raw in pwList(body['users'])) {
      final m = pwMap(raw);
      final cid = pwStr(m['userId']);
      if (cid.isNotEmpty) usersMap[cid] = m;
    }
    final creators = <Map<String, dynamic>>[];
    for (final rec in pwList(body['recommendUsers'])) {
      final rm = pwMap(rec);
      final cid = pwStr(rm['userId']);
      final user = usersMap[cid] ?? {'userId': cid};
      final previews = <Map<String, dynamic>>[];
      for (final wid in pwList(rm['illustIds'])) {
        final w = pwWorkFromAjaxSummary(thumbs[pwStr(wid)]);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          previews.add(w);
        }
      }
      creators.add(pwCreatorCard(user, previews));
    }
    return {'creators': creators, 'cursor': null};
  }

  if (op == 'related') {
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final rawCursor = pwMap(pwMap(p['cursor'])['raw']);
    if (p['cursor'] != null && rawCursor['nextIds'] is List) {
      final nextIds = pwList(rawCursor['nextIds']).map((e) => '$e').where(pwDigits).toList();
      final slice = nextIds.take(18).toList();
      if (slice.isEmpty) return {'items': [], 'cursor': null};
      final rest = nextIds.skip(slice.length).toList();
      final res = await pwHttp(
        '/ajax/illust/recommend/illusts',
        session,
        query: {'illust_ids[]': slice, 'lang': 'zh'},
      );
      if (res['_error'] != null) return res;
      final rows = pwList(pwMap(pwMap(res['data'])['body'])['illusts']);
      final items = <Map<String, dynamic>>[];
      for (final r in rows) {
        final w = pwWorkFromAjaxSummary(r);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(w);
        }
      }
      return {
        'items': items,
        'cursor': rest.isNotEmpty ? {'raw': {'nextIds': rest}} : null,
      };
    }
    final res = await pwHttp(
      '/ajax/illust/$id/recommend/init',
      session,
      query: {'limit': '18', 'lang': 'zh'},
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final rows = pwList(body['illusts']);
    final nextIds = pwList(body['nextIds']).map((e) => '$e').where(pwDigits).toList();
    final items = <Map<String, dynamic>>[];
    for (final r in rows) {
      final w = pwWorkFromAjaxSummary(r);
      if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
        items.add(w);
      }
    }
    return {
      'items': items,
      'cursor': nextIds.isNotEmpty ? {'raw': {'nextIds': nextIds}} : null,
    };
  }

  if (op == 'series') {
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final res = await pwHttp('/ajax/series/$id', session, query: {'p': '$page', 'lang': 'zh'});
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final thumbs = <String, Map<String, dynamic>>{};
    for (final raw in pwList(pwMap(body['thumbnails'])['illust'])) {
      final m = pwMap(raw);
      final wid = pwStr(m['id']);
      if (wid.isNotEmpty) thumbs[wid] = m;
    }
    final pageSeries = pwList(pwMap(body['page'])['series']);
    final items = <Map<String, dynamic>>[];
    for (final entry in pageSeries) {
      final wid = pwStr(pwMap(entry)['workId']);
      final w = pwWorkFromAjaxSummary(thumbs[wid]);
      if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
        items.add(w);
      }
    }
    var detail = <String, dynamic>{};
    for (final s in pwList(body['illustSeries'])) {
      final sm = pwMap(s);
      if (pwStr(sm['id']) == id) {
        detail = sm;
        break;
      }
    }
    final total = pwInt(pwMap(body['page'])['total']) ?? pwInt(detail['total']) ?? 0;
    return {
      'items': items,
      'series': pwSeriesSummary(detail, id),
      'cursor': page * 12 < total && pageSeries.isNotEmpty ? {'page': page + 1} : null,
    };
  }

  if (op == 'watchlist') {
    if (session['loggedIn'] != true) return pwError('auth');
    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final res = await pwHttp(
      '/ajax/watch_list/manga',
      session,
      query: {'p': '$page', 'new': '1', 'lang': 'zh'},
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final seriesList = pwList(pwMap(body['thumbnails'])['illustSeries']);
    final records = <Map<String, dynamic>>[];
    for (final s in seriesList) {
      final sm = pwMap(s);
      final count = pwInt(sm['total'] ?? sm['publishedContentCount']) ?? 0;
      records.add({
        ...pwSeriesSummary(sm, pwStr(sm['id'])),
        'subtitle': '$count 部作品',
        'subtitleKey': 'worksCount',
        'subtitleArgs': {'p0': count},
        'browseOperation': 'series',
      });
    }
    final total = pwInt(pwMap(body['page'])['total']) ?? 0;
    return {
      'records': records,
      'cursor': page * 20 < total && records.isNotEmpty ? {'page': page + 1} : null,
    };
  }

  if (op == 'watchSeries') {
    if (session['loggedIn'] != true) return pwError('auth');
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final ready = await pwEnsureCsrf(session);
    if (ready['_error'] != null) return ready;
    final watch = p['value'] == true;
    final res = await pwHttp(
      watch ? '/ajax/series/$id/watch' : '/ajax/series/$id/unwatch',
      ready,
      method: 'POST',
      includeCsrf: true,
      contentType: 'application/json',
      data: <String, dynamic>{},
    );
    if (res['_error'] != null) return res;
    if (pwMap(res['data'])['error'] == true) return pwError('source');
    return {'ok': true, 'isWatched': watch};
  }

  if (op == 'comments') {
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final offset = (page - 1) * 20;
    final res = await pwHttp(
      '/ajax/illusts/comments/roots',
      session,
      query: {'illust_id': id, 'offset': '$offset', 'limit': '20', 'lang': 'zh'},
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final rows = pwList(body['comments']);
    return {
      'comments': [for (final r in rows) pwCommentJson(pwMap(r))],
      'cursor': body['hasNext'] == true ? {'page': page + 1} : null,
    };
  }

  if (op == 'commentReplies') {
    final cid = pwStr(p['id']);
    if (!pwDigits(cid)) return pwError('query');
    final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    final res = await pwHttp(
      '/ajax/illusts/comments/replies',
      session,
      query: {'comment_id': cid, 'page': '$page', 'lang': 'zh'},
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final rows = pwList(body['comments']);
    return {
      'comments': [for (final r in rows) pwCommentJson(pwMap(r))],
      'cursor': body['hasNext'] == true ? {'page': page + 1} : null,
    };
  }

  if (op == 'sendComment') {
    if (session['loggedIn'] != true) return pwError('auth');
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final text = pwStr(p['text']).trim();
    if (text.isEmpty || text.length > 1000) {
      return pwMessageError('commentLengthError', 'input');
    }
    final ready = await pwEnsureCsrf(session);
    if (ready['_error'] != null) return ready;
    var authorUserId = pwStr(p['authorUserId']);
    if (!pwDigits(authorUserId)) {
      final detail = await pwHttp('/ajax/illust/$id', ready, query: {'lang': 'zh'});
      if (detail['_error'] != null) return detail;
      authorUserId = pwStr(pwMap(pwMap(detail['data'])['body'])['userId']);
    }
    final payload = <String, dynamic>{
      'type': 'comment',
      'illust_id': id,
      if (pwDigits(authorUserId)) 'author_user_id': authorUserId,
      'comment': text,
      if (p['parentId'] != null && pwDigits(p['parentId']))
        'parent_id': pwStr(p['parentId']),
    };
    final res = await pwHttp(
      '/rpc/post_comment.php',
      ready,
      method: 'POST',
      includeCsrf: true,
      contentType: 'application/x-www-form-urlencoded',
      data: payload,
    );
    if (res['_error'] != null) return res;
    if (pwMap(res['data'])['error'] == true) return pwError('source');
    return {'ok': true};
  }

  if (op == 'bookmarkInfo') {
    if (session['loggedIn'] != true) return pwError('auth');
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final detail = await pwHttp('/ajax/illust/$id', session, query: {'lang': 'zh'});
    if (detail['_error'] != null) return detail;
    final body = pwMap(pwMap(detail['data'])['body']);
    final bm = pwMap(body['bookmarkData']);
    final workTags = pwTagsFrom(pwMap(body['tags'])['tags']).map((t) => pwStr(t['name'])).toList();
    final registered = <String>[];
    if (bm['id'] != null) {
      final bTagsRes = await pwHttp(
        '/ajax/illusts/bookmarks/tags',
        session,
        query: {'illust_id': id, 'lang': 'zh'},
      );
      if (bTagsRes['_error'] == null) {
        for (final t in pwList(pwMap(pwMap(bTagsRes['data'])['body'])['tags'])) {
          final name = t is Map ? pwStr(t['tag'] ?? t['name']) : pwStr(t);
          if (name.isNotEmpty) registered.add(name);
        }
      }
    }
    final candidates = <String>[...workTags];
    for (final t in registered) {
      if (!candidates.contains(t)) candidates.add(t);
    }
    return {
      'value': bm.isNotEmpty,
      'restrict': bm['private'] == true ? 'private' : 'public',
      'tags': registered.join(', '),
      'tagCandidates': candidates,
    };
  }

  if (op == 'bookmarkTags') {
    if (session['loggedIn'] != true) return pwError('auth');
    final uid = pwStr(session['userId']);
    if (!pwDigits(uid)) return pwError('auth');
    final filters = pwMap(p['filters']);
    final isPrivate = pwStr(p['restrict'] ?? filters['restrict']) == 'private';
    final res = await pwHttp(
      '/ajax/user/$uid/illusts/bookmark/tags',
      session,
      query: {'lang': 'zh'},
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final rows = pwList(body[isPrivate ? 'private' : 'public']);
    return {
      'tags': [
        {'name': '未分類', 'label': '未分类', 'labelKey': 'uncategorized'},
        for (final r in rows)
          if (pwStr(pwMap(r)['tag']).isNotEmpty)
            {
              'name': pwStr(pwMap(r)['tag']),
              if (pwInt(pwMap(r)['cnt']) != null) 'count': pwInt(pwMap(r)['cnt']),
            },
      ],
      'cursor': null,
    };
  }

  if (op == 'followInfo') {
    if (session['loggedIn'] != true) return pwError('auth');
    final uid = pwStr(p['id']);
    if (!pwDigits(uid)) return pwError('query');
    final res = await pwHttp('/ajax/user/$uid', session, query: {'full': '1', 'lang': 'zh'});
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    return {
      'value': body['isFollowed'] == true,
      'restrict': body['isFollowedPrivate'] == true ? 'private' : 'public',
    };
  }

  if (op == 'favorite' || op == 'editFavorite') {
    if (session['loggedIn'] != true) return pwError('auth');
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final ready = await pwEnsureCsrf(session);
    if (ready['_error'] != null) return ready;
    final add = op == 'editFavorite' || p['value'] != false;
    if (add) {
      final isPrivate = p.containsKey('restrict')
          ? pwStr(p['restrict']) == 'private'
          : (p.containsKey('private')
              ? p['private'] == true
              : config['privateBookmark'] == true);
      final rawTags = pwStr(p['tags'] ?? config['defaultBookmarkTags']);
      final tags = <String>[];
      for (final part in rawTags.split(RegExp(r'[,，\n]'))) {
        final t = part.trim();
        if (t.isNotEmpty && !tags.contains(t)) tags.add(t);
      }
      if (op == 'favorite' && config['bookmarkWithWorkTags'] == true) {
        final work = await pwGetWork(id, ready);
        if (work['_error'] == null) {
          for (final t in pwList(work['tags'])) {
            final name = pwStr(pwMap(t)['name']).trim();
            if (name.isNotEmpty && !tags.contains(name)) tags.add(name);
          }
        }
      }
      final res = await pwHttp(
        '/ajax/illusts/bookmarks/add',
        ready,
        method: 'POST',
        includeCsrf: true,
        contentType: 'application/json',
        data: {
          'illust_id': id,
          'restrict': isPrivate ? 1 : 0,
          'comment': '',
          'tags': tags,
        },
      );
      if (res['_error'] != null) return res;
      if (pwMap(res['data'])['error'] == true) return pwError('source');
      return {'ok': true, 'favorited': true};
    }
    final detail = await pwHttp('/ajax/illust/$id', ready, query: {'lang': 'zh'});
    if (detail['_error'] != null) return detail;
    final bookmarkId = pwStr(
      pwMap(pwMap(pwMap(detail['data'])['body'])['bookmarkData'])['id'],
    );
    if (!pwDigits(bookmarkId)) return {'ok': true, 'favorited': false};
    final del = await pwHttp(
      '/ajax/illusts/bookmarks/delete',
      ready,
      method: 'POST',
      includeCsrf: true,
      contentType: 'application/x-www-form-urlencoded',
      data: {'bookmark_id': bookmarkId},
    );
    if (del['_error'] != null) return del;
    if (pwMap(del['data'])['error'] == true) return pwError('source');
    return {'ok': true, 'favorited': false};
  }

  if (op == 'follow' || op == 'editFollow') {
    if (session['loggedIn'] != true) return pwError('auth');
    final uid = pwStr(p['id']);
    if (!pwDigits(uid)) return pwError('query');
    final ready = await pwEnsureCsrf(session);
    if (ready['_error'] != null) return ready;
    final add = p['value'] != false;
    final isPrivate = pwStr(p['restrict']) == 'private' || p['private'] == true;
    final res = await pwHttp(
      add ? '/bookmark_add.php' : '/rpc_group_setting.php',
      ready,
      method: 'POST',
      includeCsrf: true,
      contentType: 'application/x-www-form-urlencoded',
      data: add
          ? {
              'mode': 'add',
              'type': 'user',
              'user_id': uid,
              'tag': '',
              'restrict': isPrivate ? '1' : '0',
              'format': 'json',
            }
          : {'mode': 'del', 'type': 'bookuser', 'id': uid},
    );
    if (res['_error'] != null) return res;
    return {'ok': true, 'followed': add};
  }

  return pwError('unsupported');
}
