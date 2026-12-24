// Generated UI catalog: 4bf7c7b3920acf736cc79791b4b565485c9f2aa345d103338756e9db1e13116e
import 'dart:convert';
final _pluginMessageKeys = <String,String>{"Pixiv（网页版）":"name","来源筛选":"browseQueryGroup","已加载作品":"browseLoadedGroup","推荐":"home","排行":"ranking","关注新作":"following","收藏":"favorite","发现":"discover","设置":"settings","作品":"works","支持 Pixiv 网页版公开排行、作品详情与登录后 Ajax 浏览（零硬编码客户端密钥）":"scope","网页登录":"webLogin","Cookie 登录":"cookieLogin","Pixiv Cookie（含 PHPSESSID）":"cookieField","登录 Pixiv 网页版":"signInTitle","关注作者":"follow","相关作品":"related","排行榜类型":"rankingMode","每日":"rankDaily","每周":"rankWeekly","每月":"rankMonthly","新人":"rankRookie","排序方式":"searchSort","最新发布":"sortDateDesc","最早发布":"sortDateAsc","匹配范围":"searchTarget","标签部分匹配":"targetPartial","标签精确匹配":"targetExact","标题与简介":"targetTitle","默认排行榜类型":"settingRankingMode","AI 作品过滤策略":"settingAiPolicy","正常显示":"aiAllow","仅搜索中隐藏":"aiHideSearch","全部列表隐藏":"aiHideAll","隐藏 R-18 / R-18G 作品":"settingHideRestricted","在排行、推荐、关注与搜索列表中过滤限制级作品":"settingHideRestrictedHint","请求参数无效":"query","请先登录 Pixiv 网页版":"auth","作品或作者不存在":"not_found","请求过于频繁，请稍后重试":"rate_limited","站点拒绝了当前请求":"blocked","网络或服务暂不可用":"network","站点响应格式异常":"content","Pixiv 返回错误":"source","当前操作暂不支持":"unsupported"};
final _pluginMessageTemplates = <String,String>{"name":"Pixiv（网页版）","browseQueryGroup":"来源筛选","browseLoadedGroup":"已加载作品","home":"推荐","ranking":"排行","following":"关注新作","favorites":"收藏","discover":"发现","settings":"设置","works":"作品","scope":"支持 Pixiv 网页版公开排行、作品详情与登录后 Ajax 浏览（零硬编码客户端密钥）","webLogin":"网页登录","cookieLogin":"Cookie 登录","cookieField":"Pixiv Cookie（含 PHPSESSID）","signInTitle":"登录 Pixiv 网页版","favorite":"收藏","follow":"关注作者","related":"相关作品","rankingMode":"排行榜类型","rankDaily":"每日","rankWeekly":"每周","rankMonthly":"每月","rankRookie":"新人","searchSort":"排序方式","sortDateDesc":"最新发布","sortDateAsc":"最早发布","searchTarget":"匹配范围","targetPartial":"标签部分匹配","targetExact":"标签精确匹配","targetTitle":"标题与简介","settingRankingMode":"默认排行榜类型","settingAiPolicy":"AI 作品过滤策略","aiAllow":"正常显示","aiHideSearch":"仅搜索中隐藏","aiHideAll":"全部列表隐藏","settingHideRestricted":"隐藏 R-18 / R-18G 作品","settingHideRestrictedHint":"在排行、推荐、关注与搜索列表中过滤限制级作品","query":"请求参数无效","auth":"请先登录 Pixiv 网页版","not_found":"作品或作者不存在","rate_limited":"请求过于频繁，请稍后重试","blocked":"站点拒绝了当前请求","network":"网络或服务暂不可用","content":"站点响应格式异常","source":"Pixiv 返回错误","unsupported":"当前操作暂不支持"};
// Tables are generated from this plugin's authored catalog, never a shared lexicon.
String? pluginTextKey(String value) => _pluginMessageKeys[value];

String pluginTextFallback(String key, [Map<String, dynamic> args = const {}]) {
  final template = _pluginMessageTemplates[key] ?? key;
  return template.replaceAllMapped(
    RegExp(r'\{([a-zA-Z]\w*)\}'),
    (match) => '${args[match[1]] ?? match[0]}',
  );
}

// Pure WebView-session Pixiv Web Ajax plugin (P1).
// Zero embedded OAuth client credentials or third-party app secrets.
Map pwMap(dynamic v) => v is Map ? v : {};
List pwList(dynamic v) => v is List ? v : [];
String pwStr(dynamic v) => v == null ? '' : '$v';
bool pwDigits(dynamic v) => RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(pwStr(v));

Map pwError(String code) => <String, dynamic>{
  '_error': pluginTextFallback(code),
  'messageKey': code,
  'code': code,
};

String? pwPximgUrl(dynamic raw) {
  final text = pwStr(raw).trim();
  if (text.isEmpty || text.length > 1024) return null;
  final uri = Uri.tryParse(text);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.port != 443 ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      !uri.host.endsWith('.pximg.net')) {
    return null;
  }
  return uri.toString();
}

Map pwFilterCookies(dynamic raw) {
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

Map pwParseCookieHeader(String raw) {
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
    RegExp(r'&quot;token&quot;\s*:\s*&quot;([a-f0-9]{32,128})&quot;'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(text);
    if (m != null && (m.group(1) ?? '').isNotEmpty) return m.group(1)!;
  }
  return '';
}

Future<Map> pwSession() async {
  final creds = pwMap(await hostCall('credentials', {}));
  Map cookies = {};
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
  return <String, dynamic>{
    'cookies': cookies,
    'loggedIn': phpsessid.isNotEmpty,
    'userId': userId,
    'csrfToken': pwStr(creds['csrfToken']),
    'accountName': pwStr(creds['accountName']),
  };
}

Future<Map> pwHttp(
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
    await hostCall('http', <String, dynamic>{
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

String pwRating(int xRestrict) {
  if (xRestrict >= 2) return 'r18g';
  if (xRestrict == 1) return 'r18';
  return 'g';
}

bool pwAllowedByConfig(Map work, Map config, {required bool isSearch}) {
  if (config['hideRestrictedWorks'] == true && work['rating'] != 'g') {
    return false;
  }
  final aiPolicy = pwStr(config['aiWorkPolicy']);
  final isAi = work['_aiType'] == 2;
  if (isAi &&
      (aiPolicy == 'hideAll' || (aiPolicy == 'hideSearch' && isSearch))) {
    return false;
  }
  return true;
}

Map? pwWorkFromAjaxSummary(dynamic raw) {
  final m = pwMap(raw);
  final id = pwStr(m['id'] ?? m['illustId']);
  if (!pwDigits(id)) return null;
  final thumb = pwPximgUrl(m['url'] ?? pwMap(m['urls'])['thumb']);
  if (thumb == null) return null;
  final medium = pwPximgUrl(pwMap(m['urls'])['regular']) ?? thumb;
  final original = pwPximgUrl(pwMap(m['urls'])['original']) ?? medium;
  final xRestrict = m['xRestrict'] is int ? m['xRestrict'] as int : 0;
  final aiType = m['aiType'] is int ? m['aiType'] as int : 0;
  final uid = pwStr(m['userId']);
  final uname = pwStr(m['userName']);
  final tags = <Map>[];
  for (final t in pwList(m['tags']).take(60)) {
    final name = t is Map ? pwStr(t['tag']) : pwStr(t);
    if (name.isNotEmpty) tags.add(<String, dynamic>{'name': name});
  }
  final pageCount = m['pageCount'] is int && (m['pageCount'] as int) > 0
      ? m['pageCount'] as int
      : 1;
  return <String, dynamic>{
    'id': id,
    'title': pwStr(m['title']).isEmpty ? 'Pixiv #$id' : pwStr(m['title']),
    'rating': pwRating(xRestrict),
    '_aiType': aiType,
    'pageCount': pageCount,
    'pageUrl': 'https://www.pixiv.net/artworks/$id',
    if (pwDigits(uid)) 'creator': <String, dynamic>{'id': uid, 'name': uname.isEmpty ? uid : uname},
    'tags': tags,
    if (m['bookmarkData'] is Map) 'isFavorited': true,
    'assets': [
      <String, dynamic>{
        'id': '${id}_p0',
        'kind': 'image',
        'previewUrl': thumb,
        'mediumUrl': medium,
        'originalUrl': original,
        'mimeType': original.toLowerCase().endsWith('.png')
            ? 'image/png'
            : 'image/jpeg',
        'headers': <String, dynamic>{'Referer': 'https://www.pixiv.net/'},
      },
    ],
  };
}

Map? pwWorkFromRankingRow(dynamic raw) {
  final m = pwMap(raw);
  final id = pwStr(m['illust_id']);
  if (!pwDigits(id)) return null;
  final thumb = pwPximgUrl(m['url']);
  if (thumb == null) return null;
  final uid = pwStr(m['user_id']);
  final uname = pwStr(m['user_name']);
  final rating = m['illust_content_type'] is Map &&
          pwMap(m['illust_content_type'])['sexual'] is int &&
          (pwMap(m['illust_content_type'])['sexual'] as int) > 0
      ? 'r18'
      : 'g';
  return <String, dynamic>{
    'id': id,
    'title': pwStr(m['title']).isEmpty ? 'Pixiv #$id' : pwStr(m['title']),
    'rating': rating,
    '_aiType': m['illust_ai_type'] is int ? m['illust_ai_type'] as int : 0,
    'pageCount': int.tryParse(pwStr(m['illust_page_count'])) ?? 1,
    'pageUrl': 'https://www.pixiv.net/artworks/$id',
    if (pwDigits(uid)) 'creator': <String, dynamic>{'id': uid, 'name': uname.isEmpty ? uid : uname},
    'tags': [
      for (final t in pwList(m['tags']).take(60))
        if (pwStr(t).isNotEmpty) <String, dynamic>{'name': pwStr(t)},
    ],
    'assets': [
      <String, dynamic>{
        'id': '${id}_p0',
        'kind': 'image',
        'previewUrl': thumb,
        'mediumUrl': thumb,
        'mimeType': 'image/jpeg',
        'headers': <String, dynamic>{'Referer': 'https://www.pixiv.net/'},
      },
    ],
  };
}

Map pwStripInternal(Map work) {
  final copy = Map<String, dynamic>.from(work);
  copy.remove('_aiType');
  return copy;
}

Future<Map> pwCompleteAuth(Map p) async {
  Map cookies = {};
  if (p['cookies'] is Map) {
    cookies = pwFilterCookies(p['cookies']);
  } else if (p['cookie'] is String) {
    cookies = pwParseCookieHeader(p['cookie'] as String);
  }
  final phpsessid = pwStr(cookies['PHPSESSID']);
  if (phpsessid.isEmpty) return pwError('auth');
  final session = <String, dynamic>{'cookies': cookies, 'loggedIn': true};
  final probe = await pwHttp(
    '/ajax/user/extra',
    session,
    query: <String, dynamic>{'lang': 'zh'},
  );
  if (probe['_error'] != null) return probe;
  final body = pwMap(probe['data']);
  if (body['error'] == true) return pwError('auth');
  var userId = pwExtractUserIdFromSession(phpsessid);
  var accountName = '';
  var csrfToken = '';
  final home = await pwHttp('/', session, responseType: 'text');
  if (home['_error'] == null) {
    final html = pwStr(home['data']);
    csrfToken = pwExtractCsrfToken(html);
    final nameMatch = RegExp(r'"name"\s*:\s*"([^"]{1,120})"').firstMatch(html);
    if (nameMatch != null) accountName = nameMatch.group(1) ?? '';
  }
  if (userId.isEmpty) {
    final uid = pwStr(pwMap(body['body'])['userId']);
    if (pwDigits(uid)) userId = uid;
  }
  if (userId.isEmpty) return pwError('auth');
  for (final entry in <String, dynamic>{
    'authToken': jsonEncode(cookies),
    'userId': userId,
    if (accountName.isNotEmpty) 'accountName': accountName,
    if (csrfToken.isNotEmpty) 'csrfToken': csrfToken,
  }.entries) {
    await hostCall('secretWrite', <String, dynamic>{'field': entry.key, 'value': entry.value});
  }
  return <String, dynamic>{'ok': true, 'userId': userId};
}

Future<Map> pwEnsureCsrf(Map session) async {
  if (pwStr(session['csrfToken']).isNotEmpty) return session;
  final home = await pwHttp('/', session, responseType: 'text');
  if (home['_error'] != null) return home;
  final token = pwExtractCsrfToken(home['data']);
  if (token.isEmpty) return pwError('auth');
  session['csrfToken'] = token;
  await hostCall('secretWrite', <String, dynamic>{'field': 'csrfToken', 'value': token});
  return session;
}

Future<Map> pwGetWork(String id, Map session) async {
  if (!pwDigits(id)) return pwError('query');
  final res = await pwHttp('/ajax/illust/$id', session, query: <String, dynamic>{'lang': 'zh'});
  if (res['_error'] != null) return res;
  final data = pwMap(res['data']);
  if (data['error'] == true) return pwError('not_found');
  final body = pwMap(data['body']);
  final base = pwWorkFromAjaxSummary(<String, dynamic>{
    ...body,
    'tags': pwList(pwMap(body['tags'])['tags']),
  });
  if (base == null) return pwError('content');
  final pagesRes = await pwHttp(
    '/ajax/illust/$id/pages',
    session,
    query: <String, dynamic>{'lang': 'zh'},
  );
  if (pagesRes['_error'] == null) {
    final pData = pwMap(pagesRes['data']);
    final rows = pwList(pData['body']);
    final assets = <Map>[];
    for (var i = 0; i < rows.length && i < 200; i++) {
      final urls = pwMap(pwMap(rows[i])['urls']);
      final preview = pwPximgUrl(urls['thumb_mini'] ?? urls['small']);
      final medium = pwPximgUrl(urls['regular']) ?? preview;
      final original = pwPximgUrl(urls['original']) ?? medium;
      if (preview == null || original == null) continue;
      assets.add(<String, dynamic>{
        'id': '${id}_p$i',
        'kind': 'image',
        'previewUrl': preview,
        'mediumUrl': medium,
        'originalUrl': original,
        'width': pwMap(rows[i])['width'],
        'height': pwMap(rows[i])['height'],
        'mimeType': original.toLowerCase().endsWith('.png')
            ? 'image/png'
            : 'image/jpeg',
        'headers': <String, dynamic>{'Referer': 'https://www.pixiv.net/'},
      });
    }
    if (assets.isNotEmpty) base['assets'] = assets;
  }
  final desc = pwStr(body['description']);
  if (desc.isNotEmpty) base['description'] = desc;
  return pwStripInternal(base);
}

Future<dynamic> _sourcePlugin(Map request) async {
  final op = request['operation'];
  if (op == 'describe') {
    return <String, dynamic>{
      'operations': [
        'browse',
        'search',
        'searchSuggestions',
        'getWork',
        'resolveMedia',
        'creator',
        'creatorWorks',
        'related',
        'favorite',
        'follow',
        'beginAuth',
        'completeAuth',
        'signOut',
      ],
      'entries': [
        <String, dynamic>{
          'id': 'ranking',
          'label': '排行',
          'labelKey': 'ranking',
          'layoutPreset': 'editorial_masonry',
        },
        <String, dynamic>{
          'id': 'home',
          'label': '推荐',
          'labelKey': 'home',
          'layoutPreset': 'editorial_masonry',
        },
        <String, dynamic>{
          'id': 'following',
          'label': '关注新作',
          'labelKey': 'following',
          'layoutPreset': 'editorial_masonry',
        },
        <String, dynamic>{
          'id': 'favorites',
          'label': '收藏',
          'labelKey': 'favorites',
          'layoutPreset': 'editorial_masonry',
        },
      ],
      'navigation': <String, dynamic>{
        'startDestination': 'discover',
        'destinations': [
          <String, dynamic>{
            'id': 'discover',
            'label': '发现',
            'labelKey': 'discover',
            'icon': 'discover',
            'entries': ['ranking', 'home'],
          },
          <String, dynamic>{
            'id': 'following',
            'section': 'activity',
            'label': '关注新作',
            'labelKey': 'following',
            'icon': 'following',
            'entries': ['following'],
          },
          <String, dynamic>{
            'id': 'favorites',
            'section': 'personal',
            'label': '收藏',
            'labelKey': 'favorites',
            'icon': 'favorites',
            'entries': ['favorites'],
          },
          <String, dynamic>{
            'id': 'settings',
            'label': '设置',
            'labelKey': 'settings',
            'icon': 'settings',
            'kind': 'settings',
          },
        ],
      },
      'browseSpecs': [
        <String, dynamic>{
          'operation': 'browse',
          'entry': 'ranking',
          'filters': [
            <String, dynamic>{
              'key': 'mode',
              'type': 'select',
              'label': '排行榜类型',
              'labelKey': 'rankingMode',
              'default': 'daily',
              'options': [
                <String, dynamic>{'value': 'daily', 'label': '每日', 'labelKey': 'rankDaily'},
                <String, dynamic>{'value': 'weekly', 'label': '每周', 'labelKey': 'rankWeekly'},
                <String, dynamic>{'value': 'monthly', 'label': '每月', 'labelKey': 'rankMonthly'},
                <String, dynamic>{'value': 'rookie', 'label': '新人', 'labelKey': 'rankRookie'},
              ],
            },
          ],
        },
        <String, dynamic>{
          'operation': 'search',
          'filters': [
            <String, dynamic>{
              'key': 'target',
              'type': 'select',
              'label': '匹配范围',
              'labelKey': 'searchTarget',
              'default': 's_tag',
              'options': [
                <String, dynamic>{'value': 's_tag', 'label': '标签部分匹配', 'labelKey': 'targetPartial'},
                <String, dynamic>{'value': 's_tag_full', 'label': '标签精确匹配', 'labelKey': 'targetExact'},
                <String, dynamic>{'value': 's_tc', 'label': '标题与简介', 'labelKey': 'targetTitle'},
              ],
            },
          ],
          'sorts': [
            <String, dynamic>{'value': 'date_d', 'label': '最新发布', 'labelKey': 'sortDateDesc'},
            <String, dynamic>{'value': 'date', 'label': '最早发布', 'labelKey': 'sortDateAsc'},
          ],
          'defaults': <String, dynamic>{'sort': 'date_d'},
        },
      ],
      'search': <String, dynamic>{
        'defaultEntry': 'ranking',
        'suggestions': true,
        'scope': '支持 Pixiv 网页版公开排行、作品详情与登录后 Ajax 浏览（零硬编码客户端密钥）',
        'scopeKey': 'scope',
        'targets': [
          <String, dynamic>{'id': 'works', 'label': '作品', 'labelKey': 'works'},
        ],
        'inputs': [
          <String, dynamic>{'type': 'work', 'kind': 'numeric'},
          <String, dynamic>{'type': 'creator', 'kind': 'numeric'},
          <String, dynamic>{
            'type': 'work',
            'kind': 'url',
            'hosts': ['www.pixiv.net', 'pixiv.net'],
            'pathMarker': 'artworks',
          },
          <String, dynamic>{
            'type': 'creator',
            'kind': 'url',
            'hosts': ['www.pixiv.net', 'pixiv.net'],
            'pathMarker': 'users',
          },
        ],
      },
      'auth': <String, dynamic>{
        'kind': 'webview',
        'label': '登录 Pixiv 网页版',
        'labelKey': 'signInTitle',
        'requiredFields': ['authToken'],
        'methods': [
          <String, dynamic>{'id': 'webview', 'label': '网页登录', 'labelKey': 'webLogin'},
          <String, dynamic>{'id': 'cookie', 'label': 'Cookie 登录', 'labelKey': 'cookieLogin'},
        ],
        'publicReads': [
          <String, dynamic>{'operation': 'browse', 'parameters': <String, dynamic>{'entry': 'ranking'}},
          <String, dynamic>{'operation': 'getWork'},
          <String, dynamic>{'operation': 'creator'},
          <String, dynamic>{'operation': 'creatorWorks'},
          <String, dynamic>{'operation': 'search'},
          <String, dynamic>{'operation': 'searchSuggestions'},
          <String, dynamic>{'operation': 'related'},
          <String, dynamic>{'operation': 'resolveMedia'},
        ],
      },
      'mediaQualities': ['medium', 'original'],
      'settings': [
        <String, dynamic>{
          'key': 'defaultRankingMode',
          'group': 'content',
          'type': 'select',
          'default': 'daily',
          'label': '默认排行榜类型',
          'labelKey': 'settingRankingMode',
          'options': [
            <String, dynamic>{'value': 'daily', 'label': '每日', 'labelKey': 'rankDaily'},
            <String, dynamic>{'value': 'weekly', 'label': '每周', 'labelKey': 'rankWeekly'},
            <String, dynamic>{'value': 'monthly', 'label': '每月', 'labelKey': 'rankMonthly'},
            <String, dynamic>{'value': 'rookie', 'label': '新人', 'labelKey': 'rankRookie'},
          ],
        },
        <String, dynamic>{
          'key': 'aiWorkPolicy',
          'group': 'content',
          'type': 'select',
          'default': 'allow',
          'label': 'AI 作品过滤策略',
          'labelKey': 'settingAiPolicy',
          'options': [
            <String, dynamic>{'value': 'allow', 'label': '正常显示', 'labelKey': 'aiAllow'},
            <String, dynamic>{'value': 'hideSearch', 'label': '仅搜索中隐藏', 'labelKey': 'aiHideSearch'},
            <String, dynamic>{'value': 'hideAll', 'label': '全部列表隐藏', 'labelKey': 'aiHideAll'},
          ],
        },
        <String, dynamic>{
          'key': 'hideRestrictedWorks',
          'group': 'content',
          'type': 'boolean',
          'default': false,
          'label': '隐藏 R-18 / R-18G 作品',
          'labelKey': 'settingHideRestricted',
          'hint': '在排行、推荐、关注与搜索列表中过滤限制级作品',
          'hintKey': 'settingHideRestrictedHint',
        },
      ],
      'actions': [
        <String, dynamic>{'id': 'favorite', 'label': '收藏', 'labelKey': 'favorite', 'toggle': true},
        <String, dynamic>{'id': 'follow', 'label': '关注作者', 'labelKey': 'follow', 'scope': 'creator', 'toggle': true},
        <String, dynamic>{'id': 'related', 'label': '相关作品', 'labelKey': 'related', 'page': true},
      ],
    };
  }

  final p = pwMap(request['parameters']);
  final config = pwMap(request['config']);

  if (op == 'beginAuth') {
    final method = pwStr(p['method']);
    if (method == 'cookie') {
      return <String, dynamic>{
        'kind': 'form',
        'label': 'Cookie 登录',
        'labelKey': 'cookieLogin',
        'fields': [
          <String, dynamic>{
            'key': 'cookie',
            'label': 'Pixiv Cookie（含 PHPSESSID）',
            'labelKey': 'cookieField',
            'secret': true,
            'required': true,
          },
        ],
      };
    }
    return <String, dynamic>{
      'kind': 'webview',
      'url': 'https://accounts.pixiv.net/login?return_to=https%3A%2F%2Fwww.pixiv.net%2F',
      'captureCookies': true,
      'cookieDomain': 'https://www.pixiv.net',
      'requiredCookies': ['PHPSESSID'],
      'allowedNavigationHosts': ['accounts.pixiv.net', 'www.pixiv.net'],
      'label': '登录 Pixiv 网页版',
      'labelKey': 'signInTitle',
    };
  }
  if (op == 'completeAuth') return await pwCompleteAuth(p);
  if (op == 'signOut') {
    for (final key in ['authToken', 'csrfToken', 'userId', 'accountName']) {
      await hostCall('secretWrite', <String, dynamic>{'field': key, 'value': ''});
    }
    return <String, dynamic>{'ok': true};
  }

  final session = await pwSession();

  if (op == 'browse') {
    final entry = pwStr(p['entry']).isEmpty ? 'ranking' : pwStr(p['entry']);
    final page = int.tryParse(pwStr(pwMap(p['cursor'])['page'])) ?? 1;
    if (page < 1 || page > 200) return pwError('query');
    if (entry == 'ranking') {
      final mode = pwStr(pwMap(p['filters'])['mode']).isNotEmpty
          ? pwStr(pwMap(p['filters'])['mode'])
          : (pwStr(config['defaultRankingMode']).isNotEmpty
              ? pwStr(config['defaultRankingMode'])
              : 'daily');
      if (!['daily', 'weekly', 'monthly', 'rookie'].contains(mode)) {
        return pwError('query');
      }
      final res = await pwHttp(
        '/ranking.php',
        session,
        query: <String, dynamic>{'mode': mode, 'content': 'illust', 'format': 'json', 'p': '$page'},
      );
      if (res['_error'] != null) return res;
      final data = pwMap(res['data']);
      final contents = pwList(data['contents']);
      final items = <Map>[];
      for (final row in contents) {
        final w = pwWorkFromRankingRow(row);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(pwStripInternal(w));
        }
      }
      final next = data['next'];
      return <String, dynamic>{
        'items': items,
        'cursor': next is int && next > page ? <String, dynamic>{'page': next} : null,
      };
    }
    if (session['loggedIn'] != true) return pwError('auth');
    if (entry == 'home') {
      final res = await pwHttp(
        '/ajax/top/illust',
        session,
        query: <String, dynamic>{'mode': 'all', 'lang': 'zh'},
      );
      if (res['_error'] != null) return res;
      final body = pwMap(pwMap(res['data'])['body']);
      final thumbMap = pwMap(pwMap(body['thumbnails'])['illust']);
      final items = <Map>[];
      for (final raw in pwList(thumbMap.values.toList())) {
        final w = pwWorkFromAjaxSummary(raw);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(pwStripInternal(w));
        }
      }
      return <String, dynamic>{'items': items, 'cursor': null};
    }
    if (entry == 'following') {
      final res = await pwHttp(
        '/ajax/follow_latest/illust',
        session,
        query: <String, dynamic>{'p': '$page', 'mode': 'all', 'lang': 'zh'},
      );
      if (res['_error'] != null) return res;
      final body = pwMap(pwMap(res['data'])['body']);
      final list = pwList(pwMap(body['thumbnails'])['illust']);
      final items = <Map>[];
      for (final raw in list) {
        final w = pwWorkFromAjaxSummary(raw);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(pwStripInternal(w));
        }
      }
      return <String, dynamic>{
        'items': items,
        'cursor': list.isNotEmpty ? <String, dynamic>{'page': page + 1} : null,
      };
    }
    if (entry == 'favorites') {
      final uid = pwStr(session['userId']);
      if (!pwDigits(uid)) return pwError('auth');
      final offset = (page - 1) * 48;
      final res = await pwHttp(
        '/ajax/user/$uid/illusts/bookmarks',
        session,
        query: <String, dynamic>{'tag': '', 'offset': '$offset', 'limit': '48', 'rest': 'show', 'lang': 'zh'},
      );
      if (res['_error'] != null) return res;
      final body = pwMap(pwMap(res['data'])['body']);
      final works = pwList(body['works']);
      final total = body['total'] is int ? body['total'] as int : 0;
      final items = <Map>[];
      for (final raw in works) {
        final w = pwWorkFromAjaxSummary(raw);
        if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
          items.add(pwStripInternal(w));
        }
      }
      return <String, dynamic>{
        'items': items,
        'cursor': offset + works.length < total ? <String, dynamic>{'page': page + 1} : null,
      };
    }
    return pwError('query');
  }

  if (op == 'search') {
    final queryText = pwStr(p['query']).trim();
    if (queryText.isEmpty || queryText.length > 256) return pwError('query');
    if (pwDigits(queryText)) {
      final w = await pwGetWork(queryText, session);
      if (w['_error'] != null) return w;
      return <String, dynamic>{'items': [w], 'cursor': null};
    }
    final page = int.tryParse(pwStr(pwMap(p['cursor'])['page'])) ?? 1;
    final filters = pwMap(p['filters']);
    final sMode = ['s_tag', 's_tag_full', 's_tc'].contains(filters['target'])
        ? pwStr(filters['target'])
        : 's_tag';
    final order = filters['sort'] == 'date' ? 'date' : 'date_d';
    final encoded = Uri.encodeComponent(queryText);
    final res = await pwHttp(
      '/ajax/search/artworks/$encoded',
      session,
      query: <String, dynamic>{
        'word': queryText,
        'order': order,
        'mode': config['hideRestrictedWorks'] == true ? 'safe' : 'all',
        'p': '$page',
        's_mode': sMode,
        'type': 'all',
        'lang': 'zh',
      },
    );
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    final illustManga = pwMap(body['illustManga']);
    final rows = pwList(illustManga['data']);
    final total = illustManga['total'] is int ? illustManga['total'] as int : 0;
    final items = <Map>[];
    for (final row in rows) {
      final w = pwWorkFromAjaxSummary(row);
      if (w != null && pwAllowedByConfig(w, config, isSearch: true)) {
        items.add(pwStripInternal(w));
      }
    }
    return <String, dynamic>{
      'items': items,
      'cursor': page * 60 < total && rows.isNotEmpty ? <String, dynamic>{'page': page + 1} : null,
    };
  }

  if (op == 'searchSuggestions') {
    final q = pwStr(p['query']).trim();
    if (q.isEmpty || q.length > 128) return <String, dynamic>{'tags': []};
    final res = await pwHttp('/rpc/cps.php', session, query: <String, dynamic>{'keyword': q, 'lang': 'zh'});
    if (res['_error'] != null) return res;
    final candidates = pwList(pwMap(res['data'])['candidates']);
    return <String, dynamic>{
      'tags': [
        for (final c in candidates.take(15))
          if (pwStr(pwMap(c)['tag_name']).isNotEmpty)
            <String, dynamic>{
              'name': pwStr(pwMap(c)['tag_name']),
              'value': pwStr(pwMap(c)['tag_name']),
            },
      ],
    };
  }

  if (op == 'getWork') return await pwGetWork(pwStr(p['id']), session);

  if (op == 'resolveMedia') {
    final workId = pwStr(p['workId']);
    final assetId = pwStr(p['assetId']);
    final quality = pwStr(p['quality']);
    final work = await pwGetWork(workId, session);
    if (work['_error'] != null) return work;
    final assets = pwList(work['assets']);
    Map? selected;
    for (final a in assets) {
      if (pwMap(a)['id'] == assetId) {
        selected = pwMap(a);
        break;
      }
    }
    selected ??= assets.isNotEmpty ? pwMap(assets.first) : null;
    if (selected == null) return pwError('not_found');
    final locator = quality == 'original'
        ? pwStr(selected['originalUrl'] ?? selected['mediumUrl'])
        : (quality == 'thumbnail' || quality == 'small'
            ? pwStr(selected['previewUrl'])
            : pwStr(selected['mediumUrl'] ?? selected['previewUrl']));
    final verified = pwPximgUrl(locator);
    if (verified == null) return pwError('content');
    return <String, dynamic>{
      'kind': 'http',
      'quality': quality.isEmpty ? 'medium' : quality,
      'locator': verified,
      'mimeType': pwStr(selected['mimeType']).isEmpty
          ? 'image/jpeg'
          : pwStr(selected['mimeType']),
      'headers': <String, dynamic>{'Referer': 'https://www.pixiv.net/'},
    };
  }

  if (op == 'creator') {
    final uid = pwStr(p['id']);
    if (!pwDigits(uid)) return pwError('query');
    final res = await pwHttp('/ajax/user/$uid', session, query: <String, dynamic>{'full': '1', 'lang': 'zh'});
    if (res['_error'] != null) return res;
    final body = pwMap(pwMap(res['data'])['body']);
    if (pwStr(body['userId']).isEmpty) return pwError('not_found');
    final avatar = pwPximgUrl(body['imageBig'] ?? body['image']);
    return <String, dynamic>{
      'id': uid,
      'name': pwStr(body['name']).isEmpty ? uid : pwStr(body['name']),
      'bio': pwStr(body['comment']),
      'profileUrl': 'https://www.pixiv.net/users/$uid',
      if (avatar != null) 'avatarUrl': avatar,
      'isFollowed': body['isFollowed'] == true,
    };
  }

  if (op == 'creatorWorks') {
    final uid = pwStr(p['id']);
    if (!pwDigits(uid)) return pwError('query');
    final page = int.tryParse(pwStr(pwMap(p['cursor'])['page'])) ?? 1;
    final allRes = await pwHttp('/ajax/user/$uid/profile/all', session, query: <String, dynamic>{'lang': 'zh'});
    if (allRes['_error'] != null) return allRes;
    final body = pwMap(pwMap(allRes['data'])['body']);
    final allIds = <String>[
      ...pwMap(body['illusts']).keys.map((k) => '$k').where(pwDigits),
      ...pwMap(body['manga']).keys.map((k) => '$k').where(pwDigits),
    ];
    allIds.sort((a, b) => int.parse(b).compareTo(int.parse(a)));
    final start = (page - 1) * 48;
    if (start >= allIds.length) return <String, dynamic>{'items': [], 'cursor': null};
    final slice = allIds.skip(start).take(48).toList();
    final batchRes = await pwHttp(
      '/ajax/user/$uid/profile/illusts',
      session,
      query: <String, dynamic>{
        'ids[]': slice,
        'work_category': 'illustManga',
        'is_first_page': page == 1 ? '1' : '0',
        'lang': 'zh',
      },
    );
    if (batchRes['_error'] != null) return batchRes;
    final worksMap = pwMap(pwMap(pwMap(batchRes['data'])['body'])['works']);
    final items = <Map>[];
    for (final id in slice) {
      final w = pwWorkFromAjaxSummary(worksMap[id]);
      if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
        items.add(pwStripInternal(w));
      }
    }
    return <String, dynamic>{
      'items': items,
      'cursor': start + slice.length < allIds.length ? <String, dynamic>{'page': page + 1} : null,
    };
  }

  if (op == 'related') {
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final res = await pwHttp(
      '/ajax/illust/$id/recommend/init',
      session,
      query: <String, dynamic>{'limit': '18', 'lang': 'zh'},
    );
    if (res['_error'] != null) return res;
    final rows = pwList(pwMap(pwMap(res['data'])['body'])['illusts']);
    final items = <Map>[];
    for (final r in rows) {
      final w = pwWorkFromAjaxSummary(r);
      if (w != null && pwAllowedByConfig(w, config, isSearch: false)) {
        items.add(pwStripInternal(w));
      }
    }
    return <String, dynamic>{'items': items, 'cursor': null};
  }

  if (op == 'favorite') {
    if (session['loggedIn'] != true) return pwError('auth');
    final id = pwStr(p['id']);
    if (!pwDigits(id)) return pwError('query');
    final ready = await pwEnsureCsrf(session);
    if (ready['_error'] != null) return ready;
    final add = p['value'] != false;
    if (add) {
      final res = await pwHttp(
        '/ajax/illusts/bookmarks/add',
        ready,
        method: 'POST',
        includeCsrf: true,
        contentType: 'application/json',
        data: <String, dynamic>{
          'illust_id': id,
          'restrict': 0,
          'comment': '',
          'tags': [],
        },
      );
      if (res['_error'] != null) return res;
      if (pwMap(res['data'])['error'] == true) return pwError('source');
      return <String, dynamic>{'ok': true, 'favorited': true};
    }
    final detail = await pwHttp('/ajax/illust/$id', ready, query: <String, dynamic>{'lang': 'zh'});
    if (detail['_error'] != null) return detail;
    final bookmarkId = pwStr(pwMap(pwMap(pwMap(detail['data'])['body'])['bookmarkData'])['id']);
    if (!pwDigits(bookmarkId)) return <String, dynamic>{'ok': true, 'favorited': false};
    final del = await pwHttp(
      '/ajax/illusts/bookmarks/delete',
      ready,
      method: 'POST',
      includeCsrf: true,
      contentType: 'application/x-www-form-urlencoded',
      data: <String, dynamic>{'bookmark_id': bookmarkId},
    );
    if (del['_error'] != null) return del;
    if (pwMap(del['data'])['error'] == true) return pwError('source');
    return <String, dynamic>{'ok': true, 'favorited': false};
  }

  if (op == 'follow') {
    if (session['loggedIn'] != true) return pwError('auth');
    final uid = pwStr(p['id']);
    if (!pwDigits(uid)) return pwError('query');
    final ready = await pwEnsureCsrf(session);
    if (ready['_error'] != null) return ready;
    final add = p['value'] != false;
    final res = await pwHttp(
      add ? '/bookmark_add.php' : '/rpc_group_setting.php',
      ready,
      method: 'POST',
      includeCsrf: true,
      contentType: 'application/x-www-form-urlencoded',
      data: add
          ? <String, dynamic>{'mode': 'add', 'type': 'user', 'user_id': uid, 'tag': '', 'restrict': '0', 'format': 'json'}
          : <String, dynamic>{'mode': 'del', 'type': 'bookuser', 'id': uid},
    );
    if (res['_error'] != null) return res;
    return <String, dynamic>{'ok': true, 'followed': add};
  }

  return pwError('unsupported');
}

// Presentation only. Leaf keys, values, conditions and query execution stay
// with the source. Sources without filter declarations gain no new conditions.
dynamic groupedPluginDescription(dynamic value) {
  if (value is! Map) return value;
  final result = <String, dynamic>{...value};
  List grouped(dynamic raw) {
    if (raw is! List || raw.isEmpty) return raw is List ? raw : [];
    if (raw.any((field) => field is Map && field['type'] == 'group')) return raw;
    final remote = [], loaded = [];
    for (final field in raw) {
      if (field is Map && field['scope'] == 'loaded') {
        loaded.add(field);
      } else {
        remote.add(field);
      }
    }
    return [
      if (remote.isNotEmpty) <String, dynamic>{
        'type': 'group', 'label': pluginTextFallback('browseQueryGroup'),
        'labelKey': 'browseQueryGroup', 'children': remote,
      },
      if (loaded.isNotEmpty) <String, dynamic>{
        'type': 'group', 'label': pluginTextFallback('browseLoadedGroup'),
        'labelKey': 'browseLoadedGroup', 'children': loaded,
      },
    ];
  }
  if (result.containsKey('filters')) result['filters'] = grouped(result['filters']);
  if (result['browseSpecs'] is List) {
    result['browseSpecs'] = [for (final spec in result['browseSpecs'])
      spec is Map ? <String, dynamic>{...spec,
        if (spec.containsKey('filters')) 'filters': grouped(spec['filters']),
      } : spec];
  }
  return result;
}

Future<dynamic> sourcePlugin(Map request) async {
  final value = await _sourcePlugin(request);
  return request['operation'] == 'describe' ? groupedPluginDescription(value) : value;
}
