// Official API shape: TinEye/pytineye@0d88c94b, not the free website protocol.
Future<dynamic> sourcePlugin(Map request) async {
  if (request['operation'] == 'describe')
    return <String, dynamic>{
      'operations': ['imageSearch'],
      'imageSearch': searchDescription(
        'https://api.tineye.com',
        '/rest/search/',
        paginationMode: 'resubmit',
      ),
      'settings': [
        <String, dynamic>{
          'key': 'apiKey',
          'label': 'API Key',
          'secret': true,
          'group': 'account',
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
  final cursor = request['parameters']['cursor'];
  final offset = cursor is Map ? cursor['offset'] : 0;
  if (offset is! int || offset < 0 || offset > 1000000)
    return searchError('query');
  final response = await searchUpload(
    request,
    'https://api.tineye.com/rest/search/',
    field: 'image_upload',
    fields: <String, dynamic>{'offset': '$offset', 'limit': '20'},
    headers: <String, dynamic>{'x-api-key': key},
  );
  final error = searchResponseError(response);
  if (error != null) return error;
  final data = response['data'];
  if (data is! Map ||
      data['results'] is! Map ||
      data['results']['matches'] is! List)
    return searchError('content');
  if (data['code'] != null && data['code'] != 200 ||
      data['error'] is List && data['error'].isNotEmpty)
    return searchError('source');
  final matches = data['results']['matches'];
  if (matches.length > 200) return searchError('content');
  final candidates = <Map>[];
  var index = 0;
  for (final match in matches) {
    if (match is! Map ||
        match['backlinks'] is! List ||
        match['backlinks'].length > 200)
      return searchError('content');
    final score = match['score'];
    if (score != null &&
        (score is! num || !score.isFinite || score < 0 || score > 100))
      return searchError('content');
    var linkIndex = 0;
    for (final backlink in match['backlinks']) {
      if (backlink is! Map || candidates.length >= 200)
        return searchError('content');
      final url = searchUrl(backlink['backlink']);
      if (url == null) return searchError('content');
      final imageUrl = searchUrl(backlink['url']);
      final date = backlink['crawl_date'];
      candidates.add(<String, dynamic>{
        'id': 'tineye-$offset-$index-${linkIndex++}',
        'sourceUrl': url,
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (date is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date))
          'indexedAt': date,
        if (score != null)
          'score': <String, dynamic>{
            'value': score,
            'label': 'TinEye score (0–100)',
          },
      });
    }
    if (match['backlinks'].isEmpty) {
      final url = searchUrl(match['image_url']);
      if (url == null || candidates.length >= 200)
        return searchError('content');
      candidates.add(<String, dynamic>{
        'id': 'tineye-$offset-$index-image',
        'kind': 'image',
        'imageUrl': url,
        if (score != null)
          'score': <String, dynamic>{
            'value': score,
            'label': 'TinEye score (0–100)',
          },
      });
    }
    index++;
  }
  final stats = data['stats'];
  final total = stats is Map ? stats['total_results'] : null;
  final nextOffset = offset + matches.length;
  return <String, dynamic>{
    'candidates': candidates,
    if (matches.isNotEmpty &&
        total is int &&
        total >= 0 &&
        total > nextOffset &&
        nextOffset <= 1000000)
      'cursor': <String, dynamic>{'offset': nextOffset},
  };
}
