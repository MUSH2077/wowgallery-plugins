// Public website reads for Pixiv collections — strictly unauthenticated.
// No Cookie, Bearer, account lookup, auth refresh or embedded third-party fetch.
String? pixivCollectionId(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      !['www.pixiv.net', 'pixiv.net'].contains(uri.host) ||
      uri.hasPort ||
      uri.userInfo.isNotEmpty ||
      value.length > 4096 ||
      !RegExp(
        r'^https://(?:www\.)?pixiv\.net/',
        caseSensitive: false,
      ).hasMatch(value.trim())) {
    return null;
  }
  return RegExp(r'^/(?:[a-z]{2}(?:-[a-z]{2})?/)?collections/([0-9]{1,32})/?$')
      .firstMatch(uri.path)
      ?.group(1);
}

Map<String, dynamic> pixivCollectionFailure(
  String key,
  String code, [
  int? status,
]) => {
  '_error': pluginTextFallback(key),
  'messageKey': key,
  'code': code,
  if (status != null) 'status': status,
};

Future<Map<String, dynamic>> pixivCollectionGet(
  String path,
  Map<String, dynamic> query,
) async {
  final response = await hostCall('http', {
    'url': 'https://www.pixiv.net$path',
    'query': query,
    'redirectPolicy': 'reject',
    'allowHttpErrors': true,
    'headers': {
      'Accept': 'application/json',
      'Referer': 'https://www.pixiv.net/',
      'User-Agent': 'Mozilla/5.0 (Android; WowGallery)',
    },
  });
  final status = response['status'];
  if (status == 429) {
    return pixivCollectionFailure('collectionRateLimit', 'rate_limit', status);
  }
  if (status == 401 || status == 403) {
    return pixivCollectionFailure(
      'collectionRestricted',
      'content_restricted',
      status,
    );
  }
  if (status == 404) {
    return pixivCollectionFailure('collectionUnavailable', 'content', status);
  }
  if (status != 200) {
    return pixivCollectionFailure('collectionReadFailed', 'source', status);
  }
  final json = pwMap(response['data']);
  if (json['error'] == true) {
    return pixivCollectionFailure('collectionUnavailable', 'content');
  }
  if (json['error'] != false || json['body'] is! Map) {
    return pixivCollectionFailure('content', 'content');
  }
  return pwMap(json['body']);
}

Map<String, dynamic> pixivCollectionCreator(Map value) {
  final uid = '${value['userId'] ?? ''}'.trim();
  final name = '${value['userName'] ?? ''}'.trim();
  return {
    'id': uid,
    'name': name.isEmpty ? uid : name,
    'displayName': name.isEmpty ? uid : name,
    if (uid.isNotEmpty) 'lookupKey': uid,
    if (uid.isNotEmpty) 'canonicalKey': 'pixiv:$uid',
    if (uid.isNotEmpty)
      'identity': {'namespace': 'pixiv', 'id': uid, 'verified': true},
  };
}

Map<String, dynamic> pixivCollectionSummary(Map value, String id) => {
  'id': id,
  'collectionId': id,
  'kind': 'orderedCollection',
  'title': value['title'] ?? id,
  'description': value['caption'],
  'creator': pixivCollectionCreator(value),
  'creatorLabel': pluginTextFallback('collectionCurator'),
  'creatorLabelKey': 'collectionCurator',
  'typeLabel': pluginTextFallback('collectionsLabel'),
  'typeLabelKey': 'collectionsLabel',
  'browseOperation': 'collection',
  'isSpoiler': value['isSpoiler'] == true,
  if (value.isEmpty) 'notice': pluginTextFallback('collectionUnavailable'),
  if (value.isEmpty) 'noticeKey': 'collectionUnavailable',
};

Future<Map<String, dynamic>> pixivCreatorCollections(Map p) async {
  final id = '${p['id'] ?? ''}';
  if (!RegExp(r'^[0-9]{1,32}$').hasMatch(id)) {
    return pixivCollectionFailure('collectionInvalidInput', 'input');
  }
  final cursor = pwMap(p['cursor']);
  final raw = pwMap(cursor['raw']);
  var ids = <String>[];
  var offset = 0;
  if (p['cursor'] != null) {
    if (raw['creatorId'] != id ||
        raw['ids'] is! List ||
        raw['offset'] is! int) {
      return pixivCollectionFailure('collectionInvalidInput', 'input');
    }
    ids = (raw['ids'] as List).map((value) => '$value').toList();
    offset = raw['offset'] as int;
    if (ids.length > 10000 ||
        offset < 0 ||
        offset >= ids.length ||
        ids.any((value) => !RegExp(r'^[0-9]{1,32}$').hasMatch(value))) {
      return pixivCollectionFailure('collectionInvalidInput', 'input');
    }
  } else {
    final profile = await pixivCollectionGet('/ajax/user/$id/profile/all', {});
    if (profile['_error'] != null) return profile;
    if (profile['collectionIds'] is! List) {
      return pixivCollectionFailure('content', 'content');
    }
    for (final value in profile['collectionIds']) {
      final collectionId = '$value';
      if (!RegExp(r'^[0-9]{1,32}$').hasMatch(collectionId)) {
        return pixivCollectionFailure('content', 'content');
      }
      if (!ids.contains(collectionId)) ids.add(collectionId);
    }
    if (ids.length > 10000) {
      return pixivCollectionFailure('collectionTooLarge', 'content');
    }
  }
  if (ids.isEmpty) return {'records': [], 'cursor': null};
  final end = offset + 20 < ids.length ? offset + 20 : ids.length;
  final selected = ids.sublist(offset, end);
  final body = await pixivCollectionGet('/ajax/user/$id/profile/collections', {
    'ids[]': selected,
  });
  if (body['_error'] != null) return body;
  if (body['works'] is! List) {
    return pixivCollectionFailure('content', 'content');
  }
  final summaries = <String, dynamic>{};
  for (final value in body['works']) {
    if (value is Map) summaries['${value['id']}'] = value;
  }
  return {
    'records': [
      for (final collectionId in selected)
        pixivCollectionSummary(pwMap(summaries[collectionId]), collectionId),
    ],
    'cursor': end < ids.length
        ? {
            'page': (pwInt(cursor['page']) ?? 1) + 1,
            'raw': {'creatorId': id, 'ids': ids, 'offset': end},
          }
        : null,
  };
}

bool pixivCollectionLayoutValid(Map tile) {
  final position = pwMap(pwMap(tile['layout'])['position']);
  return position['x'] is int &&
      position['y'] is int &&
      (position['x'] as int) >= 0 &&
      (position['x'] as int) < 6 &&
      (position['y'] as int) >= 0 &&
      (position['y'] as int) <= 100000;
}

Map<String, dynamic> pixivCollectionTile(
  Map tile,
  int ordinal,
  String collectionId,
  Map<String, dynamic> body,
) {
  final type = tile['type'];
  final workType = tile['workType'];
  final workId = '${tile['workId'] ?? ''}';
  final thumbnails = pwMap(body['thumbnails']);
  final values = thumbnails[workType == 'novel' ? 'novel' : 'illust'];
  var work = <String, dynamic>{};
  if (values is List) {
    for (final value in values) {
      if (value is Map && '${value['id']}' == workId) work = pwMap(value);
    }
  }
  final record = <String, dynamic>{
    'id': '$collectionId/${tile['id'] ?? ordinal}/$ordinal',
    'kind': 'orderedEntry',
    'tileId': tile['id'],
    'originalOrdinal': ordinal,
    'layout': tile['layout'],
    if (tile['quotePage'] != null) 'quotePage': tile['quotePage'],
  };
  final originalUrl = 'https://www.pixiv.net/collections/$collectionId';
  if (tile['status'] != 'Active' ||
      (tile['xRestrict'] is num && (tile['xRestrict'] as num) > 0) ||
      work['isMasked'] == true ||
      (work['xRestrict'] is num && (work['xRestrict'] as num) > 0) ||
      (work['restrict'] is num && (work['restrict'] as num) > 0)) {
    return {
      ...record,
      'contentType': 'unavailable',
      'url': originalUrl,
      'notice': pluginTextFallback('collectionItemUnavailable'),
      'noticeKey': 'collectionItemUnavailable',
    };
  }
  if (type == 'Text') {
    if (tile['text'] is! String) {
      return {
        ...record,
        'contentType': 'unknown',
        'notice': pluginTextFallback('collectionUnknownItem'),
        'noticeKey': 'collectionUnknownItem',
        'url': originalUrl,
      };
    }
    return {...record, 'contentType': 'text', 'text': tile['text']};
  }
  if (type == 'ExternalUrl') {
    final uri = Uri.tryParse('${tile['url'] ?? ''}');
    final safe =
        uri != null &&
        ['http', 'https'].contains(uri.scheme) &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
    return {
      ...record,
      'contentType': 'external',
      'title': tile['title'],
      'description': tile['description'],
      'typeLabel': pluginTextFallback('collectionExternal'),
      'typeLabelKey': 'collectionExternal',
      if (safe) 'url': uri.toString(),
      if (!safe) 'notice': pluginTextFallback('collectionItemUnavailable'),
      if (!safe) 'noticeKey': 'collectionItemUnavailable',
    };
  }
  if (type == 'Work' &&
      ['illust', 'novel'].contains(workType) &&
      RegExp(r'^[0-9]{1,32}$').hasMatch(workId)) {
    if (work.isEmpty) {
      return {
        ...record,
        'contentType': 'unavailable',
        'url': originalUrl,
        'notice': pluginTextFallback('collectionItemUnavailable'),
        'noticeKey': 'collectionItemUnavailable',
      };
    }
    final creator = pixivCollectionCreator(work);
    if (workType == 'novel') {
      return {
        ...record,
        'contentType': 'external',
        'title': work['title'],
        'creator': creator,
        'creatorLabel': pluginTextFallback('collectionAuthor'),
        'creatorLabelKey': 'collectionAuthor',
        'typeLabel': pluginTextFallback('collectionNovel'),
        'typeLabelKey': 'collectionNovel',
        'url': 'https://www.pixiv.net/novel/show.php?id=$workId',
      };
    }
    final quotedUrls = pwMap(tile['quotePageUrls']);
    final image = pwPximgUrl(
      tile['quotePage'] == null
          ? work['url']
          : quotedUrls['260x260'] ?? quotedUrls['540x540'],
    );
    return {
      ...record,
      'contentType': 'work',
      'title': work['title'],
      'creator': creator,
      'creatorLabel': pluginTextFallback('collectionAuthor'),
      'creatorLabelKey': 'collectionAuthor',
      'work': {
        'id': workId,
        'title': work['title'],
        'creator': creator,
        'mediaComplete': false,
        'tags': work['tags'] is List ? work['tags'] : [],
        'isAiGenerated': work['aiType'] == 2,
        'assets': [
          if (image != null)
            {
              'id':
                  (pwInt(work['pageCount']) ?? 0) > 1 ||
                      (pwInt(tile['quotePage']) ?? 0) > 0
                  ? '$workId-${tile['quotePage'] ?? 0}'
                  : workId,
              'thumbnailUrl': image,
              'thumbnailResource': {
                'kind': 'http',
                'locator': image,
                'headers': {'Referer': 'https://www.pixiv.net/'},
              },
            },
        ],
      },
    };
  }
  return {
    ...record,
    'contentType': 'unknown',
    'url': originalUrl,
    'notice': pluginTextFallback('collectionUnknownItem'),
    'noticeKey': 'collectionUnknownItem',
  };
}

Future<Map<String, dynamic>> pixivCollection(Map p) async {
  final id = '${p['id'] ?? ''}';
  if (!RegExp(r'^[0-9]{1,32}$').hasMatch(id)) {
    return pixivCollectionFailure('collectionInvalidInput', 'input');
  }
  final raw = pwMap(pwMap(p['cursor'])['raw']);
  var offset = 0;
  if (p['cursor'] != null) {
    if (raw['collectionId'] != id ||
        raw['offset'] is! int ||
        raw['revision'] is! String) {
      return pixivCollectionFailure('collectionInvalidInput', 'input');
    }
    offset = raw['offset'] as int;
    if (offset <= 0 || offset > 2000) {
      return pixivCollectionFailure('collectionInvalidInput', 'input');
    }
  }
  final body = await pixivCollectionGet('/ajax/collection/$id', {});
  if (body['_error'] != null) return body;
  final data = pwMap(body['data']);
  final detail = pwMap(data['detail']);
  if (detail['tiles'] is! List) {
    return pixivCollectionFailure('content', 'content');
  }
  var summary = pwMap(pwMap(data['userCollections'])[id]);
  final summaries = pwMap(body['thumbnails'])['collection'];
  if (summaries is List) {
    for (final value in summaries) {
      if (value is Map && '${value['id']}' == id) summary = pwMap(value);
    }
  }
  if (summary.isEmpty) {
    return pixivCollectionFailure('collectionUnavailable', 'content');
  }
  if (summary['status'] != 'public' ||
      (summary['xRestrict'] is num && (summary['xRestrict'] as num) > 0)) {
    return pixivCollectionFailure('collectionRestricted', 'content_restricted');
  }
  final tiles = detail['tiles'] as List;
  if (tiles.length > 2000) {
    return pixivCollectionFailure('collectionTooLarge', 'content');
  }
  if (summary['isSpoiler'] == true &&
      p['revealSpoilers'] != true &&
      p['revealSpoilers'] != 'true') {
    return {
      'records': [
        {
          ...pixivCollectionSummary(summary, id),
          'kind': 'orderedHeader',
          'locked': true,
          'notice': pluginTextFallback('collectionSpoilerNotice'),
          'noticeKey': 'collectionSpoilerNotice',
          'parameters': {'revealSpoilers': true},
          'submitLabel': pluginTextFallback('collectionRevealSpoilers'),
          'submitLabelKey': 'collectionRevealSpoilers',
        },
      ],
      'cursor': null,
    };
  }
  final revision = await hostCall('crypto', {
    'kind': 'md5',
    'text': jsonEncode(tiles),
  });
  if (p['cursor'] != null &&
      (raw['revision'] != revision['value'] || offset >= tiles.length)) {
    return pixivCollectionFailure('collectionChanged', 'content');
  }
  final ordered = <Map<String, dynamic>>[];
  for (var i = 0; i < tiles.length; i++) {
    ordered.add({'tile': pwMap(tiles[i]), 'ordinal': i});
  }
  ordered.sort((a, b) {
    final ta = a['tile'] as Map;
    final tb = b['tile'] as Map;
    final va = pixivCollectionLayoutValid(ta);
    final vb = pixivCollectionLayoutValid(tb);
    if (va && vb) {
      final pa = pwMap(pwMap(ta['layout'])['position']);
      final pb = pwMap(pwMap(tb['layout'])['position']);
      final y = (pa['y'] as int).compareTo(pb['y'] as int);
      if (y != 0) return y;
      final x = (pa['x'] as int).compareTo(pb['x'] as int);
      if (x != 0) return x;
    } else if (va != vb) {
      return va ? -1 : 1;
    }
    return (a['ordinal'] as int).compareTo(b['ordinal'] as int);
  });
  final end = offset + 30 < ordered.length ? offset + 30 : ordered.length;
  final header = pixivCollectionSummary(summary, id);
  header['kind'] = 'orderedHeader';
  header.remove('browseOperation');
  header['url'] = 'https://www.pixiv.net/collections/$id';
  header['notice'] = pluginTextFallback('collectionReadingOrder');
  header['noticeKey'] = 'collectionReadingOrder';
  header['spoilersRevealed'] = summary['isSpoiler'] == true;
  if (tiles.isEmpty) {
    header['notice'] = pluginTextFallback('collectionEmpty');
    header['noticeKey'] = 'collectionEmpty';
  }
  return {
    'records': [
      if (offset == 0) header,
      for (final row in ordered.sublist(offset, end))
        pixivCollectionTile(
          row['tile'] as Map,
          row['ordinal'] as int,
          id,
          body,
        ),
    ],
    'cursor': end < ordered.length
        ? {
            'raw': {
              'collectionId': id,
              'offset': end,
              'revision': revision['value'],
            },
          }
        : null,
    if (ordered.any((row) => !pixivCollectionLayoutValid(row['tile'] as Map)))
      'warning': pluginTextFallback('collectionUnknownLayout'),
    if (ordered.any((row) => !pixivCollectionLayoutValid(row['tile'] as Map)))
      'warningKey': 'collectionUnknownLayout',
  };
}
