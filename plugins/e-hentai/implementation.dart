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
  return {'id': id, 'name': 'E-Hentai #$id'};
}

List comicExtraOperations() => const ['renderSurface', 'onAction', 'comments'];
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
List comicExtraEntries() => [
  {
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
    {'id': '1021', 'title': pluginTextFallback('catDoujinshi'), 'subtitle': 'Doujinshi', 'badge': 'f_cats=1021'},
    {'id': '1019', 'title': pluginTextFallback('catManga'), 'subtitle': 'Manga', 'badge': 'f_cats=1019'},
    {'id': '1015', 'title': pluginTextFallback('catArtistCg'), 'subtitle': 'Artist CG', 'badge': 'f_cats=1015'},
    {'id': '991', 'title': pluginTextFallback('catNonH'), 'subtitle': 'Non-H', 'badge': 'f_cats=991'},
    {'id': '767', 'title': pluginTextFallback('catImageSet'), 'subtitle': 'Image Set', 'badge': 'f_cats=767'},
  ];
  final visible = valid == '0'
      ? rows
      : rows.where((r) => r['id'] == valid).toList();
  return {
    'schemaVersion': 1,
    'title': pluginTextFallback('guideTitle'),
    'state': {'category': valid},
    'layout': {
      'refreshable': false,
      'header': {
        'id': 'eh_cat_filter',
        'type': 'filter_bar',
        'stateKey': 'category',
        'selected': valid,
        'options': [
          {'value': '0', 'label': pluginTextFallback('catAll')},
          {'value': '1021', 'label': pluginTextFallback('catDoujinshi')},
          {'value': '1019', 'label': pluginTextFallback('catManga')},
          {'value': '1015', 'label': pluginTextFallback('catArtistCg')},
          {'value': '991', 'label': pluginTextFallback('catNonH')},
          {'value': '767', 'label': pluginTextFallback('catImageSet')},
        ],
        'onChange': {'type': 'dispatch', 'event': 'select_category'},
      },
      'body': [
        {
          'type': 'hero_header',
          'title': pluginTextFallback('guideHeroTitle'),
          'subtitle': pluginTextFallback('guideHeroSubtitle'),
        },
        {
          'type': 'notice_banner',
          'title': pluginTextFallback('guideNoticeTitle'),
          'subtitle': pluginTextFallback('guideNoticeBody'),
          'tone': 'muted',
        },
        {
          'type': 'section',
          'title': pluginTextFallback('guideCategories'),
          'child': {
            'type': 'list',
            'items': [
              for (final c in visible)
                {
                  'type': 'media_card',
                  'itemId': 'cat_${c['id']}',
                  'title': c['title'],
                  'subtitle': c['subtitle'],
                  'badge': c['badge'],
                  'onTap': {'type': 'toast', 'message': 'f_cats=${c['id']}'},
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
    return {'ok': true, 'state': view['state'], 'view': view};
  }
  return {'ok': true, 'toast': pluginTextFallback('guideNoticeTitle')};
}

List comicBrowseSpecs() {
  final filters = [
    {
      'key': 'category',
      'label': pluginTextFallback('filterCategory'),
      'labelKey': 'filterCategory',
      'type': 'select',
      'default': '0',
      'options': [
        {'value': '0', 'label': pluginTextFallback('catAll'), 'labelKey': 'catAll'},
        {'value': '1021', 'label': pluginTextFallback('catDoujinshi'), 'labelKey': 'catDoujinshi'},
        {'value': '1019', 'label': pluginTextFallback('catManga'), 'labelKey': 'catManga'},
        {'value': '1015', 'label': pluginTextFallback('catArtistCg'), 'labelKey': 'catArtistCg'},
        {'value': '991', 'label': pluginTextFallback('catNonH'), 'labelKey': 'catNonH'},
        {'value': '767', 'label': pluginTextFallback('catImageSet'), 'labelKey': 'catImageSet'},
      ],
    },
  ];
  return [
    {'entry': 'home', 'filters': filters},
    {'operation': 'search', 'filters': filters},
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
  'surfaces': {'guide': 'eh_guide'},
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
    query: {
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
  return {
    'items': items.values.toList(),
    if (items.isNotEmpty && positive(token) && token != next)
      'cursor': {'next': token},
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
      {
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
      query: {if (index > 0) 'p': index},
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
      query: {if (reload.isNotEmpty) 'nl': reload},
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
    comments.add({
      'id': commentId,
      'text': text,
      if (postedAt.isNotEmpty) 'postedAt': postedAt,
      'author': {'id': authorName, 'name': authorName},
      if (score != 0) 'stats': {'score': score},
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
