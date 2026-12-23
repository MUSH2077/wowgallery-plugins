// First-party contract: soruly/trace.moe-api@1b64f4b8.
// The current multipart field is image; cutBorders defaults to the original.
Future<dynamic> sourcePlugin(Map request) async {
  if (request['operation'] == 'describe')
    return <String, dynamic>{
      'operations': ['imageSearch'],
      'imageSearch': searchDescription('https://api.trace.moe', '/search'),
      'settings': [
        <String, dynamic>{
          'key': 'apiKey',
          'label': 'API Key',
          'secret': true,
          'group': 'account',
        },
        <String, dynamic>{
          'key': 'cutBorders',
          'labelKey': 'cutBorders',
          'hintKey': 'cutBordersHint',
          'type': 'select',
          'default': '0',
          'options': [
            <String, dynamic>{'value': '0', 'labelKey': 'originalOnly'},
            <String, dynamic>{'value': '1', 'labelKey': 'croppedOnly'},
            <String, dynamic>{'value': '2', 'labelKey': 'both'},
          ],
        },
      ],
    };
  if (request['operation'] != 'imageSearch' || !searchHasInput(request))
    return searchError('query');
  final config = request['config'];
  final mode = '${config is Map ? config['cutBorders'] ?? 0 : 0}';
  if (!['0', '1', '2'].contains(mode)) return searchError('query');
  final credentials = await hostCall('credentials', <String, dynamic>{});
  final key = credentials is Map ? credentials['apiKey'] : null;
  final headers = <String, dynamic>{};
  if (key != null && key != '') {
    if (key is! String ||
        key.length > 512 ||
        key.trim() != key ||
        RegExp(r'[\x00-\x20\x7f]').hasMatch(key))
      return searchError('auth');
    headers['x-trace-key'] = key;
  }
  final response = await searchUpload(
    request,
    'https://api.trace.moe/search?anilistInfo=true&cutBorders=$mode',
    field: 'image',
    headers: headers,
  );
  if (response is Map && response['status'] == 402)
    return searchError('rate_limited');
  final error = searchResponseError(response);
  if (error != null) return error;
  final data = response['data'];
  if (data is! Map || data['result'] is! List || data['result'].length > 200)
    return searchError('content');
  if (data['error'] != null && data['error'] != '')
    return searchError('source');
  final candidates = <Map>[];
  var index = 0;
  for (final hit in data['result']) {
    if (hit is! Map) return searchError('content');
    final anilist = hit['anilist'];
    final id = anilist is Map ? anilist['id'] : anilist;
    final start = hit['from'], end = hit['to'], score = hit['similarity'];
    if (start is! num ||
        !start.isFinite ||
        start < 0 ||
        end is! num ||
        !end.isFinite ||
        end < start ||
        end > 86400 ||
        score != null &&
            (score is! num || !score.isFinite || score < 0 || score > 1)) {
      return searchError('content');
    }
    String? title;
    final titles = anilist is Map ? anilist['title'] : null;
    if (titles is Map) {
      for (final key in ['english', 'romaji', 'native']) {
        if (title == null && titles[key] is String && titles[key].isNotEmpty) {
          title = titles[key];
        }
      }
    }
    if (title == null &&
        hit['filename'] is String &&
        hit['filename'].isNotEmpty)
      title = hit['filename'];
    final thumbnail = searchUrl(hit['image']);
    final episode = hit['episode'];
    final episodeStart = hit['episode_start'], episodeEnd = hit['episode_end'];
    if ((episodeStart == null) != (episodeEnd == null) ||
        episodeStart != null &&
            (episodeStart is! int ||
                episodeStart < 1 ||
                episodeEnd is! int ||
                episodeEnd < episodeStart))
      return searchError('content');
    candidates.add(<String, dynamic>{
      'id': 'tracemoe-${index++}',
      'kind': 'scene',
      if (id is int && id > 0) 'sourceUrl': 'https://anilist.co/anime/$id',
      if (title != null && title.length <= 1024) 'title': title,
      'scene': <String, dynamic>{
        if (episode is int || episode is String && episode.isNotEmpty)
          'episode': '$episode',
        if (episodeStart != null) 'episodeStart': episodeStart,
        if (episodeEnd != null) 'episodeEnd': episodeEnd,
        'fromSeconds': start,
        'toSeconds': end,
      },
      if (score != null)
        'score': <String, dynamic>{
          'value': score,
          // The service warns that scores below 90% are likely incorrect.
          // Preserve the result and its raw score for the user's comparison.
          'label': score < 0.9
              ? 'trace.moe · 低相似度 / Low similarity (0–1)'
              : 'trace.moe similarity (0–1)',
        },
      if (thumbnail != null &&
          [
            'media.trace.moe',
            'api.trace.moe',
          ].contains(Uri.parse(thumbnail).host))
        'thumbnail': <String, dynamic>{'url': thumbnail},
    });
  }
  return <String, dynamic>{'candidates': candidates};
}
