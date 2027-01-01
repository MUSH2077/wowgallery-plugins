// Generated UI catalog: f03f4c13006b95d4ce99aa928e413e2b214e3c9bae19e2a7ccbf2b4411587b7c
import 'dart:convert';
final _pluginMessageKeys = <String,String>{"E-Hentai":"name","最新漫画":"latest","设置":"settings","漫画":"catManga","按标题、作者或标签搜索":"search","登录 E-Hentai":"signIn","搜索条件":"browseQueryGroup","已加载":"browseLoadedGroup","请先登录或重新授权":"auth","没有找到可读取的漫画内容，请检查站点页面或访问权限":"content","已达站点访问上限，请稍后重试":"rate","站点要求在浏览器中验证":"challenge","站点暂时不可用":"network","无效的漫画或章节引用":"query","不支持该操作":"unsupported","正文":"chapter","该页图片节点使用了宿主不支持的端口，请在原站查看":"node","目录超出单次读取范围，未返回不完整的章节":"limit","分类":"filterCategory","全部":"catAll","同人志":"catDoujinshi","画师 CG":"catArtistCg","非 H":"catNonH","图集":"catImageSet","分类导览":"guideTitle","E-Hentai 浏览指南":"guideHeroTitle","普通站按时间倒序索引，支持按分类筛选与按页读取（仅限标准 HTTPS 443 节点）。":"guideHeroSubtitle","只读预览模式":"guideNoticeTitle","本页面仅展示分类过滤说明，不会执行任何账号写入操作。":"guideNoticeBody","支持分类":"guideCategories","评论":"comments"};
final _pluginMessageTemplates = <String,String>{"name":"E-Hentai","latest":"最新漫画","settings":"设置","works":"漫画","search":"按标题、作者或标签搜索","signIn":"登录 E-Hentai","browseQueryGroup":"搜索条件","browseLoadedGroup":"已加载","auth":"请先登录或重新授权","content":"没有找到可读取的漫画内容，请检查站点页面或访问权限","rate":"已达站点访问上限，请稍后重试","challenge":"站点要求在浏览器中验证","network":"站点暂时不可用","query":"无效的漫画或章节引用","unsupported":"不支持该操作","chapter":"正文","node":"该页图片节点使用了宿主不支持的端口，请在原站查看","limit":"目录超出单次读取范围，未返回不完整的章节","filterCategory":"分类","catAll":"全部","catDoujinshi":"同人志","catManga":"漫画","catArtistCg":"画师 CG","catNonH":"非 H","catImageSet":"图集","guideTitle":"分类导览","guideHeroTitle":"E-Hentai 浏览指南","guideHeroSubtitle":"普通站按时间倒序索引，支持按分类筛选与按页读取（仅限标准 HTTPS 443 节点）。","guideNoticeTitle":"只读预览模式","guideNoticeBody":"本页面仅展示分类过滤说明，不会执行任何账号写入操作。","guideCategories":"支持分类","comments":"评论"};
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

// The ordinary galleries site only. This package never receives uploads.
const site = 'https://e-hentai.org';
const loginPage = 'https://forums.e-hentai.org/index.php?act=Login&CODE=00';
const cookieNames = ['ipb_member_id', 'ipb_pass_hash'];
const imageHosts = ['ehgt.org', 'hath.network', 'e-hentai.org'];

Map picture(dynamic url) => resource(safeMedia(url, imageHosts), '$site/');

Future<Map> accountInfo(Map credentials) async {
  final cookie = str(credentials['authToken']);
  final id = match(cookie, r'(?:^|; )ipb_member_id=(\d+)');
  if (!positive(id) || !cookie.contains('ipb_pass_hash='))
    return fail('auth', 'auth');
  final res = await web('/home.php', credentials);
  if (failed(res)) return res;
  final html = str(res['body']);
  if (!html.contains('Image Limits') &&
      !html.contains('Image Limits and Reset') &&
      !html.contains('My Home'))
    return fail('auth', 'auth');
  if (str(credentials['userId']).isNotEmpty && credentials['userId'] != id)
    return fail('auth', 'auth_changed');
  return <String, dynamic>{'id': id, 'name': 'E-Hentai #$id'};
}

List comicExtraOperations() => const ['renderSurface', 'onAction', 'comments'];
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
List comicExtraEntries() => [
  <String, dynamic>{
    'id': 'guide',
    'labelKey': 'guideTitle',
    'label': pluginTextFallback('guideTitle'),
    'surfaceId': 'eh_guide',
  },
];

Map _guideSurfaceView(String selected) {
  final valid = const ['1021', '1019', '1015', '991', '767'].contains(selected)
      ? selected
      : '0';
  final rows = [
    <String, dynamic>{'id': '1021', 'title': pluginTextFallback('catDoujinshi'), 'subtitle': 'Doujinshi', 'badge': 'f_cats=1021'},
    <String, dynamic>{'id': '1019', 'title': pluginTextFallback('catManga'), 'subtitle': 'Manga', 'badge': 'f_cats=1019'},
    <String, dynamic>{'id': '1015', 'title': pluginTextFallback('catArtistCg'), 'subtitle': 'Artist CG', 'badge': 'f_cats=1015'},
    <String, dynamic>{'id': '991', 'title': pluginTextFallback('catNonH'), 'subtitle': 'Non-H', 'badge': 'f_cats=991'},
    <String, dynamic>{'id': '767', 'title': pluginTextFallback('catImageSet'), 'subtitle': 'Image Set', 'badge': 'f_cats=767'},
  ];
  final visible = valid == '0'
      ? rows
      : rows.where((r) => r['id'] == valid).toList();
  return <String, dynamic>{
    'schemaVersion': 1,
    'title': pluginTextFallback('guideTitle'),
    'state': <String, dynamic>{'category': valid},
    'layout': <String, dynamic>{
      'refreshable': false,
      'header': <String, dynamic>{
        'id': 'eh_cat_filter',
        'type': 'filter_bar',
        'stateKey': 'category',
        'selected': valid,
        'options': [
          <String, dynamic>{'value': '0', 'label': pluginTextFallback('catAll')},
          <String, dynamic>{'value': '1021', 'label': pluginTextFallback('catDoujinshi')},
          <String, dynamic>{'value': '1019', 'label': pluginTextFallback('catManga')},
          <String, dynamic>{'value': '1015', 'label': pluginTextFallback('catArtistCg')},
          <String, dynamic>{'value': '991', 'label': pluginTextFallback('catNonH')},
          <String, dynamic>{'value': '767', 'label': pluginTextFallback('catImageSet')},
        ],
        'onChange': <String, dynamic>{'type': 'dispatch', 'event': 'select_category'},
      },
      'body': [
        <String, dynamic>{
          'type': 'hero_header',
          'title': pluginTextFallback('guideHeroTitle'),
          'subtitle': pluginTextFallback('guideHeroSubtitle'),
        },
        <String, dynamic>{
          'type': 'notice_banner',
          'title': pluginTextFallback('guideNoticeTitle'),
          'subtitle': pluginTextFallback('guideNoticeBody'),
          'tone': 'muted',
        },
        <String, dynamic>{
          'type': 'section',
          'title': pluginTextFallback('guideCategories'),
          'child': <String, dynamic>{
            'type': 'list',
            'items': [
              for (final c in visible)
                <String, dynamic>{
                  'type': 'media_card',
                  'itemId': 'cat_${c['id']}',
                  'title': c['title'],
                  'subtitle': c['subtitle'],
                  'badge': c['badge'],
                  'onTap': <String, dynamic>{'type': 'toast', 'message': 'f_cats=${c['id']}'},
                },
            ],
          },
        },
      ],
    },
  };
}

Future<Map> renderComicSurface(Map p) async {
  if (str(p['surfaceId']) != 'eh_guide') return fail('unsupported', 'unsupported');
  final state = obj(p['state']);
  return _guideSurfaceView(str(state['category']));
}

Future<Map> handleComicSurfaceAction(Map p) async {
  if (str(p['surfaceId']) != 'eh_guide') return fail('unsupported', 'unsupported');
  if (str(p['event']) == 'select_category') {
    final payload = obj(p['payload']);
    final state = obj(p['state']);
    final raw = str(payload['value']).isEmpty ? str(state['category']) : str(payload['value']);
    final view = _guideSurfaceView(raw);
    return <String, dynamic>{'ok': true, 'state': view['state'], 'view': view};
  }
  return <String, dynamic>{'ok': true, 'toast': pluginTextFallback('guideNoticeTitle')};
}

List comicBrowseSpecs() {
  final filters = [
    <String, dynamic>{
      'key': 'category',
      'label': pluginTextFallback('filterCategory'),
      'labelKey': 'filterCategory',
      'type': 'select',
      'default': '0',
      'options': [
        <String, dynamic>{'value': '0', 'label': pluginTextFallback('catAll'), 'labelKey': 'catAll'},
        <String, dynamic>{'value': '1021', 'label': pluginTextFallback('catDoujinshi'), 'labelKey': 'catDoujinshi'},
        <String, dynamic>{'value': '1019', 'label': pluginTextFallback('catManga'), 'labelKey': 'catManga'},
        <String, dynamic>{'value': '1015', 'label': pluginTextFallback('catArtistCg'), 'labelKey': 'catArtistCg'},
        <String, dynamic>{'value': '991', 'label': pluginTextFallback('catNonH'), 'labelKey': 'catNonH'},
        <String, dynamic>{'value': '767', 'label': pluginTextFallback('catImageSet'), 'labelKey': 'catImageSet'},
      ],
    },
  ];
  return [
    <String, dynamic>{'entry': 'home', 'filters': filters},
    <String, dynamic>{'operation': 'search', 'filters': filters},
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
  'surfaces': <String, dynamic>{'guide': 'eh_guide'},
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
  final next = str(cursor['next']);
  if (cursor.isNotEmpty && !positive(next)) return fail('query', 'query');
  final filters = obj(params['filters']);
  final rawCat = str(filters['category']);
  final fCats = const ['1021', '1019', '1015', '991', '767'].contains(rawCat)
      ? rawCat
      : '';
  final res = await web(
    '/',
    credentials,
    query: <String, dynamic>{
      if (fCats.isNotEmpty) 'f_cats': fCats,
      if (query.isNotEmpty) 'f_search': query,
      if (next.isNotEmpty) 'next': next,
    },
  );
  if (failed(res)) return res;
  final data = await parse(res, [
    group('items', '.itg tr, .itg .gl1t', [
      field('url', 'a[href*="/g/"]', 'href'),
      field('title', '.glink'),
      field('src', 'img', 'src'),
      field('lazy', 'img', 'data-src'),
    ]),
    group('next', 'a#dnext, a#unext, a[rel="next"]', [
      field('url', '', 'href'),
    ]),
  ]);
  final items = <String, dynamic>{};
  for (final entry in rows(data['items'])) {
    final path = match(str(entry['url']), r'/g/(\d+/[a-zA-Z0-9]{10})/');
    final title = str(entry['title']);
    if (path.isEmpty || title.isEmpty) continue;
    final id = path.replaceAll('/', ':');
    final image = str(entry['lazy']);
    items[id] = book(
      id,
      title,
      picture(image.isEmpty ? entry['src'] : image),
      url: '$site/g/$path/',
    );
  }
  final token = match(str(first(data, 'next')['url']), r'[?&]next=(\d+)');
  if (items.isEmpty && !str(res['body']).contains('No hits found'))
    return fail('content', 'content');
  return <String, dynamic>{
    'items': items.values.toList(),
    if (items.isNotEmpty && positive(token) && token != next)
      'cursor': <String, dynamic>{'next': token},
  };
}

bool galleryId(String id) =>
    RegExp(r'^[1-9]\d{0,10}:[0-9a-zA-Z]{10}$').hasMatch(id);

Future<Map> detail(String id, Map credentials) async {
  if (id.endsWith(':pages') && galleryId(id.substring(0, id.length - 6))) {
    return await galleryPages(id, credentials);
  }
  if (!galleryId(id)) return fail('query', 'query');
  final path = '/g/${id.replaceAll(':', '/')}/';
  final res = await web(path, credentials);
  if (failed(res)) return res;
  final data = await parse(res, [
    group('info', 'html', [
      field('title', '#gn'),
      field('original', '#gj'),
      field('cover', '#gd1 div', 'style'),
      field('meta', 'meta[property="og:image"]', 'content'),
      field('count', '#gdd'),
      field('artist', '#taglist a[id^="ta_artist"]'),
    ]),
    group('tags', '#taglist a', [field('name', '')]),
    group('comments', '#cdiv .c1', [field('text', '.c6')]),
  ]);
  final info = first(data, 'info');
  final title = str(info['original']).isEmpty
      ? str(info['title'])
      : str(info['original']);
  if (title.isEmpty) return fail('content', 'content');
  final cover = match(str(info['cover']), r"""url\(['"]?([^'")]+)""");
  final count = number(match(str(info['count']), r'(\d+)\s+pages?'));
  final commentCount = rows(data['comments']).length;
  return book(
    id,
    title,
    picture(cover.isEmpty ? info['meta'] : cover),
    author: str(info['artist']),
    url: '$site$path',
    count: count,
    replies: commentCount,
    tags: rows(data['tags']).map((t) => t['name']).toList(),
    chapters: [
      <String, dynamic>{
        'id': '$id:pages',
        'title': pluginTextFallback('chapter'),
        if (count > 0) 'pageCount': count,
      },
    ],
  );
}

// Load only the gallery index. Each image page is resolved on demand. The
// reference identifies the gallery and page, never a short-lived media URL.
Future<Map> galleryPages(String id, Map credentials) async {
  final parts = id.split(':');
  final gid = parts.first;
  final assets = <Map>[];
  var title = '';
  var count = 0;
  for (var index = 0; index < 25; index++) {
    final res = await web(
      '/g/$gid/${parts[1]}/',
      credentials,
      query: <String, dynamic>{if (index > 0) 'p': index},
    );
    if (failed(res)) return res;
    final data = await parse(res, [
      group('info', 'html', [field('title', '#gn'), field('count', '#gdd')]),
      group('links', '#gdt a[href*="/s/"]', [field('url', '', 'href')]),
      group('pager', '.ptt a', [field('url', '', 'href')]),
    ]);
    if (index == 0) {
      final info = first(data, 'info');
      title = str(info['title']);
      count = number(match(str(info['count']), r'(\d+)\s+pages?'));
    }
    final links = rows(data['links']);
    if (links.isEmpty) return fail('content', 'content');
    for (final row in links) {
      final ref = match(str(row['url']), r'/s/([a-zA-Z0-9]+/\d+-\d+)');
      if (!ref.endsWith('/$gid-${assets.length + 1}'))
        return fail('content', 'content');
      assets.add(pageAsset(ref.replaceAll('/', ':'), {}));
    }
    if (count > 0 && assets.length == count)
      return chapterWork(id, title, assets);
    final more = rows(
      data['pager'],
    ).any((row) => number(match(str(row['url']), r'[?&]p=(\d+)')) == index + 1);
    if (!more) {
      if ((count > 0 && count != assets.length) || links.length >= 64)
        return fail('content', 'content');
      return chapterWork(id, title, assets);
    }
  }
  return fail('limit', 'content');
}

Future<Map> resolvePage(String id, String asset, Map credentials) async {
  if (asset == 'cover' && galleryId(id)) {
    final work = await detail(id, credentials);
    if (failed(work)) return work;
    if (rows(work['assets']).isEmpty) return fail('content', 'media');
    return work['assets'][0]['thumbnailResource'];
  }
  if (!id.endsWith(':pages') ||
      !galleryId(id.substring(0, id.length - 6)) ||
      !RegExp(r'^[a-zA-Z0-9]{6,32}:\d+-[1-9]\d{0,5}$').hasMatch(asset) ||
      asset.split(':').last.split('-').first != id.split(':').first)
    return fail('query', 'query');
  final path = '/s/${asset.replaceAll(':', '/')}';
  var reload = '';
  for (var attempt = 0; attempt < 2; attempt++) {
    final res = await web(
      path,
      credentials,
      query: <String, dynamic>{if (reload.isNotEmpty) 'nl': reload},
    );
    if (failed(res)) return res;
    final data = await parse(res, [
      group('image', '#img', [field('url', '', 'src')]),
    ]);
    final url = str(first(data, 'image')['url']);
    if (url.contains('509.gif') || url.contains('509.jpg'))
      return fail('rate', 'rate_limit');
    final node = Uri.tryParse(url);
    if (node == null ||
        node.scheme != 'https' ||
        node.userInfo.isNotEmpty ||
        node.hasFragment ||
        !node.host.endsWith('.hath.network') ||
        node.port == 443)
      return picture(url);
    // The host accepts HTTPS 443 only. Use the ordinary site's image reload
    // action at most once for an incompatible H@H port. Never contact that port.
    reload = match(
      str(res['body']),
      r"""\bnl\(['"]([a-zA-Z0-9_-]{1,64})['"]\)""",
    );
    if (reload.isEmpty) break;
  }
  return fail('node', 'media');
}

Future<Map> comicComments(
  String id,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async {
  final normalized = id.endsWith(':pages') ? id.substring(0, id.length - 6) : id;
  if (!galleryId(normalized)) return fail('query', 'query');
  final path = '/g/${normalized.replaceAll(':', '/')}/';
  final res = await web(path, credentials);
  if (failed(res)) return res;
  final data = await parse(res, [
    group('comments', '#cdiv .c1', [
      field('anchor', 'a[name^="c"]', 'name'),
      field('author', '.c3 a'),
      field('header', '.c3'),
      field('score', '.c5 span'),
      field('text', '.c6'),
    ]),
  ]);
  final comments = <Map>[];
  var index = 0;
  for (final row in rows(data['comments'])) {
    index += 1;
    final text = str(row['text']);
    if (text.isEmpty) continue;
    final rawAnchor = str(row['anchor']);
    final commentId = rawAnchor.isNotEmpty ? rawAnchor : 'eh-$index';
    final authorName = str(row['author']).isNotEmpty
        ? str(row['author'])
        : 'Anonymous';
    final header = str(row['header']);
    final postedAt = match(header, r'Posted on\s+([^,]+(?:,\s*\d{2}:\d{2})?)');
    final score = int.tryParse(match(str(row['score']), r'([+-]?\d+)')) ?? 0;
    comments.add(<String, dynamic>{
      'id': commentId,
      'text': text,
      if (postedAt.isNotEmpty) 'postedAt': postedAt,
      'author': <String, dynamic>{'id': authorName, 'name': authorName},
      if (score != 0) 'stats': <String, dynamic>{'score': score},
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
