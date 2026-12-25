// Public Pixivision feature articles listing & reader — strictly unauthenticated.
String? pwArticleLinkId(String value, String kind) {
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host != 'www.pixiv.net') return null;
  return RegExp('/' + kind + r'/([0-9]+)').firstMatch(uri.path)?.group(1);
}

Future<Map<String, dynamic>> pwArticles(Map p) async {
  final page = pwInt(pwMap(p['cursor'])['page']) ?? 1;
  if (page < 1 || page > 100) return pwError('query');
  final response = pwMap(
    await hostCall('http', {
      'url': 'https://www.pixivision.net/zh/c/illustration',
      'query': {'p': '$page'},
      'responseType': 'text',
      'maxBytes': 1048576,
      'allowHttpErrors': true,
      'redirectPolicy': 'reject',
      'headers': {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140.0.0.0 Safari/537.36',
        'Accept': 'text/html',
      },
    }),
  );
  if (response['status'] != 200) {
    return {
      '_error': pluginTextFallback('featureUnavailable'),
      'messageKey': 'featureUnavailable',
      'code': 'content',
    };
  }
  final parsed = pwMap(
    await hostCall('html', {
      'html': response['data'],
      'groups': [
        {
          'key': 'cards',
          'selector': 'li.article-card-container, article.arc__article-card',
          'fields': [
            {'key': 'title', 'selector': 'h2.arc__title a, .arc__title'},
            {'key': 'href', 'selector': 'a.arc__title-link, h2.arc__title a, a', 'attribute': 'href'},
            {'key': 'cover', 'selector': 'img', 'attribute': 'src'},
            {'key': 'thumbStyle', 'selector': '._thumbnail', 'attribute': 'style'},
            {'key': 'date', 'selector': 'time', 'attribute': 'datetime'},
          ],
        },
      ],
    }),
  );
  final records = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (final row in pwList(parsed['cards'])) {
    final m = pwMap(row);
    var href = pwStr(m['href']).trim();
    if (href.startsWith('/')) href = 'https://www.pixivision.net$href';
    final uri = Uri.tryParse(href);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'www.pixivision.net' ||
        !RegExp(r'^/[a-z-]+/a/([0-9]+)/?$').hasMatch(uri.path)) {
      continue;
    }
    final id = RegExp(r'/a/([0-9]+)').firstMatch(uri.path)?.group(1) ?? '';
    if (id.isEmpty || !seen.add(id)) continue;
    var rawCover = pwStr(m['cover']).trim();
    if (rawCover.isEmpty) {
      final bgMatch = RegExp(
        r'''url\(\s*['"]?(https://[^)"'\s]+)['"]?\s*\)''',
      ).firstMatch(pwStr(m['thumbStyle']));
      if (bgMatch != null) rawCover = bgMatch.group(1) ?? '';
    }
    final cover = pwPximgUrl(rawCover);
    records.add({
      'id': id,
      'kind': 'article',
      'title': pwStr(m['title']).isEmpty ? 'Pixivision #$id' : pwStr(m['title']),
      if (pwStr(m['date']).isNotEmpty) 'updatedAt': pwStr(m['date']),
      if (cover != null) 'coverUrl': cover,
      if (cover != null)
        'coverResource': {
          'kind': 'http',
          'locator': cover,
          'headers': pwMediaHeaders(),
          'mimeType': 'image/jpeg',
        },
      'browseOperation': 'article',
      'parameters': {'url': uri.toString()},
    });
  }
  return {
    'records': records,
    'cursor': records.isNotEmpty ? {'page': page + 1} : null,
  };
}

Future<Map<String, dynamic>> pwArticle(Map p) async {
  final uri = Uri.tryParse(pwStr(p['url']).trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'www.pixivision.net' ||
      uri.port != 443 ||
      uri.userInfo.isNotEmpty ||
      !RegExp(r'^/[a-z-]+/a/[0-9]+/?$').hasMatch(uri.path)) {
    return {
      '_error': pluginTextFallback('invalidFeatureUrl'),
      'messageKey': 'invalidFeatureUrl',
      'code': 'content',
    };
  }
  // Public article requests deliberately carry no account credentials.
  final response = pwMap(
    await hostCall('http', {
      'url': uri.toString(),
      'responseType': 'text',
      'maxBytes': 1048576,
      'allowHttpErrors': true,
      'redirectPolicy': 'reject',
      'headers': {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140.0.0.0 Safari/537.36',
        'Accept': 'text/html',
      },
    }),
  );
  if (response['status'] != 200) {
    return {
      '_error': pluginTextFallback('featureUnavailable'),
      'messageKey': 'featureUnavailable',
      'code': 'content',
    };
  }
  final parsed = pwMap(
    await hostCall('html', {
      'html': response['data'],
      'groups': [
        {
          'key': 'meta',
          'selector': 'article',
          'fields': [
            {'key': 'title', 'selector': 'h1.am__title'},
            {'key': 'date', 'selector': 'time.am__sub-info__date', 'attribute': 'datetime'},
            {
              'key': 'cover',
              'selector': '.am__body ._feature-article-body__article_thumbnail img.aie__image',
              'attribute': 'src',
            },
          ],
        },
        {
          'key': 'paragraphs',
          'selector': 'article .am__body ._feature-article-body__paragraph .fab__paragraph p',
          'fields': [
            {'key': 'text'},
          ],
        },
        {
          'key': 'works',
          'selector': 'article .am__body .am__work',
          'fields': [
            {'key': 'title', 'selector': '.am__work__title a'},
            {'key': 'url', 'selector': '.am__work__title a', 'attribute': 'href'},
            {'key': 'image', 'selector': 'img.am__work__illust', 'attribute': 'src'},
            {'key': 'author', 'selector': '.am__work__user-name a'},
            {'key': 'authorUrl', 'selector': '.am__work__user-name a', 'attribute': 'href'},
            {'key': 'avatar', 'selector': 'img.am__work__uesr-icon', 'attribute': 'src'},
          ],
        },
      ],
    }),
  );
  final metaList = pwList(parsed['meta']);
  if (metaList.isEmpty) {
    return {
      'article': {
        'id': p['id'],
        'title': pluginTextFallback('articleParseFailed'),
        'titleKey': 'articleParseFailed',
        'pageUrl': uri.toString(),
      },
      'warning': pluginTextFallback('articleStructureUnrecognized'),
      'warningKey': 'articleStructureUnrecognized',
      'items': [],
    };
  }
  final meta = pwMap(metaList.first);
  final items = <Map<String, dynamic>>[];
  for (final row in pwList(parsed['works'])) {
    final m = pwMap(row);
    final id = pwArticleLinkId(pwStr(m['url']), 'artworks');
    if (id == null) continue;
    final authorId = pwArticleLinkId(pwStr(m['authorUrl']), 'users');
    final image = pwPximgUrl(m['image']);
    final avatar = pwPximgUrl(m['avatar']);
    items.add({
      'id': id,
      'title': m['title'],
      'type': 'illust',
      'mediaComplete': false,
      'pageUrl': 'https://www.pixiv.net/artworks/$id',
      'creator': {
        if (authorId != null) 'id': authorId,
        'name': m['author'],
        'displayName': m['author'],
        if (authorId != null) 'lookupKey': authorId,
        if (authorId != null) 'canonicalKey': 'pixiv:$authorId',
        if (authorId != null)
          'identity': {'namespace': 'pixiv', 'id': authorId, 'verified': true},
        if (avatar != null) 'avatarUrl': avatar,
        if (avatar != null)
          'avatarResource': {
            'kind': 'http',
            'locator': avatar,
            'headers': pwMediaHeaders(),
          },
      },
      'assets': [
        if (image != null)
          {
            'id': id,
            'kind': 'image',
            'previewUrl': image,
            'thumbnailUrl': image,
            'mimeType': 'image/jpeg',
            'thumbnailResource': {
              'kind': 'http',
              'locator': image,
              'headers': pwMediaHeaders(),
              'mimeType': 'image/jpeg',
            },
          },
      ],
    });
  }
  final cover = pwPximgUrl(meta['cover']);
  return {
    'article': {
      'id': p['id'],
      'title': pwStr(meta['title']).isEmpty
          ? pluginTextFallback('features')
          : pwStr(meta['title']),
      'pageUrl': uri.toString(),
      if (meta['date'] != null) 'updatedAt': meta['date'],
      'description': pwList(parsed['paragraphs'])
          .map((v) => pwStr(pwMap(v)['text']))
          .where((v) => v.isNotEmpty)
          .join('\n\n'),
      if (cover != null) 'coverUrl': cover,
      if (cover != null)
        'coverResource': {
          'kind': 'http',
          'locator': cover,
          'headers': pwMediaHeaders(),
          'mimeType': 'image/jpeg',
        },
    },
    'items': items,
    if (items.isEmpty) 'warning': pluginTextFallback('articleNoIllusts'),
    if (items.isEmpty) 'warningKey': 'articleNoIllusts',
  };
}
