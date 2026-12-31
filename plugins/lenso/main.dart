// Generated UI catalog: d24577516b3c8a6d04ee6f6ed582fdcf129a380a149d7258e21ed69e578951de
import 'dart:convert';
final _engineMessages = <String,String>{"name":"Lenso","pending":"结构化搜索尚待真实服务及设备验收","query":"搜图输入无效","auth":"请检查服务账号或配置","rate_limited":"已达到服务请求限制","redirect":"已拒绝上传重定向","challenge":"服务要求浏览器验证","blocked":"服务拒绝了请求","network":"服务暂时不可用","content":"无法识别服务响应格式","source":"服务报告错误","model":"识别模型","category":"检索类别","duplicates":"相同图片","landmarks":"地点","similar":"相似图片","related":"相关图片"};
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
