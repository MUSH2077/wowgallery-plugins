// Generated UI catalog: 94c664ebf3a4b92f7b38c72ec6712dd8cafe8d3dd5c0fb183fc4ffd6e185c7a3
import 'dart:convert';
final _pluginMessageKeys = <String,String>{"JMComic":"name","最新漫画":"latest","设置":"settings","漫画":"works","按标题、作者或标签搜索":"search","登录 JMComic":"signIn","搜索条件":"browseQueryGroup","已加载":"browseLoadedGroup","请先登录或重新授权":"auth","没有找到可读取的漫画内容，请检查站点页面或访问权限":"content","已达站点访问上限，请稍后重试":"rate","站点要求在浏览器中验证":"challenge","站点暂时不可用":"network","无效的漫画或章节引用":"query","不支持该操作":"unsupported","正文":"chapter","目录超出单次读取范围，未返回不完整的章节":"limit","无法确认这页漫画的排版，请在原站查看":"layout","最新":"sortLatest","最多观看":"sortViews","最多图片":"sortPictures","最多收藏":"sortFavorites","评论":"comments"};
final _pluginMessageTemplates = <String,String>{"name":"JMComic","latest":"最新漫画","settings":"设置","works":"漫画","search":"按标题、作者或标签搜索","signIn":"登录 JMComic","browseQueryGroup":"搜索条件","browseLoadedGroup":"已加载","auth":"请先登录或重新授权","content":"没有找到可读取的漫画内容，请检查站点页面或访问权限","rate":"已达站点访问上限，请稍后重试","challenge":"站点要求在浏览器中验证","network":"站点暂时不可用","query":"无效的漫画或章节引用","unsupported":"不支持该操作","chapter":"正文","limit":"目录超出单次读取范围，未返回不完整的章节","layout":"无法确认这页漫画的排版，请在原站查看","sortLatest":"最新","sortViews":"最多观看","sortPictures":"最多图片","sortFavorites":"最多收藏","comments":"评论"};
// Tables are generated from this plugin's authored catalog, never a shared lexicon.
String? pluginTextKey(String value) => _pluginMessageKeys[value];

String pluginTextFallback(String key, [Map<String, dynamic> args = const {}]) {
  final template = _pluginMessageTemplates[key] ?? key;
  return template.replaceAllMapped(
    RegExp(r'\{([a-zA-Z]\w*)\}'),
    (match) => '${args[match[1]] ?? match[0]}',
  );
}

// Only reference data crosses the catalog/reader boundary. A cover is never a page.
Map obj(dynamic value) => value is Map ? value : {};
List rows(dynamic value) => value is List ? value : [];
String str(dynamic value) => value is String ? value.trim() : '';
int number(dynamic value) => int.tryParse('$value') ?? 0;
bool positive(String id) => RegExp(r'^[1-9][0-9]{0,10}$').hasMatch(id);
Map fail(String key, String code) => <String, dynamic>{
  '_error': pluginTextFallback(key),
  'messageKey': key,
  'code': code,
};
bool failed(Map result) => result['_error'] != null;

Map comicDescription(
  Map auth, {
  List? browseSpecs,
  Map? presentation,
  List extraOperations = const [],
  List extraEntries = const [],
  Map? commentFeed,
  List extraActions = const [],
}) => <String, dynamic>{
  'operations': [
    'browse',
    'search',
    'getWork',
    'resolveMedia',
    'beginAuth',
    'completeAuth',
    'accountInfo',
    ...extraOperations,
  ],
  'entries': [
    <String, dynamic>{
      'id': 'home',
      'labelKey': 'latest',
      'label': pluginTextFallback('latest'),
      'layoutPreset': 'album_grid',
    },
    ...extraEntries,
  ],
  if (browseSpecs != null && browseSpecs.isNotEmpty) 'browseSpecs': browseSpecs,
  if (presentation != null && presentation.isNotEmpty)
    'presentation': presentation,
  if (commentFeed != null && commentFeed.isNotEmpty) 'commentFeed': commentFeed,
  if (extraActions.isNotEmpty) 'actions': extraActions,
  'search': <String, dynamic>{
    'defaultEntry': 'home',
    'scopeKey': 'search',
    'scope': pluginTextFallback('search'),
    'targets': [
      <String, dynamic>{
        'id': 'works',
        'labelKey': 'works',
        'label': pluginTextFallback('works'),
      },
    ],
  },
  'navigation': <String, dynamic>{
    'destinations': [
      <String, dynamic>{
        'id': 'home',
        'labelKey': 'works',
        'label': pluginTextFallback('works'),
        'entries': ['home'],
        'icon': 'home',
      },
      <String, dynamic>{
        'id': 'settings',
        'labelKey': 'settings',
        'label': pluginTextFallback('settings'),
        'kind': 'settings',
        'icon': 'settings',
      },
    ],
  },
  'auth': <String, dynamic>{
    'labelKey': 'signIn',
    'label': pluginTextFallback('signIn'),
    'identityCredential': 'userId',
    'identityOperation': 'accountInfo',
    ...auth,
  },
  'mediaPolicy': <String, dynamic>{
    'origin': 'remote',
    'kinds': ['image'],
    'uses': ['preview'],
  },
  'mediaQualities': ['medium'],
};

Map problem(int status) {
  if (status == 401) return fail('auth', 'auth');
  if (status == 403 || status == 503)
    return fail('challenge', 'verification_required');
  if (status == 429 || status == 509) return fail('rate', 'rate_limit');
  if (status == 404) return fail('content', 'content');
  return fail('network', 'network');
}

String safeMedia(dynamic value, List hosts) {
  var text = str(value);
  if (text.startsWith('//')) text = 'https:$text';
  final uri = Uri.tryParse(text);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      uri.hasFragment ||
      text.length > 4096)
    return '';
  for (final host in hosts) {
    if (uri.host == host || uri.host.endsWith('.$host')) return uri.toString();
  }
  return '';
}

Map resource(String url, String referer) {
  if (url.isEmpty) return fail('content', 'media');
  final path = Uri.parse(url).path.toLowerCase();
  return <String, dynamic>{
    'kind': 'http',
    'locator': url,
    'quality': 'medium',
    'mimeType': path.endsWith('.webp')
        ? 'image/webp'
        : path.endsWith('.png')
        ? 'image/png'
        : path.endsWith('.gif')
        ? 'image/gif'
        : 'image/jpeg',
    'headers': <String, dynamic>{if (referer.isNotEmpty) 'Referer': referer},
  };
}

Map pageAsset(String id, Map media) => <String, dynamic>{
  'id': id,
  'kind': 'image',
  'mimeType': media['mimeType'] ?? 'image/jpeg',
  'purposes': ['preview'],
  if (media['locator'] != null) 'thumbnailResource': media,
  if (media['locator'] != null)
    'variants': [
      <String, dynamic>{'quality': 'medium', 'resource': media},
    ],
};

Map book(
  String id,
  String title,
  Map cover, {
  String author = '',
  String description = '',
  String url = '',
  List tags = const [],
  int count = 0,
  int replies = 0,
  List? chapters,
}) => <String, dynamic>{
  'id': id,
  'title': title,
  'type': 'manga',
  'rating': 'r18',
  'mediaComplete': false,
  if (url.isNotEmpty) 'pageUrl': url,
  if (author.isNotEmpty) 'creator': <String, dynamic>{'name': author, 'displayName': author},
  if (description.isNotEmpty) 'description': description,
  if (count > 0) 'pageCount': count,
  if (replies > 0) 'stats': <String, dynamic>{'replies': replies},
  'tags': [
    for (final tag in tags)
      if (str(tag).isNotEmpty) <String, dynamic>{'name': str(tag)},
  ],
  'assets': [if (cover['locator'] != null) pageAsset('cover', cover)],
  if (chapters != null) 'extensions': <String, dynamic>{'chapters': chapters},
};

Map chapterWork(String id, String title, List assets) {
  if (assets.isEmpty) return fail('content', 'content');
  return <String, dynamic>{
    'id': id,
    'title': title,
    'type': 'manga',
    'rating': 'r18',
    'mediaComplete': true,
    'pageCount': assets.length,
    'assets': assets,
  };
}

Future<Map> saveAccount(String id, String name, Map values) async {
  if (id.isEmpty || id.length > 128) return fail('auth', 'auth');
  final account = <String, dynamic>{'userId': id, 'accountName': name, ...values};
  for (final field in account.keys) {
    await hostCall('secretWrite', <String, dynamic>{'field': field, 'value': account[field]});
  }
  return <String, dynamic>{'ok': true, 'id': id, 'name': name};
}

// Only page locators are prepared, never image bytes, HTML or cookies. The
// bridge binds this short-lived map to the package, instance and session.
Future<Map> preparedChapter(String id, String title, List pages) async {
  final chapter = chapterWork(id, title, pages);
  if (failed(chapter)) return chapter;
  final key = 'pages:$id';
  final slot = obj(
    await hostCall('sessionCache', <String, dynamic>{'action': 'get', 'key': key}),
  );
  final links = <String, dynamic>{};
  for (final page in pages) {
    links[page['id']] = page['thumbnailResource']['locator'];
  }
  await hostCall('sessionCache', <String, dynamic>{
    'action': 'put',
    'key': key,
    'expectedRevision': slot['revision'],
    'ttlSeconds': 90,
    'value': links,
  });
  return chapter;
}

Future<Map> preparedPage(
  String id,
  String asset,
  Map credentials,
  List hosts,
  String referer,
) async {
  if (!RegExp(r'^[a-zA-Z0-9:]{1,100}$').hasMatch(id))
    return fail('query', 'query');
  if (asset != 'cover') {
    final slot = obj(
      await hostCall('sessionCache', <String, dynamic>{'action': 'get', 'key': 'pages:$id'}),
    );
    final url = safeMedia(obj(slot['value'])[asset], hosts);
    if (slot['hit'] == true && url.isNotEmpty) return resource(url, referer);
  }
  final work = await detail(id, credentials);
  if (failed(work)) return work;
  for (final page in rows(work['assets'])) {
    if (page['id'] == asset) return page['thumbnailResource'];
  }
  return fail('content', 'media');
}

Future<dynamic> _sourcePlugin(Map request) async {
  final op = str(request['operation']);
  final p = obj(request['parameters']);
  if (op == 'describe') return describeComic();
  if (op == 'renderSurface') return await renderComicSurface(p);
  if (op == 'onAction') return await handleComicSurfaceAction(p);
  if (op == 'beginAuth') return beginLogin(str(p['method']));
  if (op == 'completeAuth') return await finishLogin(p);
  final credentials = obj(await hostCall('credentials', {}));
  if (op == 'accountInfo') return await accountInfo(credentials);
  if (op == 'search' || op == 'browse') {
    final query = op == 'search' ? str(p['query']) : '';
    if (query.length > 256) return fail('query', 'query');
    return await listing(query, obj(p['cursor']), credentials, p);
  }
  if (op == 'getWork') return await detail(str(p['id']), credentials);
  if (op == 'comments') {
    return await comicComments(
      str(p['id']),
      obj(p['cursor']),
      credentials,
      p,
    );
  }
  if (op == 'commentReplies') {
    return await comicCommentReplies(
      str(p['id']),
      obj(p['cursor']),
      credentials,
      p,
    );
  }
  if (op == 'resolveMedia') {
    if (p['purpose'] == 'download') return fail('unsupported', 'permission');
    return await resolvePage(str(p['workId']), str(p['id']), credentials);
  }
  return fail('unsupported', 'unsupported');
}

Map describeComic() => comicDescription(
  authSpec(),
  browseSpecs: comicBrowseSpecs(),
  presentation: comicPresentation(),
  extraOperations: comicExtraOperations(),
  extraEntries: comicExtraEntries(),
  commentFeed: comicCommentFeed(),
  extraActions: comicExtraActions(),
);
Map authSpec() => <String, dynamic>{
  'kind': 'webview',
  'credentialKeys': ['userId', 'accountName', 'authToken', 'clientId'],
};
Map beginLogin(String method) => method.isNotEmpty
    ? fail('unsupported', 'unsupported')
    : <String, dynamic>{
        'kind': 'webview',
        'url': loginPage,
        'labelKey': 'signIn',
        'label': pluginTextFallback('signIn'),
        'captureCookies': true,
        'cookieDomain': site,
      };

String selectedCookies(dynamic input) {
  final jar = obj(input);
  final pairs = <String>[];
  for (final key in cookieNames) {
    final value = str(jar[key]);
    if (value.isNotEmpty &&
        value.length <= 4096 &&
        !RegExp(r'[\x00-\x20\x7f;,]').hasMatch(value)) {
      pairs.add('$key=$value');
    }
  }
  return pairs.join('; ');
}

Future<Map> finishLogin(Map parameters) async {
  final cookie = selectedCookies(parameters['cookies']);
  if (cookie.isEmpty) return fail('auth', 'auth');
  final credentials = <String, dynamic>{'authToken': cookie, 'clientId': site};
  final identity = await accountInfo(credentials);
  if (failed(identity)) return identity;
  return await saveAccount(identity['id'], identity['name'], credentials);
}

// Only site-relative paths are constructed by callers. No session reaches a CDN.
Future<Map> web(String path, Map credentials, {Map query = const {}}) async {
  if (!path.startsWith('/') || path.startsWith('//'))
    return fail('query', 'query');
  final cookie = str(credentials['authToken']);
  // A site change requires an explicit sign-in on the new origin.
  if (cookie.isNotEmpty && credentials['clientId'] != site)
    return fail('auth', 'auth');
  final res = obj(
    await hostCall('http', <String, dynamic>{
      'url': '$site$path',
      'method': 'GET',
      'responseType': 'text',
      'query': query,
      'redirectPolicy': 'reject',
      'allowHttpErrors': true,
      'minimumIntervalMs': 350,
      'headers': <String, dynamic>{'Referer': '$site/', if (cookie.isNotEmpty) 'Cookie': cookie},
    }),
  );
  final status = number(res['status']);
  if (status != 200) return problem(status);
  final body = str(res['data']);
  // A normal page can include a passive challenge-platform script. Require
  // the actual interstitial, not a substring of an unrelated script URL.
  if (body.contains('window._cf_chl_opt') ||
      body.contains('id="challenge-form"') ||
      body.contains('<title>Just a moment...</title>')) {
    return fail('challenge', 'verification_required');
  }
  if (body.isEmpty) return fail('content', 'content');
  return <String, dynamic>{'body': body};
}

Map field(String key, String selector, [String attribute = '']) => <String, dynamic>{
  'key': key,
  'selector': selector,
  if (attribute.isNotEmpty) 'attribute': attribute,
};
Map group(String key, String selector, List fields) => <String, dynamic>{
  'key': key,
  'selector': selector,
  'fields': fields,
};
Future<Map> parse(Map response, List groups) async =>
    obj(await hostCall('html', <String, dynamic>{'html': response['body'], 'groups': groups}));
Map first(Map data, String key) {
  final list = rows(data[key]);
  return list.isEmpty ? {} : obj(list.first);
}

String match(String text, String pattern) {
  final found = RegExp(pattern).firstMatch(text);
  return found == null ? '' : str(found.group(1));
}

const site = 'https://18comic.ink';
const loginPage = 'https://18comic.ink/login';
const cookieNames = [
  'AVS',
  'remember_id',
  'remember',
  'remember_token',
  'PHPSESSID',
];
const imageHosts = [
  '18comic.ink',
  'jmdanjonproxy.vip',
  'jmdanjonproxy.xyz',
  'jmapiproxy1.cc',
  'jmapiproxy2.cc',
  'jmapiproxy3.cc',
  'www.cdnutc.club',
  'www.cdnutc.cc',
  'www.cdngwc.net',
  'www.cdngwc.club',
  'www.cdnutc.me',
];

Map picture(dynamic url) => resource(safeMedia(url, imageHosts), '$site/');

// The Open Graph image may be the site's logo. Use the album's own
// artwork first, including when the host refreshes a cover by its asset ID.
Map albumCover(String id, List candidates) {
  for (final candidate in candidates) {
    final url = safeMedia(candidate, imageHosts);
    if (url.isEmpty) continue;
    final path = Uri.parse(url).path.toLowerCase();
    if (path.startsWith('/media/logo/') || path.startsWith('/media/photos/'))
      continue;
    if (path.startsWith('/media/albums/') &&
        match(path, r'^/media/albums/([0-9]+)[_.]') != id)
      continue;
    return resource(url, '$site/');
  }
  return {};
}

Future<Map> accountInfo(Map credentials) async {
  if (str(credentials['authToken']).isEmpty) return fail('auth', 'auth');
  // The root is a redirect. On /albums the signed-in mobile account
  // menu links to /user/<name>, and guests get a bare /user/ link.
  final res = await web('/albums', credentials);
  if (failed(res)) return res;
  final data = await parse(res, [
    group(
      'profile',
      '.ph-bottom a[href^="/user/"], .ph-bottom a[href^="https://18comic.ink/user/"]',
      [field('url', '', 'href')],
    ),
    group('member', 'a[href^="/user/"]', [field('url', '', 'href')]),
    group(
      'logout',
      'a[href*="/logout"], [onclick*="logout"], .logout, #logout',
      [field('text', '')],
    ),
  ]);
  var id = match(str(first(data, 'profile')['url']), r'/user/([^/?#]+)');
  if (id.isEmpty && rows(data['logout']).isNotEmpty) {
    id = match(str(first(data, 'member')['url']), r'/user/([^/?#]+)');
  }
  if (id.isEmpty || id.length > 128) return fail('auth', 'auth');
  if (str(credentials['userId']).isNotEmpty && credentials['userId'] != id)
    return fail('auth', 'auth_changed');
  return <String, dynamic>{'id': id, 'name': Uri.decodeComponent(id)};
}

List comicExtraOperations() => const ['comments'];
List comicExtraEntries() => const [];
Map comicCommentFeed() => const <String, dynamic>{'readOnly': true};
List comicExtraActions() => [
  <String, dynamic>{
    'id': 'comments',
    'page': true,
    'placement': 'body',
    'readOnly': true,
    'label': pluginTextFallback('comments'),
    'labelKey': 'comments',
  },
];
Future<Map> renderComicSurface(Map p) async => fail('unsupported', 'unsupported');
Future<Map> handleComicSurfaceAction(Map p) async => fail('unsupported', 'unsupported');

List comicBrowseSpecs() {
  final sorts = [
    <String, dynamic>{'value': 'mr', 'label': pluginTextFallback('sortLatest'), 'labelKey': 'sortLatest'},
    <String, dynamic>{'value': 'mv', 'label': pluginTextFallback('sortViews'), 'labelKey': 'sortViews'},
    <String, dynamic>{'value': 'mp', 'label': pluginTextFallback('sortPictures'), 'labelKey': 'sortPictures'},
    <String, dynamic>{'value': 'tf', 'label': pluginTextFallback('sortFavorites'), 'labelKey': 'sortFavorites'},
  ];
  return [
    <String, dynamic>{'entry': 'home', 'sorts': sorts},
    <String, dynamic>{'operation': 'search', 'sorts': sorts},
  ];
}

Map comicPresentation() => <String, dynamic>{
  'browse': <String, dynamic>{
    'layoutPreset': 'editorial_masonry',
    'layoutConfig': <String, dynamic>{
      'layout': 'masonry', 'columns': 2, 'columnsLandscape': 4,
      'cardStyle': 'standard', 'spacingDp': 8, 'tileRadius': 10,
      'showTitle': true, 'showCreator': false,
      'showSourceBadge': false, 'showTime': false,
      'coverFit': 'contain',
    },
  },
  'presets': ['album_grid', 'grid'],
  'chrome': <String, dynamic>{'headerStyle': 'compact'},
  'work.card': <String, dynamic>{
    'blocks': [
      <String, dynamic>{
        'id': 'pages',
        'type': 'statistics',
        'dataKey': 'pageCount',
        'label': pluginTextFallback('chapter'),
        'labelKey': 'chapter',
      },
    ],
  },
};

Future<Map> listing(
  String query,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async {
  final page = cursor.isEmpty ? 1 : number(cursor['page']);
  if (page < 1 || page > 10000) return fail('query', 'query');
  final rawSort = str(params['sort']);
  final order = const ['mr', 'mv', 'mp', 'tf'].contains(rawSort)
      ? rawSort
      : 'mr';
  final res = await web(
    query.isEmpty ? '/albums' : '/search/photos',
    credentials,
    query: <String, dynamic>{
      'page': page,
      if (query.isNotEmpty) 'search_query': query,
      if (query.isNotEmpty) 'main_tag': 0,
      'o': order,
    },
  );
  if (failed(res)) return res;
  final data = await parse(res, [
    group(
      'items',
      '.thumb-overlay-albums, .thumb-overlay:not(.thumb-overlay-albums)',
      [
        field('url', 'a[href*="/album/"]', 'href'),
        field('title', 'img', 'title'),
        field('alt', 'img', 'alt'),
        field('image', 'img', 'data-original'),
        field('lazy', 'img', 'data-src'),
        field('src', 'img', 'src'),
        field('name', '.video-title'),
      ],
    ),
    group('more', '.pagination a, a[rel="next"]', [field('url', '', 'href')]),
  ]);
  final found = <String, dynamic>{};
  for (final entry in rows(data['items'])) {
    final id = match(str(entry['url']), r'/album/([0-9]+)');
    if (!positive(id)) continue;
    var title = str(entry['title']);
    if (title.isEmpty) title = str(entry['alt']);
    if (title.isEmpty) title = str(entry['name']);
    if (title.isEmpty) title = 'JM$id';
    found[id] = book(
      id,
      title,
      albumCover(id, [entry['image'], entry['lazy'], entry['src']]),
      url: '$site/album/$id',
    );
  }
  if (found.isEmpty &&
      !RegExp(
        r'沒有找到|没有找到|查無|没有符合|沒有符合|No results',
        caseSensitive: false,
      ).hasMatch(res['body'])) {
    return fail('content', 'content');
  }
  final more = rows(
    data['more'],
  ).any((row) => number(match(str(row['url']), r'[?&]page=(\d+)')) == page + 1);
  return <String, dynamic>{
    'items': found.values.toList(),
    if (more && found.isNotEmpty) 'cursor': <String, dynamic>{'page': page + 1},
  };
}

Future<Map> detail(String id, Map credentials) async {
  if (RegExp(r'^[1-9]\d{0,10}:photo:[1-9]\d{0,10}$').hasMatch(id)) {
    return await photo(id, credentials);
  }
  if (!positive(id)) return fail('query', 'query');
  final res = await web('/album/$id', credentials);
  if (failed(res)) return res;
  final data = await parse(res, [
    group('info', 'html', [
      field('title', '#book-name'),
      field('original', '.cover-view img', 'data-original'),
      field('lazy', '.cover-view img', 'data-src'),
      field('image', '.cover-view img', 'src'),
      field('cover', 'meta[property="og:image"]', 'content'),
      field('author', '[data-type="author"] a'),
      field('count', '.pagecount'),
      field('description', 'meta[name="description"]', 'content'),
    ]),
    group('tags', '[data-type="tags"] a', [field('name', '')]),
    group('chapters', '[data-album]', [
      field('id', '', 'data-album'),
      field('title', ''),
    ]),
    group('start', 'a[href*="/photo/"]', [field('url', '', 'href')]),
    group(
      'comments',
      '.timeline-content, .comment-item, .comment-box, .forum_item, .timeline-item, [id^="comment_"]',
      [field('text', '.timeline-content-text, .comment-content, .comment-body, p')],
    ),
  ]);
  final info = first(data, 'info');
  final title = str(info['title']);
  if (title.isEmpty) return fail('content', 'content');
  final chapters = <String, dynamic>{};
  if (rows(data['chapters']).length >= 64) return fail('limit', 'content');
  for (final row in rows(data['chapters'])) {
    final key = str(row['id']);
    if (!positive(key)) continue;
    final label = str(row['title']).replaceAll(RegExp(r'\s+'), ' ');
    chapters[key] = <String, dynamic>{
      'id': '$id:photo:$key',
      'title': label.isEmpty ? '#$key' : label,
    };
  }
  if (chapters.isEmpty) {
    final key = match(str(first(data, 'start')['url']), r'/photo/(\d+)');
    chapters[id] = <String, dynamic>{
      'id': '$id:photo:${positive(key) ? key : id}',
      'title': pluginTextFallback('chapter'),
    };
  }
  final commentCount = rows(data['comments'])
      .where((row) => str(row['text']).isNotEmpty)
      .length;
  return book(
    id,
    title,
    albumCover(id, [
      info['original'],
      info['lazy'],
      info['image'],
      info['cover'],
    ]),
    author: str(info['author']),
    description: str(info['description']),
    count: number(match(str(info['count']), r'(\d+)')),
    replies: commentCount,
    tags: rows(data['tags']).map((e) => e['name']).toList(),
    url: '$site/album/$id',
    chapters: chapters.values.toList(),
  );
}

Future<Map> photo(String id, Map credentials) async {
  final key = id.split(':').last;
  final res = await web('/photo/$key', credentials);
  if (failed(res)) return res;
  final html = str(res['body']);
  final boundary = number(match(html, r'\bscramble_id\s*=\s*(\d+)'));
  final tiled = boundary > 0 && number(key) >= boundary;
  final data = await parse(res, [
    group('pages', 'img[id^="album_photo"]', [
      field('url', '', 'data-original'),
      field('src', '', 'src'),
    ]),
    group('title', 'title', [field('text', '')]),
  ]);
  final pages = <Map>[];
  final items = rows(data['pages']);
  final array = match(html, r'\bpage_arr\s*=\s*(\[[^;]+\])\s*;');
  final firstUrl = safeMedia(first(data, 'pages')['url'], imageHosts);
  if (array.isNotEmpty && firstUrl.contains('/media/photos/$key/')) {
    final names = rows(jsonDecode(array));
    if (names.length > 1000) return fail('limit', 'content');
    for (final name in names) {
      if (!RegExp(r'^[a-zA-Z0-9_-]+\.(jpg|jpeg|webp|png|gif)$')
          .hasMatch(str(name)))
        return fail('content', 'content');
      pages.add(
        pageAsset(
          'p${pages.length + 1}',
          picture(Uri.parse(firstUrl).resolve(name).toString()),
        ),
      );
    }
  } else {
    if (items.length >= 64) return fail('limit', 'content');
    for (final item in items) {
      final url = str(item['url']).isEmpty ? item['src'] : item['url'];
      final media = picture(url);
      if (failed(media)) return media;
      pages.add(pageAsset('p${pages.length + 1}', media));
    }
  }
  if (tiled) {
    final chapterId = number(key);
    final batchPages = <Map>[];
    final batchTexts = <String>[];
    for (final page in pages) {
      final path = Uri.parse(page['thumbnailResource']['locator']).pathSegments;
      if (path.length < 2 || path[path.length - 2] != key)
        return fail('layout', 'content');
      final file = path.last;
      if (file.toLowerCase().endsWith('.gif')) continue;
      final name = match(file, r'^([a-zA-Z0-9_-]+)\.[a-zA-Z0-9]+$');
      if (name.isEmpty) return fail('layout', 'content');
      if (chapterId < 268850) {
        page['extensions'] = <String, dynamic>{'verticalBands': 10};
      } else {
        batchPages.add(page);
        batchTexts.add('$key$name');
      }
    }
    if (batchTexts.isNotEmpty) {
      final batch = obj(
        await hostCall('crypto', <String, dynamic>{'kind': 'md5Batch', 'texts': batchTexts}),
      );
      final digests = batch['values'];
      final divisor = chapterId >= 421926 ? 8 : 10;
      if (digests is List && digests.length == batchTexts.length) {
        for (var i = 0; i < batchPages.length; i++) {
          final text = str(digests[i]);
          if (text.length != 32) return fail('layout', 'content');
          final count = 2 * (1 + text.codeUnitAt(31) % divisor);
          if (count < 2 || count > 20) return fail('layout', 'content');
          batchPages[i]['extensions'] = <String, dynamic>{'verticalBands': count};
        }
      } else {
        final fallbackError = await _applyBandsFallback(
          batchPages,
          batchTexts,
          divisor,
          0,
        );
        if (fallbackError != null) return fallbackError;
      }
    }
  }
  return await preparedChapter(id, str(first(data, 'title')['text']), pages);
}

Future<Map?> _applyBandsFallback(
  List<Map> pages,
  List<String> texts,
  int divisor,
  int index,
) async {
  if (index >= pages.length) return null;
  final digest = obj(
    await hostCall('crypto', <String, dynamic>{'kind': 'md5', 'text': texts[index]}),
  );
  final text = str(digest['value']);
  if (text.length != 32) return fail('layout', 'content');
  final count = 2 * (1 + text.codeUnitAt(31) % divisor);
  if (count < 2 || count > 20) return fail('layout', 'content');
  pages[index]['extensions'] = <String, dynamic>{'verticalBands': count};
  return await _applyBandsFallback(pages, texts, divisor, index + 1);
}

// Match the published reader's page geometry. The page name includes its
// leading zeros. This is a public layout selector, with no credential input.
Future<int> pageBands(String chapter, String name) async {
  final id = number(chapter);
  if (id < 268850) return 10;
  final digest = obj(
    await hostCall('crypto', <String, dynamic>{'kind': 'md5', 'text': '$chapter$name'}),
  );
  final text = str(digest['value']);
  if (text.length != 32) return 0;
  final last = text.codeUnitAt(31);
  return 2 * (1 + last % (id >= 421926 ? 8 : 10));
}

Future<Map> resolvePage(String id, String asset, Map credentials) async {
  if (asset != 'cover' && !RegExp(r'^p[1-9]\d{0,3}$').hasMatch(asset))
    return fail('query', 'query');
  return await preparedPage(id, asset, credentials, imageHosts, '$site/');
}

Future<Map> comicComments(
  String id,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async {
  final key = id.split(':').first;
  if (!positive(key)) return fail('query', 'query');
  final res = await web('/album/$key', credentials);
  if (failed(res)) return res;
  final data = await parse(res, [
    group(
      'comments',
      '.timeline-content, .comment-item, .comment-box, .forum_item, .timeline-item, [id^="comment_"]',
      [
        field('id', '', 'id'),
        field(
          'author',
          '.timeline-username, .comment-author, .username, .author, .user-name, strong',
        ),
        field(
          'postedAt',
          '.timeline-date, .comment-date, .date, .time, time',
        ),
        field(
          'text',
          '.timeline-content-text, .comment-content, .comment-body, .content, p',
        ),
      ],
    ),
  ]);
  final comments = <Map>[];
  var index = 0;
  for (final row in rows(data['comments'])) {
    index += 1;
    final text = str(row['text']);
    if (text.isEmpty) continue;
    final rawId = str(row['id']);
    final authorName = str(row['author']).isNotEmpty
        ? str(row['author'])
        : 'Anonymous';
    final postedAt = str(row['postedAt']);
    comments.add(<String, dynamic>{
      'id': rawId.isNotEmpty ? rawId : 'jm-$index',
      'text': text,
      if (postedAt.isNotEmpty) 'postedAt': postedAt,
      'author': <String, dynamic>{'id': authorName, 'name': authorName},
    });
  }
  return <String, dynamic>{'comments': comments};
}

Future<Map> comicCommentReplies(
  String id,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async => fail('unsupported', 'unsupported');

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
