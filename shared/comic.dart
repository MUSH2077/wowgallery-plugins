// Only reference data crosses the catalog/reader boundary. A cover is never a page.
Map obj(dynamic value) => value is Map ? value : {};
List rows(dynamic value) => value is List ? value : [];
String str(dynamic value) => value is String ? value.trim() : '';
int number(dynamic value) => int.tryParse('$value') ?? 0;
bool positive(String id) => RegExp(r'^[1-9][0-9]{0,10}$').hasMatch(id);
Map fail(String key, String code) => {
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
}) => {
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
    {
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
  'search': {
    'defaultEntry': 'home',
    'scopeKey': 'search',
    'scope': pluginTextFallback('search'),
    'targets': [
      {
        'id': 'works',
        'labelKey': 'works',
        'label': pluginTextFallback('works'),
      },
    ],
  },
  'navigation': {
    'destinations': [
      {
        'id': 'home',
        'labelKey': 'works',
        'label': pluginTextFallback('works'),
        'entries': ['home'],
        'icon': 'home',
      },
      {
        'id': 'settings',
        'labelKey': 'settings',
        'label': pluginTextFallback('settings'),
        'kind': 'settings',
        'icon': 'settings',
      },
    ],
  },
  'auth': {
    'labelKey': 'signIn',
    'label': pluginTextFallback('signIn'),
    'identityCredential': 'userId',
    'identityOperation': 'accountInfo',
    ...auth,
  },
  'mediaPolicy': {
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
  return {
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
    'headers': {if (referer.isNotEmpty) 'Referer': referer},
  };
}

Map pageAsset(String id, Map media) => {
  'id': id,
  'kind': 'image',
  'mimeType': media['mimeType'] ?? 'image/jpeg',
  'purposes': ['preview'],
  if (media['locator'] != null) 'thumbnailResource': media,
  if (media['locator'] != null)
    'variants': [
      {'quality': 'medium', 'resource': media},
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
}) => {
  'id': id,
  'title': title,
  'type': 'manga',
  'rating': 'r18',
  'mediaComplete': false,
  if (url.isNotEmpty) 'pageUrl': url,
  if (author.isNotEmpty) 'creator': {'name': author, 'displayName': author},
  if (description.isNotEmpty) 'description': description,
  if (count > 0) 'pageCount': count,
  if (replies > 0) 'stats': {'replies': replies},
  'tags': [
    for (final tag in tags)
      if (str(tag).isNotEmpty) {'name': str(tag)},
  ],
  'assets': [if (cover['locator'] != null) pageAsset('cover', cover)],
  if (chapters != null) 'extensions': {'chapters': chapters},
};

Map chapterWork(String id, String title, List assets) {
  if (assets.isEmpty) return fail('content', 'content');
  return {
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
  final account = {'userId': id, 'accountName': name, ...values};
  for (final field in account.keys) {
    await hostCall('secretWrite', {'field': field, 'value': account[field]});
  }
  return {'ok': true, 'id': id, 'name': name};
}

// Only page locators are prepared, never image bytes, HTML or cookies. The
// bridge binds this short-lived map to the package, instance and session.
Future<Map> preparedChapter(String id, String title, List pages) async {
  final chapter = chapterWork(id, title, pages);
  if (failed(chapter)) return chapter;
  final key = 'pages:$id';
  final slot = obj(
    await hostCall('sessionCache', {'action': 'get', 'key': key}),
  );
  final links = <String, dynamic>{};
  for (final page in pages) {
    links[page['id']] = page['thumbnailResource']['locator'];
  }
  await hostCall('sessionCache', {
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
      await hostCall('sessionCache', {'action': 'get', 'key': 'pages:$id'}),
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

Future<dynamic> sourcePlugin(Map request) async {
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
