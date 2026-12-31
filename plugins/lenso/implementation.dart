// Official lenso-ai/reverse-image-search-api@71836e0, ordinary image categories.
Future<dynamic> sourcePlugin(Map request) async {
  if (request['operation'] == 'describe')
    return <String, dynamic>{
      'operations': ['imageSearch'],
      'imageSearch': searchDescription(
        'https://api.lenso.ai',
        '/search',
        encoding: 'jsonBase64',
        paginationMode: 'resubmit',
      ),
      'settings': [
        <String, dynamic>{
          'key': 'apiKey',
          'label': 'API Key',
          'secret': true,
          'group': 'account',
        },
        <String, dynamic>{
          'key': 'category',
          'labelKey': 'category',
          'type': 'select',
          'default': 'duplicates',
          'options': [
            'duplicates',
            'landmarks',
            'similar',
            'related',
          ].map((v) => <String, dynamic>{'value': v, 'labelKey': v}).toList(),
        },
      ],
    };
  if (request['operation'] != 'imageSearch' || !searchHasInput(request))
    return searchError('query');
  final credentials = await hostCall('credentials', <String, dynamic>{});
  final key = credentials is Map ? credentials['apiKey'] : null;
  if (key is! String ||
      key.isEmpty ||
      key.length > 512 ||
      RegExp(r'[\s\x00-\x1f\x7f-\x9f]').hasMatch(key))
    return searchError('auth');
  final config = request['config'];
  final category = config is Map
      ? config['category'] ?? 'duplicates'
      : 'duplicates';
  if (!['duplicates', 'landmarks', 'similar', 'related'].contains(category))
    return searchError('query');
  final cursor = request['parameters']['cursor'];
  final page = cursor is Map ? cursor['page'] : 1;
  if (page is! int || page < 1 || page > 10000) return searchError('query');
  final response = await searchUpload(
    request,
    'https://api.lenso.ai/search',
    field: 'image',
    encoding: 'jsonBase64',
    headers: <String, dynamic>{'Authorization': 'Bearer $key'},
    fields: <String, dynamic>{
      'category': category,
      'page': page,
      'sortType': 'QUALITY_DESCENDING',
    },
  );
  if (response is Map && response['status'] == 400) {
    final body = response['data'];
    final message = body is String
        ? body.trim()
        : body is Map
        ? body['message'] ?? body['error']
        : null;
    return searchError(
      message == 'API access request limit reached.'
          ? 'rate_limited'
          : 'source',
    );
  }
  final error = searchResponseError(response);
  if (error != null) return error;
  final data = response['data'];
  if (data is! Map || data['results'] is! List || data['results'].length > 200)
    return searchError('content');
  final candidates = <Map>[];
  var index = 0;
  for (final result in data['results']) {
    if (result is! Map ||
        result['urlList'] is! List ||
        result['urlList'].isEmpty ||
        result['urlList'].length > 200)
      return searchError('content');
    final score = result['confidenceScore'];
    if (score != null &&
        (score is! num || !score.isFinite || score < 0 || score > 100))
      return searchError('content');
    final date = result['date'];
    final encoded = result['base64Image'];
    var thumbnailAdded = false;
    for (final link in result['urlList']) {
      if (link is! Map || candidates.length >= 200)
        return searchError('content');
      final source = searchUrl(link['sourceUrl']),
          image = searchUrl(link['imageUrl']);
      if (source == null && image == null) return searchError('content');
      final title = link['title'];
      candidates.add(<String, dynamic>{
        'id': ['lenso', page, index++].join('-'),
        'matchKind': '$category',
        if (source != null) 'sourceUrl': source,
        if (source == null) 'kind': 'image',
        if (image != null) 'imageUrl': image,
        if (!thumbnailAdded &&
            encoded is String &&
            encoded.isNotEmpty &&
            encoded.length <= 174764)
          'thumbnail': <String, dynamic>{'base64': encoded},
        if (title is String && title.isNotEmpty && title.length <= 1024)
          'title': title,
        if (date is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date))
          'indexedAt': date,
        if (score != null)
          'score': <String, dynamic>{
            'value': score,
            'label': 'Lenso confidenceScore (0–100)',
          },
      });
      thumbnailAdded = true;
    }
  }
  final available = data['availablePages'];
  return <String, dynamic>{
    'candidates': candidates,
    if (candidates.isNotEmpty &&
        available is int &&
        available > page &&
        page < 10000)
      'cursor': <String, dynamic>{'page': page + 1},
  };
}
