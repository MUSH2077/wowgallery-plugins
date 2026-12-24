// Generated UI catalog: 2369de15221d106e7d7f28b46ce80bdc7cb336eb036687c199678aa9c4fc939e
import 'dart:convert';
final _engineMessages = <String,String>{"name":"trace.moe","cutBorders":"黑边处理","cutBordersHint":"有黑边时，建议先手动裁剪。双查询可能消耗两次额度，低于 0.9 的结果容易误判。","originalOnly":"只搜索原图","croppedOnly":"只搜索裁边图","both":"搜索原图和裁边图","verified":"匿名双裁边模式与可选个人 API Key 均已通过实网验收","query":"搜图输入无效","auth":"请检查服务账号或配置","rate_limited":"已达到服务请求限制","redirect":"已拒绝上传重定向","challenge":"服务要求浏览器验证","blocked":"服务拒绝了请求","network":"服务暂时不可用","content":"无法识别服务响应格式","source":"服务报告错误","model":"识别模型"};
String engineText(String key) => _engineMessages[key] ?? _engineMessages['content']!;
// Protocol helpers compiled into each independently signed service.
// No engine list, source identity, pixels or file path is passed to scripts.
Map searchError(String code) => <String, dynamic>{
  '_error': engineText(code),
  'messageKey': code,
  'code': code,
};

String? searchUrl(dynamic raw) {
  if (raw is! String || raw.isEmpty || raw.length > 4096) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      !['http', 'https'].contains(uri.scheme))
    return null;
  return uri.toString();
}

Map? searchResponseError(dynamic response) {
  if (response is! Map) return searchError('content');
  final status = response['status'];
  if (status == 200) return null;
  if (status == 401 || status == 402) return searchError('auth');
  if (status == 429) return searchError('rate_limited');
  if (status == 403) return searchError('blocked');
  if (status is int && status >= 300 && status < 400)
    return searchError('redirect');
  return searchError('network');
}

Future<dynamic> searchJsonGet(String url) async {
  final response = await hostCall('http', <String, dynamic>{
    'url': url,
    'responseType': 'text',
    'maxBytes': 32768,
    'redirectPolicy': 'reject',
  });
  final error = searchResponseError(response);
  if (error != null) return error;
  final body = response['data'];
  if (body is! String) return searchError('content');
  try {
    return jsonDecode(body);
  } catch (_) {
    return searchError('content');
  }
}

Map searchDescription(
  String origin,
  String path, {
  int maxBytes = 8000000,
  int maxDimension = 4096,
  String encoding = 'multipart',
  String paginationMode = 'none',
}) => <String, dynamic>{
  'acceptedMimeTypes': ['image/jpeg', 'image/png'],
  'maxBytes': maxBytes,
  'maxWidth': maxDimension,
  'maxHeight': maxDimension,
  'minIntervalMs': 1000,
  'uploadModes': [encoding],
  'paginationMode': paginationMode,
  'uploadTargets': [
    <String, dynamic>{'origin': origin, 'path': path},
  ],
};

bool searchHasInput(Map request) {
  final p = request['parameters'];
  return p is Map &&
      p['inputHandle'] is String &&
      p['attemptId'] is String &&
      p['inputHandle'].isNotEmpty &&
      p['attemptId'].isNotEmpty &&
      p['inputHandle'].length <= 256 &&
      p['attemptId'].length <= 256;
}

Future<dynamic> searchUpload(
  Map request,
  String url, {
  String field = 'file',
  String encoding = 'multipart',
  Map fields = const {},
  Map headers = const {},
  String responseType = 'json',
}) => hostCall('imageUpload', <String, dynamic>{
  'inputHandle': request['parameters']['inputHandle'],
  'attemptId': request['parameters']['attemptId'],
  'url': url,
  'fileField': field,
  'encoding': encoding,
  'fields': fields,
  'headers': headers,
  'responseType': responseType,
});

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
