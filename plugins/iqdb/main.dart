// Generated UI catalog: 920ec77807cfa89ae9244c35149e8e0cecaa8cca7b546973b2edacb80987c23f
import 'dart:convert';
final _engineMessages = <String,String>{"name":"IQDB","pending":"作品寻源尚待客户端真实请求与设备验收","query":"搜图输入无效","auth":"请配置搜图服务 API Key","rate_limited":"已达到服务请求限制","redirect":"已拒绝上传重定向","challenge":"服务要求浏览器验证","blocked":"服务拒绝了请求","network":"服务暂时不可用","content":"无法识别服务响应格式","source":"服务报告错误"};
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

// Protocol/selector reference: kitUIN/PicImageSearch@784713e (MIT).
// No Python client, browser cookies, redirects or automatic retries are used.
Map iqError(String code) {
  return <String, dynamic>{
    '_error': engineText(code),
    'messageKey': code,
    'code': code,
  };
}

String? iqUrl(dynamic raw, bool thumbnail) {
  if (raw is! String || raw.isEmpty || raw.length > 4096) return null;
  final relative = Uri.tryParse(raw);
  if (relative == null) return null;
  final uri = Uri.parse('https://iqdb.org/').resolveUri(relative);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      !['https', 'http'].contains(uri.scheme) ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      (thumbnail && uri.origin != 'https://iqdb.org'))
    return null;
  return uri.toString();
}

Map? iqHttpError(Map response) {
  final status = response['status'];
  if (status == 429) {
    final headers = response['headers'];
    final seconds = headers is Map
        ? int.tryParse('${headers['retry-after'] ?? ''}'.trim())
        : null;
    if (seconds != null && seconds > 0 && seconds <= 604800) {
      return <String, dynamic>{
        'candidates': [],
        'retryAfterMs': seconds * 1000,
      };
    }
    return iqError('rate_limited');
  }
  if (status == 401) return iqError('auth');
  if (status == 403) return iqError('blocked');
  if (status is int && status >= 300 && status < 400)
    return iqError('redirect');
  return status == 200 ? null : iqError('network');
}

Future<dynamic> sourcePlugin(Map request) async {
  if (request['operation'] == 'describe')
    return <String, dynamic>{
      'operations': ['imageSearch'],
      'imageSearch': <String, dynamic>{
        'acceptedMimeTypes': ['image/jpeg', 'image/png'],
        'maxBytes': 8000000, 'maxWidth': 7500, 'maxHeight': 7500,
        // Conservative client spacing, not an assertion about service quotas.
        'minIntervalMs': 1000,
        'uploadTargets': [
          <String, dynamic>{'origin': 'https://iqdb.org', 'path': '/'},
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
    return iqError('query');
  final response = await hostCall('imageUpload', <String, dynamic>{
    'inputHandle': p['inputHandle'],
    'attemptId': p['attemptId'],
    'url': 'https://iqdb.org/',
    'fileField': 'file',
    'responseType': 'text',
  });
  if (response is! Map) return iqError('content');
  final failure = iqHttpError(response);
  if (failure != null) return failure;
  final body = response['data'];
  if (body is! String || utf8.encode(body).length > 1024 * 1024)
    return iqError('content');
  final fields = <Map<String, dynamic>>[
    <String, dynamic>{'key': 'kind', 'selector': 'th'},
    <String, dynamic>{'key': 'url', 'selector': 'td > a', 'attribute': 'href'},
    <String, dynamic>{'key': 'thumb', 'selector': 'td > a > img', 'attribute': 'src'},
    <String, dynamic>{'key': 'score', 'selector': 'tr:last-child td'},
    // Use element siblings: html 0.15.7 nth-child counts text nodes.
    for (final row in [2, 3])
      for (var i = 1; i <= 4; i++)
        <String, dynamic>{
          'key': 'other$row-$i',
          'selector':
              'tr:first-child${List.filled(row - 1, ' + tr').join()} td > ${List.filled(i, 'a').join(' ~ ')}',
          'attribute': 'href',
        },
  ];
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
        'key': 'pages',
        'selector': '#pages',
        'fields': [
          <String, dynamic>{'key': 'text'},
        ],
      },
      <String, dynamic>{
        'key': 'primary',
        'selector': '#pages > div + div > table',
        'fields': fields,
      },
      <String, dynamic>{
        'key': 'more',
        'selector': '#more1 > div.pages > div > table',
        'fields': fields,
      },
    ],
  });
  if (parsed is! Map || parsed['pages'] is! List) return iqError('content');
  if (parsed['pages'].isEmpty) {
    final meta = '${parsed['meta']}'.toLowerCase();
    if (meta.contains("can't read query result")) return iqError('source');
    return iqError(
      RegExp('captcha|verify you|just a moment|bot.check|access denied')
              .hasMatch(meta)
          ? 'challenge'
          : 'content',
    );
  }
  if (parsed['primary'] is! List || parsed['more'] is! List)
    return iqError('content');
  // At 64 the DOM bridge may already have truncated; fail instead of losing evidence.
  if (parsed['primary'].length >= 64 || parsed['more'].length >= 64)
    return iqError('content');
  final candidates = <Map<String, dynamic>>[];
  var explicitEmpty = false;
  var primaryCount = 0;
  for (final group in ['primary', 'more']) {
    for (final row in parsed[group]) {
      if (row is! Map) return iqError('content');
      final kind = '${row['kind'] ?? ''}'.trim();
      if (kind == 'No relevant matches') {
        explicitEmpty = true;
        continue;
      }
      final scoreText = '${row['score'] ?? ''}'.trim();
      final match = RegExp(r'^(\d+(?:\.\d+)?)% similarity$')
          .firstMatch(scoreText);
      final score = match == null ? null : num.tryParse(match.group(1)!);
      final url = iqUrl(row['url'], false);
      final thumb = iqUrl(row['thumb'], true);
      final sourceRow = kind.isEmpty ? 2 : 3;
      if (url == null ||
          thumb == null ||
          score == null ||
          !score.isFinite ||
          score < 0 ||
          score > 100 ||
          kind.length > 80 ||
          row['other$sourceRow-4'] != null)
        return iqError('content');
      final urls = <String>[url];
      for (var i = 1; i <= 3; i++) {
        if (row['other$sourceRow-$i'] == null) continue;
        final other = iqUrl(row['other$sourceRow-$i'], false);
        if (other == null) return iqError('content');
        if (!urls.contains(other)) urls.add(other);
      }
      for (final source in urls) {
        if (candidates.length >= 200) return iqError('content');
        candidates.add(<String, dynamic>{
          'id': 'iqdb-${candidates.length}',
          'sourceUrl': source,
          'score': <String, dynamic>{
            'value': score,
            'label': 'IQDB similarity (%) · ${kind.isEmpty ? group : kind}',
          },
          'thumbnail': <String, dynamic>{'url': thumb},
        });
        if (group == 'primary') primaryCount++;
      }
    }
  }
  if (explicitEmpty && primaryCount != 0 ||
      !explicitEmpty && candidates.isEmpty)
    return iqError('content');
  return <String, dynamic>{'candidates': candidates};
}
