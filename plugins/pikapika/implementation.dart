const webOrigin = 'https://manhuabika.com';
Future<Map> renderComicSurface(Map p) async => fail('unsupported', 'unsupported');
Future<Map> handleComicSurfaceAction(Map p) async => fail('unsupported', 'unsupported');

Map describeComic() {
  final sorts = [
    {'value': 'dd', 'label': pluginTextFallback('sortNewest'), 'labelKey': 'sortNewest'},
    {'value': 'da', 'label': pluginTextFallback('sortOldest'), 'labelKey': 'sortOldest'},
    {'value': 'ld', 'label': pluginTextFallback('sortLikes'), 'labelKey': 'sortLikes'},
    {'value': 'vd', 'label': pluginTextFallback('sortViews'), 'labelKey': 'sortViews'},
  ];
  final description = comicDescription(
    authSpec(),
    extraOperations: const ['comments', 'commentReplies'],
    commentFeed: const {
      'readOnly': true,
      'threads': true,
      'repliesOperation': 'commentReplies',
    },
    extraActions: [
      {
        'id': 'comments',
        'page': true,
        'placement': 'body',
        'readOnly': true,
        'label': pluginTextFallback('comments'),
        'labelKey': 'comments',
      },
    ],
    browseSpecs: [
      {'entry': 'home', 'sorts': sorts},
      {'operation': 'search', 'sorts': sorts},
    ],
    presentation: {
      'browse': {
        'layoutPreset': 'editorial_masonry',
        'layoutConfig': {
          'layout': 'masonry', 'columns': 2, 'columnsLandscape': 4,
          'cardStyle': 'standard', 'spacingDp': 8, 'tileRadius': 10,
          'showTitle': true, 'showCreator': false,
          'showSourceBadge': false, 'showTime': false,
          'coverFit': 'contain',
        },
      },
      'presets': ['album_grid', 'grid'],
      'chrome': {'headerStyle': 'compact'},
      'work.card': {
        'blocks': [
          {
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
    {
      'key': 'apiKey',
      'labelKey': 'key',
      'label': pluginTextFallback('key'),
      'group': 'connection',
      'secret': true,
    },
    {
      'key': 'clientSecret',
      'labelKey': 'secret',
      'label': pluginTextFallback('secret'),
      'group': 'connection',
      'secret': true,
    },
  ];
  description['search']['urlQueries'] = [
    {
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
  result['extensions'] = {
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

Map apiForm() => {
  'kind': 'form',
  'labelKey': 'signIn',
  'label': pluginTextFallback('signIn'),
  'fields': [
    {
      'key': 'email',
      'labelKey': 'email',
      'label': pluginTextFallback('email'),
      'required': true,
    },
    {
      'key': 'password',
      'labelKey': 'password',
      'label': pluginTextFallback('password'),
      'required': true,
      'secret': true,
    },
  ],
};
Map authSpec() => {
  ...apiForm(),
  'methods': [
    {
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
  final rng = obj(await hostCall('crypto', {'kind': 'randomHex', 'bytes': 16}));
  var random = str(rng['value']).toLowerCase();
  if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(random)) {
    final entropy = obj(await hostCall('crypto', {'kind': 'pkce'}));
    final nonce = str(entropy['challenge'])
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toLowerCase();
    if (nonce.length < 32) return fail('auth', 'auth');
    random = nonce.substring(0, 32);
  }
  final time = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final message = '$path$time$random$method$key'.toLowerCase();
  final mac = obj(
    await hostCall('crypto', {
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
    await hostCall('http', {
      'url': '$api$path',
      'method': method,
      'redirectPolicy': 'reject',
      'allowHttpErrors': true,
      'headers': {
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
  final values = {
    'apiKey': str(app['apiKey']),
    'clientSecret': str(app['clientSecret']),
  };
  final session = await requestApi(
    'auth/sign-in',
    values,
    body: {'email': login, 'password': password},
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
  return {'id': id, 'name': str(user['name'])};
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
    return {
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
          body: {'keyword': query, 'categories': [], 's': sort},
        );
  if (failed(res)) return res;
  final result = obj(res['comics']);
  if (result['docs'] is! List) return fail('content', 'content');
  final items = <String, dynamic>{};
  for (final entry in rows(result['docs'])) {
    final id = str(obj(entry)['_id']);
    if (validId(id)) items[id] = comic(entry);
  }
  return {
    'items': items.values.toList(),
    if (items.isNotEmpty && number(result['pages']) > page)
      'cursor': {'page': page + 1},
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
        chapters.add({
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
  return {
    'id': str(row['_id']),
    'text': str(row['content']),
    if (str(row['created_at']).isNotEmpty) 'postedAt': str(row['created_at']),
    'author': {
      'id': str(user['_id']),
      'name': str(user['name']),
      if (avatar['locator'] != null) 'avatar': avatar['locator'],
    },
    if (likes > 0 || replies > 0)
      'stats': {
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
  return {
    'comments': comments,
    if (comments.isNotEmpty && totalPages > page) 'cursor': {'page': page + 1},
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
  return {
    'comments': comments,
    if (comments.isNotEmpty && totalPages > page) 'cursor': {'page': page + 1},
  };
}
