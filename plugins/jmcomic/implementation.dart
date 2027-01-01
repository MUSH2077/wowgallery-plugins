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
  return {'id': id, 'name': Uri.decodeComponent(id)};
}

List comicExtraOperations() => const ['comments'];
List comicExtraEntries() => const [];
Map comicCommentFeed() => const {'readOnly': true};
List comicExtraActions() => [
  {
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
    {'value': 'mr', 'label': pluginTextFallback('sortLatest'), 'labelKey': 'sortLatest'},
    {'value': 'mv', 'label': pluginTextFallback('sortViews'), 'labelKey': 'sortViews'},
    {'value': 'mp', 'label': pluginTextFallback('sortPictures'), 'labelKey': 'sortPictures'},
    {'value': 'tf', 'label': pluginTextFallback('sortFavorites'), 'labelKey': 'sortFavorites'},
  ];
  return [
    {'entry': 'home', 'sorts': sorts},
    {'operation': 'search', 'sorts': sorts},
  ];
}

Map comicPresentation() => {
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
    query: {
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
  return {
    'items': found.values.toList(),
    if (more && found.isNotEmpty) 'cursor': {'page': page + 1},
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
    chapters[key] = {
      'id': '$id:photo:$key',
      'title': label.isEmpty ? '#$key' : label,
    };
  }
  if (chapters.isEmpty) {
    final key = match(str(first(data, 'start')['url']), r'/photo/(\d+)');
    chapters[id] = {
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
        page['extensions'] = {'verticalBands': 10};
      } else {
        batchPages.add(page);
        batchTexts.add('$key$name');
      }
    }
    if (batchTexts.isNotEmpty) {
      final batch = obj(
        await hostCall('crypto', {'kind': 'md5Batch', 'texts': batchTexts}),
      );
      final digests = batch['values'];
      final divisor = chapterId >= 421926 ? 8 : 10;
      if (digests is List && digests.length == batchTexts.length) {
        for (var i = 0; i < batchPages.length; i++) {
          final text = str(digests[i]);
          if (text.length != 32) return fail('layout', 'content');
          final count = 2 * (1 + text.codeUnitAt(31) % divisor);
          if (count < 2 || count > 20) return fail('layout', 'content');
          batchPages[i]['extensions'] = {'verticalBands': count};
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
    await hostCall('crypto', {'kind': 'md5', 'text': texts[index]}),
  );
  final text = str(digest['value']);
  if (text.length != 32) return fail('layout', 'content');
  final count = 2 * (1 + text.codeUnitAt(31) % divisor);
  if (count < 2 || count > 20) return fail('layout', 'content');
  pages[index]['extensions'] = {'verticalBands': count};
  return await _applyBandsFallback(pages, texts, divisor, index + 1);
}

// Match the published reader's page geometry. The page name includes its
// leading zeros. This is a public layout selector, with no credential input.
Future<int> pageBands(String chapter, String name) async {
  final id = number(chapter);
  if (id < 268850) return 10;
  final digest = obj(
    await hostCall('crypto', {'kind': 'md5', 'text': '$chapter$name'}),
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
    comments.add({
      'id': rawId.isNotEmpty ? rawId : 'jm-$index',
      'text': text,
      if (postedAt.isNotEmpty) 'postedAt': postedAt,
      'author': {'id': authorName, 'name': authorName},
    });
  }
  return {'comments': comments};
}

Future<Map> comicCommentReplies(
  String id,
  Map cursor,
  Map credentials, [
  Map params = const {},
]) async => fail('unsupported', 'unsupported');
