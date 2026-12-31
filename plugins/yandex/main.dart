// Generated UI catalog: 6dc429823f942d1dc9fce3f56515ce553c866b94ca1152916a62d1946d080a66
import 'dart:convert';
final _engineMessages = <String,String>{"name":"Yandex","familyMode":"内容过滤","strict":"严格过滤","moderate":"适度过滤","unfiltered":"不启用服务端内容过滤","pending":"结构化搜索尚待真实服务及设备验收","query":"搜图输入无效","auth":"请检查服务账号或配置","rate_limited":"已达到服务请求限制","redirect":"已拒绝上传重定向","challenge":"服务要求浏览器验证","blocked":"服务拒绝了请求","network":"服务暂时不可用","content":"无法识别服务响应格式","source":"服务报告错误","model":"识别模型"};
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

// Official SearchByImage API. maxPage is deprecated in the current proto:
// cloudapi@71c75c48. Follow the official SDK's ID + explicit page approach.
Future<dynamic> sourcePlugin(Map request) async {
  if (request['operation'] == 'describe')
    return <String, dynamic>{
      'operations': ['imageSearch', 'imageSearchPage'],
      'imageSearch': searchDescription(
        'https://searchapi.api.cloud.yandex.net',
        '/v2/image/search_by_image',
        maxBytes: 2097152,
        encoding: 'jsonBase64',
        paginationMode: 'continuation',
      ),
      'settings': [
        <String, dynamic>{
          'key': 'apiKey',
          'label': 'API Key',
          'secret': true,
          'group': 'account',
        },
        <String, dynamic>{
          'key': 'folderId',
          'label': 'Folder ID',
          'secret': true,
          'group': 'account',
        },
        <String, dynamic>{
          'key': 'familyMode',
          'labelKey': 'familyMode',
          'type': 'select',
          'default': 'FAMILY_MODE_STRICT',
          'options': [
            <String, dynamic>{
              'value': 'FAMILY_MODE_STRICT',
              'labelKey': 'strict',
            },
            <String, dynamic>{
              'value': 'FAMILY_MODE_MODERATE',
              'labelKey': 'moderate',
            },
            <String, dynamic>{
              'value': 'FAMILY_MODE_NONE',
              'labelKey': 'unfiltered',
            },
          ],
        },
      ],
    };
  final pageOperation = request['operation'] == 'imageSearchPage';
  if (!pageOperation &&
      (request['operation'] != 'imageSearch' || !searchHasInput(request))) {
    return searchError('query');
  }
  final credentials = await hostCall('credentials', <String, dynamic>{});
  final key = credentials is Map ? credentials['apiKey'] : null;
  final folder = credentials is Map ? credentials['folderId'] : null;
  if (key is! String ||
      key.isEmpty ||
      key.length > 512 ||
      RegExp(r'[\s\x00-\x1f\x7f-\x9f]').hasMatch(key) ||
      folder is! String ||
      !RegExp(r'^[A-Za-z0-9_-]{1,50}$').hasMatch(folder))
    return searchError('auth');
  final config = request['config'];
  final mode = config is Map
      ? config['familyMode'] ?? 'FAMILY_MODE_STRICT'
      : 'FAMILY_MODE_STRICT';
  if (![
    'FAMILY_MODE_STRICT',
    'FAMILY_MODE_MODERATE',
    'FAMILY_MODE_NONE',
  ].contains(mode))
    return searchError('query');
  final headers = <String, dynamic>{'Authorization': 'Api-Key $key'};
  final fields = <String, dynamic>{
    'folderId': folder,
    'page': '0',
    'familyMode': mode,
  };
  dynamic response;
  if (pageOperation) {
    final p = request['parameters'];
    final cursor = p is Map ? p['cursor'] : null;
    if (cursor is! Map ||
        cursor['id'] is! String ||
        cursor['id'].isEmpty ||
        cursor['id'].length > 1024 ||
        cursor['page'] is! String ||
        cursor['familyMode'] != mode)
      return searchError('query');
    final page = int.tryParse(cursor['page']);
    if (page == null || page < 1 || page > 10000) return searchError('query');
    fields['page'] = '$page';
    fields['id'] = cursor['id'];
    response = await hostCall('http', <String, dynamic>{
      'url': 'https://searchapi.api.cloud.yandex.net/v2/image/search_by_image',
      'method': 'POST',
      'data': fields,
      'headers': headers,
      'redirectPolicy': 'reject',
    });
  } else {
    response = await searchUpload(
      request,
      'https://searchapi.api.cloud.yandex.net/v2/image/search_by_image',
      field: 'data',
      encoding: 'jsonBase64',
      fields: fields,
      headers: headers,
    );
  }
  final error = searchResponseError(response);
  if (error != null) return error;
  final data = response['data'];
  if (data is! Map || data['images'] is! List || data['images'].length > 200)
    return searchError('content');
  final candidates = <Map>[];
  var index = 0;
  for (final hit in data['images']) {
    if (hit is! Map) return searchError('content');
    final url = searchUrl(hit['pageUrl']);
    final image = searchUrl(hit['url']);
    if (url == null && image == null) return searchError('content');
    final title = hit['pageTitle'];
    candidates.add(<String, dynamic>{
      'id': 'yandex-${fields['page']}-${index++}',
      if (url != null) 'sourceUrl': url,
      if (url == null) 'kind': 'image',
      if (image != null) 'imageUrl': image,
      if (title is String && title.isNotEmpty && title.length <= 1024)
        'title': title,
    });
  }
  final id = data['id'];
  final page = int.tryParse('${fields['page']}');
  return <String, dynamic>{
    'candidates': candidates,
    if (candidates.isNotEmpty &&
        id is String &&
        id.isNotEmpty &&
        id.length <= 1024 &&
        page != null &&
        page < 10000)
      'cursor': <String, dynamic>{
        'id': id,
        'page': '${page + 1}',
        'familyMode': mode,
      },
  };
}
