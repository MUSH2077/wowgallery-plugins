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
