// Generated UI catalog: 8b4e5382f0dba6aba8200669d102c9dc74db2525d05634fad228ce4a29cc553e
import 'dart:convert';
final _pluginMessageKeys = <String,String>{"PikaPika":"name","最新漫画":"latest","设置":"settings","漫画":"works","按标题、作者或标签搜索":"search","登录 PikaPika":"signIn","用户名和密码登录":"apiLogin","搜索条件":"browseQueryGroup","已加载":"browseLoadedGroup","请在「账号与授权」登录哔咔。":"auth","没有找到可读取的漫画内容，请检查站点页面或访问权限":"content","已达站点访问上限，请稍后重试":"rate","站点要求在浏览器中验证":"challenge","站点暂时不可用":"network","无效的漫画或章节引用":"query","不支持该操作":"unsupported","正文":"chapter","目录超出单次读取范围，未返回不完整的章节":"limit","用户名或邮箱":"email","密码":"password","获授权的 API Key":"key","获授权的签名密钥":"secret","哔咔原生接口需要应用授权。请先在「连接与目录」配置已获授权的 API Key 和签名密钥，再用账号密码登录。":"setup","哔咔会话已失效，请重新登录。":"expired","登录失败，请检查用户名或邮箱、密码和应用授权。":"loginFailed","新到旧":"sortNewest","旧到新":"sortOldest","最多点赞":"sortLikes","最多观看":"sortViews","评论":"comments"};
final _pluginMessageTemplates = <String,String>{"name":"PikaPika","latest":"最新漫画","settings":"设置","works":"漫画","search":"按标题、作者或标签搜索","signIn":"登录 PikaPika","apiLogin":"用户名和密码登录","browseQueryGroup":"搜索条件","browseLoadedGroup":"已加载","auth":"请在「账号与授权」登录哔咔。","content":"没有找到可读取的漫画内容，请检查站点页面或访问权限","rate":"已达站点访问上限，请稍后重试","challenge":"站点要求在浏览器中验证","network":"站点暂时不可用","query":"无效的漫画或章节引用","unsupported":"不支持该操作","chapter":"正文","limit":"目录超出单次读取范围，未返回不完整的章节","email":"用户名或邮箱","password":"密码","key":"获授权的 API Key","secret":"获授权的签名密钥","setup":"哔咔原生接口需要应用授权。请先在「连接与目录」配置已获授权的 API Key 和签名密钥，再用账号密码登录。","expired":"哔咔会话已失效，请重新登录。","loginFailed":"登录失败，请检查用户名或邮箱、密码和应用授权。","sortNewest":"新到旧","sortOldest":"旧到新","sortLikes":"最多点赞","sortViews":"最多观看","comments":"评论"};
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

// HMAC-SHA-256 for authorized client requests (RFC 2104, FIPS 180-4).
// SDK 1.24's digest bridge accepts UTF-8 text only. The inner digest and
// key pads are bytes. Do not transcode them or send the key to a service.
int rotate(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

List digest(List input) {
  const constants = [
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];
  final state = [
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];
  final bytes = [...input, 128];
  while (bytes.length % 64 != 56) {
    bytes.add(0);
  }
  for (var shift = 56; shift >= 0; shift -= 8) {
    bytes.add(((input.length * 8) >> shift) & 255);
  }
  for (var offset = 0; offset < bytes.length; offset += 64) {
    final words = <int>[];
    for (var j = offset; j < offset + 64; j += 4) {
      words.add(
        (bytes[j] << 24) |
            (bytes[j + 1] << 16) |
            (bytes[j + 2] << 8) |
            bytes[j + 3],
      );
    }
    for (var j = 16; j < 64; j++) {
      final x = words[j - 15], y = words[j - 2];
      final s0 = rotate(x, 7) ^ rotate(x, 18) ^ (x >> 3);
      final s1 = rotate(y, 17) ^ rotate(y, 19) ^ (y >> 10);
      words.add((words[j - 16] + s0 + words[j - 7] + s1) & 0xffffffff);
    }
    var a = state[0], b = state[1], c = state[2], d = state[3];
    var e = state[4], f = state[5], g = state[6], h = state[7];
    for (var j = 0; j < 64; j++) {
      final big1 = rotate(e, 6) ^ rotate(e, 11) ^ rotate(e, 25);
      final big0 = rotate(a, 2) ^ rotate(a, 13) ^ rotate(a, 22);
      final t = h + big1 + ((e & f) ^ ((~e) & g)) + constants[j] + words[j];
      final u = big0 + ((a & b) ^ (a & c) ^ (b & c));
      h = g;
      g = f;
      f = e;
      e = (d + t) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t + u) & 0xffffffff;
    }
    final block = [a, b, c, d, e, f, g, h];
    for (var j = 0; j < 8; j++) {
      state[j] = (state[j] + block[j]) & 0xffffffff;
    }
  }
  final output = <int>[];
  for (final word in state) {
    for (var shift = 24; shift >= 0; shift -= 8) {
      output.add((word >> shift) & 255);
    }
  }
  return output;
}

String signedRequest(String secret, String message) {
  final bytes = utf8.encode(secret);
  final key = bytes.length > 64 ? digest(bytes) : bytes;
  final outer = <int>[], inner = <int>[];
  for (var i = 0; i < 64; i++) {
    final b = i < key.length ? key[i] : 0;
    outer.add(b ^ 92);
    inner.add(b ^ 54);
  }
  final result = digest([
    ...outer,
    ...digest([...inner, ...utf8.encode(message)]),
  ]);
  return result.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
}

const webOrigin = 'https://manhuabika.com';
Future<Map> renderComicSurface(Map p) async => fail('unsupported', 'unsupported');
Future<Map> handleComicSurfaceAction(Map p) async => fail('unsupported', 'unsupported');

Map describeComic() {
  final sorts = [
    <String, dynamic>{'value': 'dd', 'label': pluginTextFallback('sortNewest'), 'labelKey': 'sortNewest'},
    <String, dynamic>{'value': 'da', 'label': pluginTextFallback('sortOldest'), 'labelKey': 'sortOldest'},
    <String, dynamic>{'value': 'ld', 'label': pluginTextFallback('sortLikes'), 'labelKey': 'sortLikes'},
    <String, dynamic>{'value': 'vd', 'label': pluginTextFallback('sortViews'), 'labelKey': 'sortViews'},
  ];
  final description = comicDescription(
    authSpec(),
    extraOperations: const ['comments', 'commentReplies'],
    commentFeed: const <String, dynamic>{
      'readOnly': true,
      'threads': true,
      'repliesOperation': 'commentReplies',
    },
    extraActions: [
      <String, dynamic>{
        'id': 'comments',
        'page': true,
        'placement': 'body',
        'readOnly': true,
        'label': pluginTextFallback('comments'),
        'labelKey': 'comments',
      },
    ],
    browseSpecs: [
      <String, dynamic>{'entry': 'home', 'sorts': sorts},
      <String, dynamic>{'operation': 'search', 'sorts': sorts},
    ],
    presentation: <String, dynamic>{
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
    },
  );
  // Application credentials belong to this source connection. Signing out
  // clears the user session, while removing the connection clears both.
  description['settings'] = [
    <String, dynamic>{
      'key': 'apiKey',
      'labelKey': 'key',
      'label': pluginTextFallback('key'),
      'group': 'connection',
      'secret': true,
    },
    <String, dynamic>{
      'key': 'clientSecret',
      'labelKey': 'secret',
      'label': pluginTextFallback('secret'),
      'group': 'connection',
      'secret': true,
    },
  ];
  description['search']['urlQueries'] = [
    <String, dynamic>{
      'object': 'works',
      'hosts': ['manhuabika.com'],
      'pathPrefix': '/comic/',
    },
  ];
  return description;
}

// Keep the public identifier of an imported bookmark across upgrades. A
// missing native session can show its saved title, never a web reader.
Map savedBook(String key, Map credentials) {
  if (!validId(key)) return fail('query', 'query');
  final result = book(
    'web:$key',
    'PikaPika · ${key.substring(18)}',
    {},
    url: '$webOrigin/comic/$key',
  );
  result['extensions'] = <String, dynamic>{
    'readerSetup': configured(credentials) ? 'account' : 'connection',
  };
  return result;
}

const api = 'https://picaapi.picacomic.com/';
const imageHosts = ['picacomic.com', 'picacomic.net'];

Future<Map> beginLogin(String method) async {
  if (method.isNotEmpty && method != 'api') {
    return fail('unsupported', 'unsupported');
  }
  final app = obj(await hostCall('credentials', {}));
  if (!configured(app)) return fail('setup', 'configuration');
  return apiForm();
}

Map apiForm() => <String, dynamic>{
  'kind': 'form',
  'labelKey': 'signIn',
  'label': pluginTextFallback('signIn'),
  'fields': [
    <String, dynamic>{
      'key': 'email',
      'labelKey': 'email',
      'label': pluginTextFallback('email'),
      'required': true,
    },
    <String, dynamic>{
      'key': 'password',
      'labelKey': 'password',
      'label': pluginTextFallback('password'),
      'required': true,
      'secret': true,
    },
  ],
};
Map authSpec() => <String, dynamic>{
  ...apiForm(),
  'methods': [
    <String, dynamic>{
      'id': 'api',
      'labelKey': 'apiLogin',
      'label': pluginTextFallback('apiLogin'),
      'icon': 'key',
    },
  ],
  'requiredFields': ['authToken', 'userId'],
  'credentialKeys': ['authToken', 'userId', 'accountName'],
};

bool configured(Map values) {
  final key = str(values['apiKey']);
  final secret = str(values['clientSecret']);
  return validHeader(key) &&
      key.length <= 128 &&
      secret.isNotEmpty &&
      secret.length <= 256;
}

Map apiProblem(int status, bool signingIn) {
  if (status == 401 || (signingIn && status == 400))
    return fail(signingIn ? 'loginFailed' : 'expired', 'auth');
  return problem(status);
}

bool validHeader(String value) => RegExp(r'^[!-~]{1,4096}$').hasMatch(value);

Future<Map> requestApi(String path, Map credentials, {Map? body}) async {
  final token = str(credentials['authToken']);
  final key = str(credentials['apiKey']);
  final secret = str(credentials['clientSecret']);
  final signingIn = path == 'auth/sign-in';
  if (!configured(credentials)) return fail('setup', 'configuration');
  if (!signingIn && !validHeader(token)) return fail('auth', 'auth');
  final method = body == null ? 'GET' : 'POST';
  final rng = obj(await hostCall('crypto', <String, dynamic>{'kind': 'randomHex', 'bytes': 16}));
  var random = str(rng['value']).toLowerCase();
  if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(random)) {
    final entropy = obj(await hostCall('crypto', <String, dynamic>{'kind': 'pkce'}));
    final nonce = str(entropy['challenge'])
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toLowerCase();
    if (nonce.length < 32) return fail('auth', 'auth');
    random = nonce.substring(0, 32);
  }
  final time = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final message = '$path$time$random$method$key'.toLowerCase();
  final mac = obj(
    await hostCall('crypto', <String, dynamic>{
      'kind': 'hmacSha256',
      'key': secret,
      'message': message,
    }),
  );
  final hostSig = str(mac['value']).toLowerCase();
  final signature = RegExp(r'^[0-9a-f]{64}$').hasMatch(hostSig)
      ? hostSig
      : signedRequest(secret, message);
  final res = obj(
    await hostCall('http', <String, dynamic>{
      'url': '$api$path',
      'method': method,
      'redirectPolicy': 'reject',
      'allowHttpErrors': true,
      'headers': <String, dynamic>{
        'accept': 'application/vnd.picacomic.com.v1+json',
        'api-key': key,
        'time': '$time',
        'nonce': random,
        'signature': signature,
        'app-channel': '2',
        'app-platform': 'android',
        'app-version': '2.2.1.3.3.4',
        'app-uuid': 'defaultUuid',
        'app-build-version': '44',
        'image-quality': 'medium',
        if (!signingIn) 'authorization': token,
      },
      if (body != null) 'data': body,
      'contentType': 'application/json; charset=UTF-8',
    }),
  );
  final status = number(res['status']);
  if (status != 200) return apiProblem(status, signingIn);
  final envelope = obj(res['data']);
  if (number(envelope['code']) != 200)
    return apiProblem(number(envelope['code']), signingIn);
  if (envelope['data'] is! Map) return fail('content', 'content');
  return obj(envelope['data']);
}

Future<Map> finishLogin(Map p) async {
  final app = obj(await hostCall('credentials', {}));
  if (!configured(app)) return fail('setup', 'configuration');
  final login = str(p['email']);
  final password = p['password'];
  if (login.isEmpty || password is! String || password.trim().isEmpty)
    return fail('loginFailed', 'auth');
  // An atomic auth commit replaces the credential set. Carry the current
  // connection through the commit, but never reuse the old account token.
  final values = <String, dynamic>{
    'apiKey': str(app['apiKey']),
    'clientSecret': str(app['clientSecret']),
  };
  final session = await requestApi(
    'auth/sign-in',
    values,
    body: <String, dynamic>{'email': login, 'password': password},
  );
  if (failed(session)) return session;
  final token = str(session['token']);
  if (!validHeader(token)) return fail('loginFailed', 'auth');
  values['authToken'] = token;
  final account = await accountInfo(values);
  if (failed(account)) return account;
  return await saveAccount(account['id'], account['name'], values);
}

Future<Map> accountInfo(Map credentials) async {
  final res = await requestApi('users/profile', credentials);
  if (failed(res)) return res;
  final user = obj(res['user']);
  final id = str(user['_id']);
  if (id.isEmpty) return fail('auth', 'auth');
  if (str(credentials['userId']).isNotEmpty && credentials['userId'] != id)
    return fail('auth', 'auth_changed');
  return <String, dynamic>{'id': id, 'name': str(user['name'])};
}

Map picture(dynamic value) {
  final media = obj(value);
  final path = str(media['path']);
  if (path.isEmpty || path.contains('..') || path.startsWith('/'))
    return fail('content', 'media');
  var server = str(media['fileServer']);
  if (server.endsWith('/')) server = server.substring(0, server.length - 1);
  var suffix = '/static/$path';
  if (path.startsWith('tobeimg/')) {
    if (server.isEmpty) server = 'https://img.picacomic.com';
    suffix = '/${path.substring(8)}';
  } else if (path.startsWith('tobs/')) {
    if (server.isEmpty) server = 'https://storage-b.picacomic.com';
    suffix = '/static/${path.substring(5)}';
  }
  if (server.isEmpty) server = 'https://storage1.picacomic.com';
  return resource(safeMedia('$server$suffix', imageHosts), '');
}

bool validId(String id) => RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(id);
Map comic(Map value, {List? chapters}) => book(
  str(value['_id']),
  str(value['title']),
  picture(value['thumb']),
  author: str(value['author']),
  description: str(value['description']),
  count: number(value['pagesCount']),
  replies: number(value['commentsCount']),
  tags: rows(value['tags']),
  chapters: chapters,
);

Future<Map> listing(
  String query,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async {
  if (query.startsWith('https://') || query.startsWith('http://')) {
    const prefix = '$webOrigin/comic/';
    if (cursor.isNotEmpty || !query.startsWith(prefix))
      return fail('query', 'query');
    final key = query.substring(prefix.length);
    if (!validId(key)) return fail('query', 'query');
    final item = await detail('web:$key', credentials);
    if (failed(item)) return item;
    return <String, dynamic>{
      'items': [item],
    };
  }
  final page = cursor.isEmpty ? 1 : number(cursor['page']);
  if (page < 1 || page > 10000) return fail('query', 'query');
  final rawSort = str(params['sort']);
  final sort = const ['dd', 'da', 'ld', 'vd'].contains(rawSort)
      ? rawSort
      : 'dd';
  final res = query.isEmpty
      ? await requestApi('comics?page=$page&s=$sort', credentials)
      : await requestApi(
          'comics/advanced-search?page=$page',
          credentials,
          body: <String, dynamic>{'keyword': query, 'categories': [], 's': sort},
        );
  if (failed(res)) return res;
  final result = obj(res['comics']);
  if (result['docs'] is! List) return fail('content', 'content');
  final items = <String, dynamic>{};
  for (final entry in rows(result['docs'])) {
    final id = str(obj(entry)['_id']);
    if (validId(id)) items[id] = comic(entry);
  }
  return <String, dynamic>{
    'items': items.values.toList(),
    if (items.isNotEmpty && number(result['pages']) > page)
      'cursor': <String, dynamic>{'page': page + 1},
  };
}

Future<Map> detail(String id, Map credentials) async {
  // Preserve an imported bookmark's identity. Both entry points resolve to
  // the same chapter IDs, so the native reader has one position per account.
  final linked = id.startsWith('web:');
  final reference = linked ? id.substring(4) : id;
  if (linked) {
    if (!validId(reference)) return fail('query', 'query');
    if (!configured(credentials) ||
        !validHeader(str(credentials['authToken'])) ||
        str(credentials['userId']).isEmpty)
      return savedBook(reference, credentials);
  }
  final parts = reference.split(':');
  final key = parts.first;
  if (!validId(key)) return fail('query', 'query');
  final reading = parts.length == 2 && positive(parts.last);
  if (!reading && parts.length != 1) return fail('query', 'query');
  Map info = {};
  if (!reading) {
    final res = await requestApi('comics/$key', credentials);
    if (failed(res)) return res;
    info = obj(res['comic']);
    if (info['_id'] != key || str(info['title']).isEmpty)
      return fail('content', 'content');
  }
  final chapters = <Map>[], assets = <Map>[];
  final seen = <String>[];
  final endpoint = reading ? 'order/${parts.last}/pages' : 'eps';
  final first = await requestApi('comics/$key/$endpoint?page=1', credentials);
  if (failed(first)) return first;
  final firstResult = obj(first[reading ? 'pages' : 'eps']);
  final totalPages = number(firstResult['pages']);
  if (number(firstResult['page']) != 1 ||
      totalPages < 1 ||
      rows(firstResult['docs']).isEmpty) {
    return fail('content', 'content');
  }
  if (totalPages > 20) return fail('limit', 'content');
  final pageResponses = <Map>[first];
  if (totalPages > 1) {
    final batchError = await _fetchPagesBatched(
      key,
      endpoint,
      credentials,
      2,
      totalPages,
      pageResponses,
    );
    if (batchError != null) return batchError;
  }
  var title = '';
  for (var idx = 0; idx < pageResponses.length; idx++) {
    final res = pageResponses[idx];
    final expectedPage = idx + 1;
    final result = obj(res[reading ? 'pages' : 'eps']);
    if (number(result['page']) != expectedPage ||
        number(result['pages']) != totalPages ||
        rows(result['docs']).isEmpty) {
      return fail('content', 'content');
    }
    if (reading && expectedPage == 1) title = str(obj(res['ep'])['title']);
    for (final row in rows(result['docs'])) {
      if (reading) {
        final media = picture(row['media']);
        if (failed(media)) return media;
        final asset = str(row['_id']);
        if (!validId(asset) || seen.contains(asset))
          return fail('content', 'content');
        seen.add(asset);
        assets.add(pageAsset(asset, media));
      } else {
        final order = number(row['order']);
        if (order <= 0 || seen.contains('$order'))
          return fail('content', 'content');
        seen.add('$order');
        final label = str(row['title']);
        chapters.add(<String, dynamic>{
          'id': '$key:$order',
          'order': order,
          'title': label.isEmpty ? '#$order' : label,
        });
      }
    }
  }
  if (reading) {
    return await preparedChapter(
      id,
      title.isEmpty ? '#${parts.last}' : title,
      assets,
    );
  }
  chapters.sort((a, b) => a['order'].compareTo(b['order']));
  final result = comic(info, chapters: chapters);
  if (linked) {
    result['id'] = id;
    result['pageUrl'] = '$webOrigin/comic/$key';
  }
  return result;
}

Future<Map?> _fetchPagesBatched(
  String key,
  String endpoint,
  Map credentials,
  int start,
  int end,
  List<Map> out,
) async {
  if (start > end) return null;
  final stop = start + 3 <= end ? start + 3 : end;
  final futures = <Future<Map>>[];
  for (var page = start; page <= stop; page++) {
    futures.add(requestApi('comics/$key/$endpoint?page=$page', credentials));
  }
  final batch = await Future.wait(futures);
  for (final item in batch) {
    if (failed(item)) return item;
    out.add(item);
  }
  return await _fetchPagesBatched(key, endpoint, credentials, stop + 1, end, out);
}

Future<Map> resolvePage(String id, String asset, Map credentials) async {
  if (asset != 'cover' && !validId(asset)) return fail('query', 'query');
  return await preparedPage(id, asset, credentials, imageHosts, '');
}

Map _pikaComment(Map row) {
  final user = obj(row['user']);
  final avatar = picture(user['avatar']);
  final likes = number(row['likesCount']);
  final replies = number(row['commentsCount']);
  return <String, dynamic>{
    'id': str(row['_id']),
    'text': str(row['content']),
    if (str(row['created_at']).isNotEmpty) 'postedAt': str(row['created_at']),
    'author': <String, dynamic>{
      'id': str(user['_id']),
      'name': str(user['name']),
      if (avatar['locator'] != null) 'avatar': avatar['locator'],
    },
    if (likes > 0 || replies > 0)
      'stats': <String, dynamic>{
        if (likes > 0) 'likes': likes,
        if (replies > 0) 'replies': replies,
      },
  };
}

Future<Map> comicComments(
  String id,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async {
  final stripped = id.startsWith('web:') ? id.substring(4) : id;
  final key = stripped.split(':').first;
  if (!validId(key)) return fail('query', 'query');
  final page = cursor.isEmpty ? 1 : number(cursor['page']);
  if (page < 1 || page > 10000) return fail('query', 'query');
  final res = await requestApi('comics/$key/comments?page=$page', credentials);
  if (failed(res)) return res;
  final block = obj(res['comments']);
  final comments = <Map>[];
  for (final raw in rows(block['docs'])) {
    final mapped = _pikaComment(obj(raw));
    if (str(mapped['id']).isNotEmpty) comments.add(mapped);
  }
  final totalPages = number(block['pages']);
  return <String, dynamic>{
    'comments': comments,
    if (comments.isNotEmpty && totalPages > page) 'cursor': <String, dynamic>{'page': page + 1},
  };
}

Future<Map> comicCommentReplies(
  String id,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async {
  if (!validId(id)) return fail('query', 'query');
  final page = cursor.isEmpty ? 1 : number(cursor['page']);
  if (page < 1 || page > 10000) return fail('query', 'query');
  final res = await requestApi('comments/$id/childrens?page=$page', credentials);
  if (failed(res)) return res;
  final block = obj(res['comments']);
  final comments = <Map>[];
  for (final raw in rows(block['docs'])) {
    final mapped = _pikaComment(obj(raw));
    if (str(mapped['id']).isNotEmpty) comments.add(mapped);
  }
  final totalPages = number(block['pages']);
  return <String, dynamic>{
    'comments': comments,
    if (comments.isNotEmpty && totalPages > page) 'cursor': <String, dynamic>{'page': page + 1},
  };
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
