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
          {'origin': 'https://api.animetrace.com', 'path': '/v1/model/list'},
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
