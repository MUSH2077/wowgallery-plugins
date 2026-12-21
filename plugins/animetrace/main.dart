// Generated UI catalog: b8f88940a89e67de6e9177ca3c5e126b8ffd0aee7fc8e1673c8533272ff3d2b0
import 'dart:convert';
final _engineMessages = <String,String>{"name":"AnimeTrace","verified":"服务内识别动漫角色，使用当前默认模型，无需 Key","query":"搜图输入无效","auth":"请检查服务账号或配置","rate_limited":"已达到服务请求限制","redirect":"已拒绝上传重定向","challenge":"服务要求浏览器验证","blocked":"服务拒绝了请求","network":"服务暂时不可用","content":"无法识别服务响应格式","source":"服务报告错误","model":"识别模型（留空使用服务当前默认）"};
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

// Current first-party contract: https://www.animetrace.com/api-docs/ (2026-07-03).
Future<dynamic> animeModels() async {
  final response = await hostCall('http', <String, dynamic>{
    'url': 'https://api.animetrace.com/v1/model/list',
    'responseType': 'json',
    'maxBytes': 32768,
    'redirectPolicy': 'reject',
  });
  final error = searchResponseError(response);
  if (error != null) return error;
  final result = response['data'];
  if (result is! Map) return searchError('content');
  if (result['code'] != 0 ||
      result['data'] is! List ||
      result['data'].length > 64) {
    return searchError('content');
  }
  final models = <Map>[];
  for (final model in result['data']) {
    if (model is! Map ||
        model['enabled'] is! bool ||
        model['id'] is! String ||
        model['id'].isEmpty ||
        model['id'].length > 128 ||
        model['name'] is! String ||
        model['name'].isEmpty ||
        model['name'].length > 256)
      return searchError('content');
    if (model['enabled'] == true) models.add(model);
  }
  return models.isEmpty ? searchError('source') : models;
}

Future<dynamic> sourcePlugin(Map request) async {
  final operation = request['operation'];
  if (operation != 'describe' &&
      (operation != 'imageSearch' || !searchHasInput(request))) {
    return searchError('query');
  }
  if (operation == 'describe') {
    // Declarations and settings remain available without a live service.
    // Search resolves the enabled model list immediately before the one send.
    return <String, dynamic>{
      'operations': ['imageSearch'],
      'imageSearch': <String, dynamic>{
        ...searchDescription('https://api.animetrace.com', '/v1/search'),
        'preflightTargets': [
          <String, dynamic>{'origin': 'https://api.animetrace.com', 'path': '/v1/model/list'},
        ],
      },
      'settings': [
        <String, dynamic>{'key': 'model', 'labelKey': 'model', 'type': 'text'},
      ],
    };
  }
  final models = await animeModels();
  if (models is! List) return models;
  Map selected = models.first;
  for (final model in models) {
    if (model['default'] == true) {
      selected = model;
      break;
    }
  }
  final configured = request['config'] is Map
      ? request['config']['model']
      : null;
  if (configured is String && configured.isNotEmpty) {
    final matching = models.where((item) => item['id'] == configured).toList();
    if (matching.isEmpty) return searchError('auth');
    selected = matching.first;
  }
  final response = await searchUpload(
    request,
    'https://api.animetrace.com/v1/search',
    fields: <String, dynamic>{
      'model': selected['id'],
      'is_multi': '1',
      'ai_detect': '0',
    },
  );
  final error = searchResponseError(response);
  if (error != null) return error;
  final data = response['data'];
  if (data is! Map) return searchError('content');
  if (data['code'] == 17728) return searchError('rate_limited');
  if (![0, 17720, 200].contains(data['code'])) return searchError('source');
  if (data['data'] is! List || data['data'].length > 64)
    return searchError('content');
  final candidates = <Map>[];
  var index = 0;
  for (final detection in data['data']) {
    if (detection is! Map ||
        detection['character'] is! List ||
        detection['box'] is! List ||
        detection['box'].length != 4 ||
        detection['box'].any(
          (value) => value is! num || !value.isFinite || value < 0 || value > 1,
        ) ||
        detection['not_confident'] != null &&
            detection['not_confident'] is! bool) {
      return searchError('content');
    }
    for (final character in detection['character']) {
      if (character is! Map ||
          character['character'] is! String ||
          character['character'].isEmpty ||
          character['character'].length > 256 ||
          character['work'] != null &&
              (character['work'] is! String ||
                  character['work'].length > 1024) ||
          candidates.length >= 200)
        return searchError('content');
      candidates.add(<String, dynamic>{
        'id': 'animetrace-${index++}',
        'kind': 'character',
        'title': character['character'],
        'character': <String, dynamic>{
          'name': character['character'],
          if (character['work'] is String && character['work'].isNotEmpty)
            'work': character['work'],
          'box': detection['box'],
          if (detection['not_confident'] != null)
            'notConfident': detection['not_confident'],
        },
      });
    }
  }
  return <String, dynamic>{'candidates': candidates};
}
