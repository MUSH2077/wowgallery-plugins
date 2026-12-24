// Protocol reference: kitUIN/PicImageSearch@784713e (MIT).
// API-key-in-form compatibility remains a separate real-service gate.
Map snError(String code) {
  return <String, dynamic>{
    '_error': engineText(code),
    'messageKey': code,
    'code': code,
  };
}

String? snUrl(dynamic raw) {
  if (raw is! String || raw.isEmpty || raw.length > 4096) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.hasFragment ||
      uri.userInfo.isNotEmpty ||
      !['https', 'http'].contains(uri.scheme))
    return null;
  return uri.toString();
}

Future<dynamic> snAnonymous(String body) async {
  if (utf8.encode(body).length > 1048576) return snError('content');
  final parsed = await hostCall('html', <String, dynamic>{
    'html': body,
    'groups': [
      <String, dynamic>{
        'key': 'meta',
        'selector': 'html',
        'fields': [
          <String, dynamic>{'key': 'title', 'selector': 'title'},
          <String, dynamic>{'key': 'text', 'selector': 'body'},
        ],
      },
      <String, dynamic>{
        'key': 'hits',
        'selector': '.resulttable',
        'requireComplete': true,
        'fields': [
          <String, dynamic>{
            'key': 'score',
            'selector': '.resultsimilarityinfo',
          },
          <String, dynamic>{'key': 'title', 'selector': '.resulttitle'},
          <String, dynamic>{
            'key': 'thumb',
            'selector': '.resultimage img',
            'attribute': 'src',
          },
          <String, dynamic>{
            'key': 'urls',
            'selector': '.resultcontentcolumn a',
            'attribute': 'href',
            'all': true,
          },
          <String, dynamic>{
            'key': 'labels',
            'selector': '.resultcontentcolumn a',
            'previousLabel': true,
            'all': true,
          },
          <String, dynamic>{
            'key': 'names',
            'selector': '.resultcontentcolumn a',
            'all': true,
          },
          <String, dynamic>{
            'key': 'other',
            'selector': '.resultmiscinfo a',
            'attribute': 'href',
            'all': true,
          },
        ],
      },
    ],
  });
  if (parsed is! Map ||
      parsed['meta'] is! List ||
      parsed['meta'].isEmpty ||
      parsed['hits'] is! List)
    return snError('content');
  final title = (parsed['meta'].first['title'] ?? '').toString().toLowerCase();
  final text = (parsed['meta'].first['text'] ?? '').toString().toLowerCase();
  if (title.contains('just a moment') ||
      text.contains('verify you are human') ||
      text.contains('complete the captcha'))
    return snError('challenge');
  if (text.contains('limit exceeded') || text.contains('too many requests'))
    return snError('rate_limited');
  if (parsed['hits'].isEmpty) return snError('content');
  final candidates = <Map>[];
  var index = 0;
  for (final hit in parsed['hits']) {
    if (hit is! Map ||
        hit['urls'] is! List ||
        hit['labels'] is! List ||
        hit['names'] is! List ||
        hit['other'] is! List ||
        hit['urls'].length != hit['labels'].length ||
        hit['urls'].length != hit['names'].length)
      return snError('content');
    final raw = (hit['score'] ?? '').toString().trim();
    if (!RegExp(r'^\d+(?:\.\d+)?%$').hasMatch(raw)) return snError('content');
    final score = num.tryParse(raw.substring(0, raw.length - 1));
    if (score == null || !score.isFinite || score < 0 || score > 100)
      return snError('content');
    final urls = <String>[];
    String? creator;
    for (var i = 0; i < hit['urls'].length; i++) {
      final label = hit['labels'][i].toString().trim().toLowerCase();
      if (RegExp(r'^(?:author|member|creator|artist|user)\b').hasMatch(label)) {
        final name = hit['names'][i];
        if (name is String && name.isNotEmpty && name.length <= 256)
          creator = name;
        continue;
      }
      final url = snUrl(hit['urls'][i]);
      if (url == null) return snError('content');
      if (Uri.parse(url).origin != 'https://saucenao.com' &&
          !urls.contains(url))
        urls.add(url);
    }
    for (final raw in hit['other']) {
      final url = snUrl(raw);
      if (url == null) return snError('content');
      if (Uri.parse(url).origin != 'https://saucenao.com' &&
          !urls.contains(url))
        urls.add(url);
    }
    // A scored result can have no anchors. Only skip that exact shape.
    // Rows containing unusable links still fail the response.
    if (hit['urls'].isEmpty && hit['other'].isEmpty) continue;
    if (urls.isEmpty) return snError('content');
    final title = hit['title'], thumb = snUrl(hit['thumb']);
    for (final url in urls) {
      if (candidates.length >= 200) return snError('content');
      candidates.add(<String, dynamic>{
        'id': ['saucenao-web', index++].join('-'),
        'sourceUrl': url,
        'matchKind': 'anonymous-web',
        if (title is String && title.isNotEmpty && title.length <= 1024)
          'title': title,
        if (creator != null) 'creator': creator,
        'score': <String, dynamic>{
          'value': score,
          'label': 'SauceNAO similarity (%)',
        },
        if (thumb != null && Uri.parse(thumb).origin == 'https://saucenao.com')
          'thumbnail': <String, dynamic>{'url': thumb},
      });
    }
  }
  if (candidates.isEmpty) return snError('content');
  return <String, dynamic>{'candidates': candidates};
}

Future<dynamic> sourcePlugin(Map request) async {
  if (request['operation'] == 'describe')
    return <String, dynamic>{
      'operations': ['imageSearch'],
      'settings': [
        {
          'key': 'mode',
          'labelKey': 'mode',
          'type': 'select',
          'default': 'auto',
          'options': [
            {'value': 'auto', 'labelKey': 'automatic'},
            {'value': 'anonymous', 'labelKey': 'anonymous'},
            {'value': 'api', 'labelKey': 'api'},
          ],
        },
        {
          'key': 'apiKey',
          'label': 'API Key',
          'group': 'account',
          'secret': true,
        },
      ],
      'imageSearch': {
        'acceptedMimeTypes': ['image/jpeg', 'image/png'],
        'maxBytes': 8000000,
        'maxWidth': 8192,
        'maxHeight': 8192,
        'minIntervalMs': 1000,
        'uploadTargets': [
          {'origin': 'https://saucenao.com', 'path': '/search.php'},
        ],
      },
    };
  final p = request['parameters'];
  if (request['operation'] != 'imageSearch' ||
      p is! Map ||
      p.length != 2 ||
      p['inputHandle'] is! String ||
      p['inputHandle'].isEmpty ||
      p['inputHandle'].length > 256 ||
      p['attemptId'] is! String ||
      p['attemptId'].isEmpty ||
      p['attemptId'].length > 256)
    return snError('query');
  final credentials = await hostCall('credentials', <String, dynamic>{});
  final key = credentials is Map ? credentials['apiKey'] : null;
  final config = request['config'];
  final mode = config is Map ? config['mode'] ?? 'auto' : 'auto';
  if (!['auto', 'anonymous', 'api'].contains(mode)) return snError('query');
  // A malformed stored credential must never cause an automatic web upload.
  if (mode == 'anonymous' || mode == 'auto' && (key == null || key == '')) {
    final response = await searchUpload(
      request,
      'https://saucenao.com/search.php',
      fields: <String, dynamic>{'hide': '3'},
      responseType: 'text',
    );
    final error = searchResponseError(response);
    if (error != null) return error;
    final data = response['data'];
    return data is String ? snAnonymous(data) : snError('content');
  }
  if (key is! String ||
      key.isEmpty ||
      key.length > 512 ||
      key.trim() != key ||
      RegExp(r'[\x00-\x20\x7f]').hasMatch(key))
    return snError('auth');
  final response = await hostCall('imageUpload', <String, dynamic>{
    'inputHandle': p['inputHandle'],
    'attemptId': p['attemptId'],
    'url': 'https://saucenao.com/search.php',
    'fileField': 'file',
    'fields': {'output_type': '2', 'numres': '16', 'api_key': key, 'hide': '3'},
    'responseType': 'json',
  });
  if (response is! Map) return snError('content');
  final status = response['status'];
  if (status == 429) {
    final headers = response['headers'];
    final seconds = headers is Map
        ? int.tryParse('${headers['retry-after'] ?? ''}'.trim())
        : null;
    if (seconds != null && seconds > 0 && seconds <= 604800)
      return <String, dynamic>{
        'candidates': [],
        'retryAfterMs': seconds * 1000,
      };
    return snError('rate_limited');
  }
  if (status == 401) return snError('auth');
  if (status == 403) return snError('blocked');
  if (status is int && status >= 300 && status < 400)
    return snError('redirect');
  if (status != 200) return snError('network');
  final data = response['data'];
  if (data is! Map ||
      data['header'] is! Map ||
      data['header']['status'] is! int ||
      data['results'] is! List)
    return snError('content');
  if (data['header']['status'] != 0) return snError('source');
  if (data['results'].length > 200) return snError('content');
  final candidates = <Map<String, dynamic>>[];
  var index = 0;
  for (final hit in data['results']) {
    if (hit is! Map || hit['header'] is! Map || hit['data'] is! Map)
      return snError('content');
    final header = hit['header'], detail = hit['data'];
    final links = detail['ext_urls'];
    // Some SauceNAO database indices return a scored JSON row without ext_urls.
    // Skip only absent/empty ext_urls; reject non-list or malformed link items.
    if (links == null) {
      index++;
      continue;
    }
    if (links is! List || links.length > 200) return snError('content');
    if (links.isEmpty) {
      index++;
      continue;
    }
    final rawScore = header['similarity'];
    final score = rawScore == null ? null : num.tryParse('$rawScore');
    if (rawScore != null &&
        (score == null || !score.isFinite || score < 0 || score > 100))
      return snError('content');
    final title = detail['title'];
    final rawCreator =
        detail['creator'] ?? detail['member_name'] ?? detail['author'];
    final creator = rawCreator is List && rawCreator.every((v) => v is String)
        ? rawCreator.join(', ')
        : rawCreator;
    if (title != null &&
            (title is! String || title.isEmpty || title.length > 1024) ||
        creator != null &&
            (creator is! String || creator.isEmpty || creator.length > 256))
      return snError('content');
    final thumb = snUrl(header['thumbnail']);
    final usableThumb =
        thumb != null && Uri.parse(thumb).origin == 'https://saucenao.com';
    final seen = <String>[];
    for (final raw in links) {
      final url = snUrl(raw);
      if (url == null) return snError('content');
      if (seen.contains(url)) continue;
      seen.add(url);
      if (candidates.length >= 200) return snError('content');
      candidates.add(<String, dynamic>{
        'id': 'saucenao-$index-${seen.length}',
        'sourceUrl': url,
        if (title != null) 'title': title,
        if (creator != null) 'creator': creator,
        if (score != null)
          'score': {'value': score, 'label': 'SauceNAO similarity (%)'},
        if (usableThumb) 'thumbnail': {'url': thumb},
      });
    }
    index++;
  }
  return <String, dynamic>{'candidates': candidates};
}
