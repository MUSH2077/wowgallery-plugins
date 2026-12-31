// Generated UI catalog: a110ec0f7de69aee63058ac993f9fb7e1c7c1a94c288dd11dc9326edeffadaeb
import 'dart:convert';
final _engineMessages = <String,String>{"name":"TinEye","pending":"结构化搜索尚待真实服务及设备验收","query":"搜图输入无效","auth":"请检查服务账号或配置","rate_limited":"已达到服务请求限制","redirect":"已拒绝上传重定向","challenge":"服务要求浏览器验证","blocked":"服务拒绝了请求","network":"服务暂时不可用","content":"无法识别服务响应格式","source":"服务报告错误","model":"识别模型"};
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
