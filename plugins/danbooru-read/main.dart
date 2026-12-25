// Generated UI catalog: 886a9967b3bef6cfdd25f7c6e369b9bcf325c1851120c66eb65f37fdc687dcd8
import 'dart:convert';
final _pluginMessageKeys = <String,String>{"Danbooru Read":"name","General · Adults only":"home","Source filters":"browseQueryGroup","Loaded items":"browseLoadedGroup","Work not found":"missing","This source is read-only":"unsupported","Works":"works","One tag, General-rated images only. Age 18+ required.":"scope","Invalid tag, page or work":"query","Work unavailable":"not_found","Please try again later":"rate_limited","Request declined":"blocked","Service unavailable":"network","Invalid response":"content"};
final _pluginMessageTemplates = <String,String>{"name":"Danbooru Read","home":"General · Adults only","browseQueryGroup":"Source filters","browseLoadedGroup":"Loaded items","missing":"Work not found","unsupported":"This source is read-only","works":"Works","scope":"One tag, General-rated images only. Age 18+ required.","query":"Invalid tag, page or work","not_found":"Work unavailable","rate_limited":"Please try again later","blocked":"Request declined","network":"Service unavailable","content":"Invalid response"};
// Tables are generated from this plugin's authored catalog, never a shared lexicon.
String? pluginTextKey(String value) => _pluginMessageKeys[value];

String pluginTextFallback(String key, [Map<String, dynamic> args = const {}]) {
  final template = _pluginMessageTemplates[key] ?? key;
  return template.replaceAllMapped(
    RegExp(r'\{([a-zA-Z]\w*)\}'),
    (match) => '${args[match[1]] ?? match[0]}',
  );
}

// A separate anonymous source. Neither configuration nor saved credentials
// participate in a request. Do not inherit the account adapter's handlers.
Map failure(String code) => <String, dynamic>{
  '_error': 'Danbooru: request unavailable',
  'messageKey': code,
  'code': code,
};

bool tag(dynamic value) =>
    value is String &&
    RegExp(r'^[a-z0-9_][a-z0-9_().-]{0,99}$').hasMatch(value);

bool number(dynamic value) =>
    (value is int || value is String) &&
    RegExp(r'^[1-9][0-9]{0,11}$').hasMatch('$value');

String? picture(dynamic raw) {
  // Only server-generated JPEG preview/sample paths. Never follow the
  // user-supplied source URL or propagate query strings or custom headers.
  if (raw is! String || raw.length > 240) return null;
  if (!RegExp(
    r'^https://cdn\.donmai\.us/(180x180|360x360|720x720|sample|original)/[0-9a-f]{2}/[0-9a-f]{2}/(sample-)?[0-9a-f]{32}\.jpg$',
  ).hasMatch(raw))
    return null;
  return raw;
}

Map? post(dynamic row) {
  if (row is! Map ||
      !number(row['id']) ||
      row['rating'] != 'g' ||
      row['is_deleted'] != false ||
      row['is_banned'] != false ||
      row['is_flagged'] != false ||
      row['is_pending'] != false ||
      !['jpg', 'png'].contains(row['file_ext']))
    return null;
  final preview = picture(row['preview_file_url']);
  if (preview == null) return null;
  final medium = picture(row['large_file_url']) ?? preview;
  final id = '${row['id']}';
  final artists = row['tag_string_artist'];
  final artist = artists is String ? artists.split(' ').first : '';
  final tags = row['tag_string'];
  return <String, dynamic>{
    'id': id,
    'title': 'Danbooru #$id',
    'rating': 'g',
    'pageUrl': 'https://safebooru.donmai.us/posts/$id',
    if (tag(artist)) 'creator': <String, dynamic>{'id': artist, 'name': artist},
    'tags': [
      if (tags is String && tags.length <= 8192)
        for (final word in tags.split(' ').take(60))
          if (tag(word)) <String, dynamic>{'name': word},
    ],
    'assets': [
      <String, dynamic>{
        'id': id,
        'kind': 'image',
        'previewUrl': preview,
        'mediumUrl': medium,
        'mimeType': 'image/jpeg',
        'thumbnailResource': <String, dynamic>{
          'kind': 'http',
          'locator': preview,
          'mimeType': 'image/jpeg',
        },
      },
    ],
  };
}

Future<dynamic> _sourcePlugin(Map request) async {
  final op = request['operation'];
  if (op == 'describe') {
    return <String, dynamic>{
      'operations': [
        'browse',
        'search',
        'searchSuggestions',
        'getWork',
        'creator',
        'creatorWorks',
        'resolveMedia',
      ],
      'entries': [
        <String, dynamic>{
          'id': 'home',
          'label': 'General · 18+',
          'labelKey': 'home',
          'layoutPreset': 'editorial_masonry',
          'layoutConfig': <String, dynamic>{'columns': 2},
        },
      ],
      'presentation': <String, dynamic>{
        'chrome': <String, dynamic>{
          'headerStyle': 'compact',
          'floatingNav': true,
          'searchBarStyle': 'pill',
          'browseTabsStyle': 'swipeableTabs',
        },
        'workDetail': <String, dynamic>{'preset': 'standard'},
        'actionPolicy': <String, dynamic>{
          'primaryOrder': ['host-star', 'download', 'share', 'host-import'],
        },
      },
      'browseSpecs': [
        for (final action in ['browse', 'search', 'creatorWorks'])
          <String, dynamic>{'operation': action, 'emptyPageLimit': 3},
      ],
      'search': <String, dynamic>{
        'defaultEntry': 'home',
        'suggestions': true,
        'targets': [
          <String, dynamic>{'id': 'works', 'label': 'Works', 'labelKey': 'works'},
        ],
        'scope': 'One tag. General-rated images only. Adults only.',
        'scopeKey': 'scope',
        'inputs': [
          <String, dynamic>{'type': 'work', 'kind': 'numeric'},
        ],
      },
    };
  }
  final p = request['parameters'];
  if (![
    'browse',
    'search',
    'searchSuggestions',
    'getWork',
    'creator',
    'creatorWorks',
    'resolveMedia',
  ].contains(op))
    return failure('unsupported');
  if (p is! Map) return failure('query');
  final id = op == 'resolveMedia' ? p['workId'] : p['id'];
  final detail = op == 'getWork' || op == 'resolveMedia';
  final hints = op == 'searchSuggestions';
  final author = op == 'creator' || op == 'creatorWorks';
  final input = author ? id : p['query'] ?? '';
  if (detail && !number(id)) return failure('query');
  if ((author || hints || op == 'search') && !tag(input))
    return failure('query');
  if (op == 'browse' && (input != '' || (p['entry'] ?? 'home') != 'home'))
    return failure('query');
  if (op == 'creator')
    return <String, dynamic>{
      'id': id,
      'name': id,
      'profileUrl': 'https://safebooru.donmai.us/posts?tags=$id',
    };
  if (op == 'resolveMedia' &&
      ((p['assetId'] ?? p['id']) != '$id' ||
          ![
            'preview',
            'thumbnail',
            'small',
            'medium',
            'large',
            'original',
          ].contains(p['quality'])))
    return failure('unsupported');
  final c = p['cursor'];
  if (c != null && (c is! Map || c['raw'] is! Map)) return failure('query');
  final cursor = c == null ? null : c['raw'];
  if (cursor != null &&
      (detail ||
          hints ||
          cursor is! Map ||
          cursor['action'] != op ||
          cursor['tag'] != input ||
          !number(cursor['before'])))
    return failure('query');
  final path = hints
      ? '/autocomplete.json'
      : detail
      ? '/posts/$id.json'
      : '/posts.json';
  final fields =
      'id,rating,is_deleted,is_banned,is_flagged,is_pending,file_ext,tag_string_artist,tag_string,preview_file_url,large_file_url';
  final query = hints
      ? <String, dynamic>{'search[type]': 'tag_query', 'search[query]': input, 'limit': 10}
      : <String, dynamic>{
          'only': fields,
          if (!detail) 'tags': input == '' ? 'rating:g' : 'rating:g $input',
          if (!detail) 'limit': 20,
          if (cursor != null) 'page': 'b${cursor['before']}',
        };
  final response = await hostCall('http', <String, dynamic>{
    'method': 'GET',
    'url': 'https://safebooru.donmai.us$path',
    'query': query,
    'allowHttpErrors': true,
    'redirectPolicy': 'reject',
    'minimumIntervalMs': 1000,
    'headers': <String, dynamic>{
      'Accept': 'application/json',
      'User-Agent': 'WowGallery-DanbooruRead/0.1 (anonymous)',
    },
  });
  if (response is! Map) return failure('content');
  final status = response['status'];
  if (status == 429) return failure('rate_limited');
  if (status == 403 || status == 401) return failure('blocked');
  if (status == 404) return failure('not_found');
  if (status != 200) return failure('network');
  final data = response['data'];
  if (detail) {
    final work = post(data);
    if (work == null || work['id'] != '$id') return failure('not_found');
    if (op == 'getWork') return work;
    final asset = work['assets'][0];
    return <String, dynamic>{
      'kind': 'http',
      'quality':
          p['quality'] == 'thumbnail' ||
              p['quality'] == 'small' ||
              asset['mediumUrl'] == asset['previewUrl']
          ? 'thumbnail'
          : 'preview',
      'locator': p['quality'] == 'thumbnail' || p['quality'] == 'small'
          ? asset['previewUrl']
          : asset['mediumUrl'],
      'mimeType': 'image/jpeg',
    };
  }
  if (data is! List || data.length > (hints ? 10 : 20))
    return failure('content');
  if (hints)
    return <String, dynamic>{
      'tags': [
        for (final r in data)
          if (r is Map && tag(r['value']) && r['value'].startsWith(input))
            <String, dynamic>{'name': r['value'], 'value': r['value']},
      ],
    };
  final items = [];
  int? before = cursor == null ? null : int.parse('${cursor['before']}');
  for (final row in data) {
    if (row is! Map || !number(row['id'])) return failure('content');
    final next = int.parse('${row['id']}');
    if (before != null && next >= before) return failure('content');
    before = next;
    final work = post(row);
    if (work == null) continue;
    if (author &&
        (row['tag_string_artist'] is! String ||
            !row['tag_string_artist'].split(' ').contains(input)))
      continue;
    items.add(work);
  }
  return <String, dynamic>{
    'items': items,
    'cursor': data.length == 20
        ? <String, dynamic>{
            'raw': <String, dynamic>{'action': op, 'tag': input, 'before': '$before'},
          }
        : null,
  };
}

// Presentation only. Leaf keys, values, conditions and query execution stay
// with the source. Sources without filter declarations gain no new conditions.
dynamic groupedPluginDescription(dynamic value) {
  if (value is! Map) return value;
  final result = <String, dynamic>{...value};
  List grouped(dynamic raw) {
    if (raw is! List || raw.isEmpty) return raw is List ? raw : [];
    if (raw.any((field) => field is Map && field['type'] == 'group')) return raw;
    final remote = [], loaded = [];
    for (final field in raw) {
      if (field is Map && field['scope'] == 'loaded') {
        loaded.add(field);
      } else {
        remote.add(field);
      }
    }
    return [
      if (remote.isNotEmpty) <String, dynamic>{
        'type': 'group', 'label': pluginTextFallback('browseQueryGroup'),
        'labelKey': 'browseQueryGroup', 'children': remote,
      },
      if (loaded.isNotEmpty) <String, dynamic>{
        'type': 'group', 'label': pluginTextFallback('browseLoadedGroup'),
        'labelKey': 'browseLoadedGroup', 'children': loaded,
      },
    ];
  }
  if (result.containsKey('filters')) result['filters'] = grouped(result['filters']);
  if (result['browseSpecs'] is List) {
    result['browseSpecs'] = [for (final spec in result['browseSpecs'])
      spec is Map ? <String, dynamic>{...spec,
        if (spec.containsKey('filters')) 'filters': grouped(spec['filters']),
      } : spec];
  }
  return result;
}

Future<dynamic> sourcePlugin(Map request) async {
  final value = await _sourcePlugin(request);
  return request['operation'] == 'describe' ? groupedPluginDescription(value) : value;
}
