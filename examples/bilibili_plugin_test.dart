// Offline regression suite for plugins/bilibili.
// Set WOWGALLERY_EXAMPLE to the absolute path of plugins/bilibili.
// Only synthetic host calls are accepted; zero live network requests.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';
import 'package:wowgallery/plugins/session_cache.dart';

class _BiliOfflineHarness {
  final secrets = <String, String>{};
  final requests = <Map<String, dynamic>>[];
  final sessionCache = SourceSessionCache();
  final replies = <String, dynamic>{
    '/x/frontend/finger/spi': {
      'code': 0,
      'data': {'b_3': 'visitor3', 'b_4': 'visitor4'},
    },
    '/x/web-interface/nav': {
      'code': -101,
      'data': {
        'isLogin': false,
        'wbi_img': {
          'img_url':
              'https://i0.hdslb.com/bfs/wbi/7cd084941338484aae1ad9425b84077c6.png',
          'sub_url':
              'https://i0.hdslb.com/bfs/wbi/4932caff0ff746eab6f01bf08b70ac45.png',
        },
      },
    },
  };

  void login() {
    secrets.addAll({
      'authToken': jsonEncode({
        'SESSDATA': 'synthetic-sessdata',
        'bili_jct': 'synthetic-csrf',
        'buvid3': 'visitor3',
      }),
      'csrfToken': 'synthetic-csrf',
      'userId': '42',
      'accountName': 'SyntheticViewer',
    });
    replies['/x/web-interface/nav'] = {
      'code': 0,
      'data': {
        'isLogin': true,
        'mid': 42,
        'uname': 'SyntheticViewer',
        'wbi_img': {
          'img_url':
              'https://i0.hdslb.com/bfs/wbi/7cd084941338484aae1ad9425b84077c6.png',
          'sub_url':
              'https://i0.hdslb.com/bfs/wbi/4932caff0ff746eab6f01bf08b70ac45.png',
        },
      },
    };
  }

  Future<Object?> host(String op, Map<String, dynamic> args) async {
    if (op == 'credentials') return {...secrets};
    if (op == 'sessionCache') {
      return sessionCache.call('bilibili.offline', secrets['userId'] ?? 'guest', args);
    }
    if (op == 'secretWrite') {
      secrets['${args['field']}'] = '${args['value']}';
      return {'ok': true};
    }
    if (op == 'crypto' && args['kind'] == 'md5') {
      return {'value': md5.convert(utf8.encode('${args['text']}')).toString()};
    }
    if (op == 'crypto' && args['kind'] == 'sha256') {
      return {'value': sha256.convert(utf8.encode('${args['text']}')).toString()};
    }
    if (op == 'http') {
      requests.add(Map<String, dynamic>.from(args));
      final uri = Uri.parse('${args['url']}');
      if (uri.host == 'bsbsb.top' || uri.host == 'sponsor.example.org') {
        final reply = replies[uri.path] ?? [];
        return {'status': 200, 'data': reply, 'headers': <String, String>{}};
      }
      final reply = replies[uri.path];
      if (reply == null) {
        return {
          'status': 404,
          'data': {'code': -404, 'message': 'not found'},
          'headers': <String, String>{},
        };
      }
      return {'status': 200, 'data': reply, 'headers': <String, String>{}};
    }
    throw StateError('Unexpected host op: $op');
  }
}

void main() {
  final dir = Platform.environment['WOWGALLERY_EXAMPLE'];
  if (dir == null || dir.isEmpty) {
    throw StateError('Set WOWGALLERY_EXAMPLE to the absolute plugins/bilibili directory.');
  }
  final manifestFile = File('$dir/manifest.json');
  final sourceFile = File('$dir/main.dart');

  test('manifest satisfies public wowgallery.sites contract and trims legacy PCDN domains', () {
    final raw = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
    final manifest = PluginManifest.fromJson(raw);
    expect(manifest.id, 'bilibili');
    expect(manifest.publisher, 'wowgallery.sites');
    expect(manifest.version, '1.6.23');
    expect(manifest.domainSlots.map((s) => s.id), ['mediaMirrors', 'communityService']);
    expect(manifest.domains, isNot(contains('txl3.nexitech.cn')));
    expect(manifest.domains, isNot(contains('zz12.yirujs.com')));
    expect(manifest.domains, contains('api.bilibili.com'));
    expect(manifest.domains, contains('bsbsb.top'));
    expect(sourceFile.readAsStringSync(), isNot(contains('client_secret')));
  });

  test('describe declares opt-in enableCommunitySegments defaulting to false', () async {
    const runtime = PluginRuntime();
    final harness = _BiliOfflineHarness();
    final raw = await runtime.execute(
      source: sourceFile.readAsStringSync(),
      request: {'operation': 'describe', 'parameters': {}},
      host: harness.host,
    );
    final desc = Map<String, dynamic>.from(raw as Map);
    final presentation = desc['presentation'] as Map;
    final layout = presentation['browse']['layoutConfig'] as Map;
    expect(layout['columns'], 2);
    expect(layout['showTime'], false);
    final blocks = (presentation['work.card']['blocks'] as List).cast<Map>();
    expect(blocks.where((b) => b['defaultVisible'] == true).map((b) => b['id']), ['views', 'danmaku']);
    final settings = (desc['settings'] as List).cast<Map>();
    final toggle = settings.singleWhere((s) => s['key'] == 'enableCommunitySegments');
    expect(toggle['type'], 'boolean');
    expect(toggle['default'], isFalse);
  });

  test('videoCommunitySegments never contacts bsbsb.top unless explicitly enabled', () async {
    const runtime = PluginRuntime();
    final harness = _BiliOfflineHarness();
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'videoCommunitySegments',
          'parameters': {'workId': 'video:BV1xx411c7mD', 'assetId': '10001'},
          'config': {},
        },
        host: harness.host,
      ) as Map,
    );
    expect(res['assetId'], '10001');
    expect(res['segments'], isEmpty);
    expect(harness.requests, isEmpty);
  });

  test('videoCommunitySegments sends only 4-hex sha256 prefix without cookies when enabled', () async {
    const runtime = PluginRuntime();
    final harness = _BiliOfflineHarness()..login();
    const bvid = 'BV1xx411c7mD';
    final prefix = sha256.convert(utf8.encode(bvid)).toString().substring(0, 4);
    harness.replies['/x/web-interface/view'] = {
      'code': 0,
      'data': {
        'bvid': bvid,
        'aid': 123,
        'cid': 10001,
        'title': 'Synthetic Video',
        'pic': 'https://i0.hdslb.com/bfs/archive/cover.jpg',
        'duration': 120,
        'owner': {'mid': 9, 'name': 'Creator', 'face': 'https://i0.hdslb.com/bfs/face/a.jpg'},
        'pages': [
          {'cid': 10001, 'page': 1, 'part': 'P1', 'duration': 120},
        ],
      },
    };
    harness.replies['/api/skipSegments/$prefix'] = [
      {
        'videoID': bvid,
        'segments': [
          {
            'cid': '10001',
            'UUID': 'seg-1',
            'actionType': 'skip',
            'category': 'sponsor',
            'segment': [10.0, 25.0],
            'videoDuration': 120.0,
          },
        ],
      },
    ];
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'videoCommunitySegments',
          'parameters': {'workId': 'video:$bvid', 'assetId': '10001'},
          'config': {'enableCommunitySegments': true},
        },
        host: harness.host,
      ) as Map,
    );
    final bsbsbReqs = harness.requests
        .where((r) => Uri.parse('${r['url']}').host == 'bsbsb.top')
        .toList();
    expect(bsbsbReqs, hasLength(1));
    expect(bsbsbReqs.single['url'], 'https://bsbsb.top/api/skipSegments/$prefix');
    expect(bsbsbReqs.single['redirectPolicy'], 'reject');
    final headers = Map<String, dynamic>.from(bsbsbReqs.single['headers'] as Map);
    expect(headers.keys.map((k) => k.toLowerCase()), isNot(contains('cookie')));
    expect((res['segments'] as List), hasLength(1));
  });

  test('cookie auth filters non-whitelisted keys and validates nav login', () async {
    const runtime = PluginRuntime();
    final harness = _BiliOfflineHarness();
    harness.replies['/x/web-interface/nav'] = {
      'code': 0,
      'data': {'isLogin': true, 'mid': 99, 'uname': 'CookieUser'},
    };
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'completeAuth',
          'parameters': {
            'cookie': 'SESSDATA=abc123; bili_jct=csrf456; evil_extra=dropme',
          },
        },
        host: harness.host,
      ) as Map,
    );
    expect(res['ok'], isTrue);
    final stored = jsonDecode(harness.secrets['authToken']!) as Map<String, dynamic>;
    expect(stored['SESSDATA'], 'abc123');
    expect(stored['bili_jct'], 'csrf456');
    expect(stored.containsKey('evil_extra'), isFalse);
  });

  test('videoSubtitles accepts *.biliimg.com subtitle URLs', () async {
    const runtime = PluginRuntime();
    final harness = _BiliOfflineHarness()..login();
    const bvid = 'BV1xx411c7mD';
    harness.replies['/x/web-interface/view'] = {
      'code': 0,
      'data': {
        'bvid': bvid,
        'aid': 123,
        'cid': 10001,
        'title': 'Synthetic Video',
        'pic': 'https://i0.hdslb.com/bfs/archive/cover.jpg',
        'duration': 120,
        'owner': {'mid': 9, 'name': 'Creator', 'face': 'https://i0.hdslb.com/bfs/face/a.jpg'},
        'pages': [
          {'cid': 10001, 'page': 1, 'part': 'P1', 'duration': 120},
        ],
      },
    };
    harness.replies['/x/player/wbi/v2'] = {
      'code': 0,
      'data': {
        'subtitle': {
          'subtitles': [
            {
              'id': 501,
              'lan': 'zh-CN',
              'lan_doc': '中文',
              'subtitle_url': '//aisubtitle.biliimg.com/bfs/subtitle/501.json',
            },
          ],
        },
      },
    };
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'videoSubtitles',
          'parameters': {'workId': 'video:$bvid', 'assetId': '10001'},
        },
        host: harness.host,
      ) as Map,
    );
    final tracks = (res['tracks'] as List).cast<Map>();
    expect(tracks, hasLength(1));
    expect(tracks.single['id'], '501');
  });

  test('videoCommunitySegments routes to user-configured communityService domain slot without cookies', () async {
    const runtime = PluginRuntime();
    final harness = _BiliOfflineHarness()..login();
    const bvid = 'BV1xx411c7mD';
    final prefix = sha256.convert(utf8.encode(bvid)).toString().substring(0, 4);
    harness.replies['/x/web-interface/view'] = {
      'code': 0,
      'data': {
        'bvid': bvid,
        'aid': 123,
        'cid': 10001,
        'title': 'Synthetic Video',
        'pic': 'https://i0.hdslb.com/bfs/archive/cover.jpg',
        'duration': 120,
        'owner': {'mid': 9, 'name': 'Creator', 'face': 'https://i0.hdslb.com/bfs/face/a.jpg'},
        'pages': [
          {'cid': 10001, 'page': 1, 'part': 'P1', 'duration': 120},
        ],
      },
    };
    harness.replies['/api/skipSegments/$prefix'] = [
      {
        'videoID': bvid,
        'segments': [
          {
            'cid': '10001',
            'UUID': 'seg-custom',
            'actionType': 'skip',
            'category': 'sponsor',
            'segment': [5.0, 15.0],
            'videoDuration': 120.0,
          },
        ],
      },
    ];
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'videoCommunitySegments',
          'parameters': {'workId': 'video:$bvid', 'assetId': '10001'},
          'config': {'enableCommunitySegments': true},
          'domainSlots': {'communityService': ['sponsor.example.org']},
        },
        host: harness.host,
      ) as Map,
    );
    final customReqs = harness.requests
        .where((r) => Uri.parse('${r['url']}').host == 'sponsor.example.org')
        .toList();
    expect(customReqs, hasLength(1));
    expect((customReqs.single['headers'] as Map).keys.map((k) => '$k'.toLowerCase()), isNot(contains('cookie')));
    expect((res['segments'] as List), hasLength(1));
  });

  test('prepared DASH keeps 480p and routes audio away from two redirectors', () async {
    const endpoint = '/x/player/wbi/playurl';
    const videoId = 'BV1xx0000001';
    final source = sourceFile.readAsStringSync();
    final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 7200;
    final origin = 'https://upos-sz-302.bilivideo.com/upgcxcode/video?deadline=$expiry';
    final audioPath = '/upgcxcode/12/34/123/123-1-30280.m4s?deadline=$expiry'
        '&os=bcache&upsig=0123456789abcdef0123456789abcdef&tag=a%2Bb%2F';
    final audio = 'https://upos-sz-302.bilivideo.com$audioPath';
    final backup = 'https://upos-sz-backup.bilivideo.com$audioPath';
    final fallback = [
      for (final flag in ['os=mcdn', 'os=%FF', 'os=other', 'os=upos&os=mcdn', 'os=', 'os'])
        'https://upos-sz-backup.bilivideo.com/upgcxcode/video?deadline=$expiry&$flag',
    ];
    for (final suffix in ['', '&os=upos', '&os=upos&os=upos']) {
      final direct = 'https://upos-sz-direct.bilivideo.cn/upgcxcode/video?signature=a%2Bb%2F&deadline=$expiry$suffix';
      final harness = _BiliOfflineHarness();
      harness.replies['/x/web-interface/view'] = {
        'code': 0,
        'data': {
          'bvid': videoId,
          'aid': 42,
          'title': 'Playback fixture',
          'rights': {
            'download': 1, 'movie': 0, 'pay': 0, 'ugc_pay': 0,
            'ugc_pay_preview': 0, 'arc_pay': 0, 'free_watch': 0, 'is_stein_gate': 0,
          },
          'is_upower_exclusive': false, 'is_upower_play': false,
          'is_chargeable_season': false, 'is_upower_preview': false,
          'is_season_display': false,
          'owner': {'mid': 7, 'name': 'Creator'},
          'pages': [
            {'cid': 123, 'page': 1, 'part': 'Part 1', 'duration': 20},
          ],
        },
      };
      const offsets = {'Initialization': '0-10', 'indexRange': '11-20'};
      harness.replies[endpoint] = {
        'code': 0,
        'data': {
          'quality': 32,
          'timelength': 20000,
          'accept_quality': [32],
          'dash': {
            'video': [
              {
                'id': 32, 'codecid': 7, 'codecs': 'avc1.64001E',
                'mimeType': 'video/mp4', 'width': 852, 'height': 480,
                'bandwidth': 681471, 'frameRate': '24', 'SegmentBase': offsets,
                'baseUrl': origin, 'backupUrl': [...fallback, direct],
              },
            ],
            'audio': [
              {
                'id': 30280, 'codecs': 'mp4a.40.2', 'mimeType': 'audio/mp4',
                'bandwidth': 192000, 'SegmentBase': offsets, 'baseUrl': audio,
                'backupUrl': [backup],
              },
            ],
          },
        },
      };
      final result = await const PluginRuntime().execute(
        source: source,
        request: {
          'instanceId': 'bilibili.one',
          'operation': 'mediaFormats',
          'parameters': {
            'workId': 'video:$videoId', 'assetId': '123', 'preparePlayback': true,
          },
          'config': const {},
        },
        host: harness.host,
      ) as Map;
      expect(result['_error'], isNull);
      expect(result['preparedPlayback'], isA<Map>(), reason: 'ordinary video requires a usable DASH pair');
      final prepared = result['preparedPlayback'] as Map;
      final video = prepared['video'] as Map;
      expect(video['height'], 480);
      final sound = prepared['audio'] as Map;
      expect(sound['id'], 'a30280-mp4a.40.2');
      expect(sound['resource']['locator'], 'https://upos-sz-mirrorali.bilivideo.com$audioPath');
      expect((sound['backupResources'] as List).map((item) => item['locator']), [
        'https://upos-sz-mirrorcos.bilivideo.com$audioPath', audio, backup,
      ]);
      expect(video['resource']['locator'], direct);
      expect((video['backupResources'] as List).map((item) => item['locator']), [origin, ...fallback]);
      expect(harness.requests.where((r) => Uri.parse(r['url']).path == endpoint), hasLength(1));
    }
  });

  test('popular feeds keep first valid video and use their own cursor rules', () async {
    final source = sourceFile.readAsStringSync();
    final paths = {
      'ranking': 'ranking/v2',
      'weekly': 'popular/series/one',
      'precious': 'popular/precious',
      'all': 'popular',
    };
    for (final entry in paths.entries) {
      final h = _BiliOfflineHarness();
      final path = '/x/web-interface/${entry.value}';
      Future<Map> browse(Object rows) async {
        h.replies[path] = {'code': 0, 'data': {'list': rows}};
        return await const PluginRuntime().execute(
          source: source,
          request: {
            'operation': 'browse',
            'parameters': {
              'entry': 'popular',
              'popularKind': entry.key,
              if (entry.key == 'weekly') 'cursor': {'number': 3},
            },
          },
          host: h.host,
        ) as Map;
      }
      final video = {'aid': 1, 'bvid': 'BV1xx0000001', 'title': 'first'};
      final page = await browse([{}, video, {...video, 'title': 'duplicate'}]);
      expect((page['items'] as List).single['title'], 'first');
      expect(page['cursor'], switch (entry.key) {
        'weekly' => {'number': 2},
        'all' => {'page': 2},
        _ => null,
      });
      expect((await browse('invalid'))['_error'], isNotNull);
    }
  });

  test('creator relation pages use profile placement and triple action is hidden', () async {
    final source = sourceFile.readAsStringSync();
    final harness = _BiliOfflineHarness();
    harness.replies['/x/web-interface/card'] = {
      'code': 0,
      'data': {
        'card': {
          'mid': '99',
          'name': 'SampleCreator',
          'face': 'https://i0.hdslb.com/bfs/face/a.jpg',
        },
      },
    };
    final creator = Map<String, dynamic>.from(
      await const PluginRuntime().execute(
        source: source,
        request: {'operation': 'creator', 'parameters': {'id': '99'}},
        host: harness.host,
      ) as Map,
    );
    final pages = (creator['pages'] as List).cast<Map>();
    final following = pages.singleWhere((p) => p['operation'] == 'creatorFollowing');
    final fans = pages.singleWhere((p) => p['operation'] == 'creatorFans');
    expect(following['placement'], 'profile');
    expect(fans['placement'], 'profile');

    final desc = Map<String, dynamic>.from(
      await const PluginRuntime().execute(
        source: source,
        request: {'operation': 'describe', 'parameters': {}},
        host: harness.host,
      ) as Map,
    );
    final actions = (desc['actions'] as List).cast<Map>();
    final triple = actions.singleWhere((a) => a['id'] == 'videoTriple');
    expect(triple['hidden'], isTrue);
  });

  test('search promotes order into top-level sorts and preserves searchOrder fallback', () async {
    final source = sourceFile.readAsStringSync();
    final desc = Map<String, dynamic>.from(
      await const PluginRuntime().execute(
        source: source,
        request: {'operation': 'describe', 'parameters': {}},
        host: _BiliOfflineHarness().host,
      ) as Map,
    );
    final specs = (desc['browseSpecs'] as List).cast<Map>();
    final search = specs.singleWhere((s) => s['operation'] == 'search');
    final sorts = (search['sorts'] as List).cast<Map>();
    expect(sorts.map((s) => s['value']), [
      'totalrank',
      'click',
      'pubdate',
      'dm',
      'stow',
    ]);
    final filters = (search['filters'] as List).cast<Map>();
    expect(filters.any((f) => f['key'] == 'searchOrder'), isFalse);

    final harness = _BiliOfflineHarness()..login();
    harness.replies['/x/web-interface/wbi/search/type'] = {
      'code': 0,
      'data': {'result': [], 'numPages': 0, 'page': 1},
    };
    Future<Object?> runSearch(Map<String, dynamic> params) =>
        const PluginRuntime().execute(
          source: source,
          request: {'operation': 'search', 'parameters': params},
          host: harness.host,
        );

    final r1 = await runSearch({
      'query': 'test',
      'resultType': 'works',
      'sort': 'click',
    });
    final r2 = await runSearch({
      'query': 'test',
      'resultType': 'works',
      'filters': {'searchOrder': 'pubdate'},
    });
    final searchReqs = harness.requests
        .where((r) => Uri.parse('${r['url']}').path == '/x/web-interface/wbi/search/type')
        .toList();
    expect(searchReqs, hasLength(2), reason: 'r1=$r1 r2=$r2 reqs=${harness.requests}');
    String orderOf(Map<String, dynamic> req) {
      final q = req['query'];
      if (q is Map && q['order'] != null) return '${q['order']}';
      return Uri.parse('${req['url']}').queryParameters['order'] ?? '';
    }
    expect(orderOf(searchReqs[0]), 'click');
    expect(orderOf(searchReqs[1]), 'pubdate');
  });
}
