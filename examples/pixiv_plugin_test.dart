// Offline regression suite for plugins/pixiv (built-in WebView PKCE + mediaMirrors).
// Set WOWGALLERY_EXAMPLE to the absolute path of plugins/pixiv.
// Only synthetic host calls are accepted; zero live network requests and zero real account credentials.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'package:wowgallery/plugins/html_bridge.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

class _PixivHarness {
  final secrets = <String, String>{};
  final requests = <Map<String, dynamic>>[];
  final handlers =
      <String, Map<String, dynamic> Function(Map<String, dynamic>)>{};

  void login({bool premium = false}) {
    secrets['accessToken'] = 'synthetic_access_token_example';
    secrets['refreshToken'] = 'synthetic_refresh_token_example';
    secrets['expiresAt'] = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 1))
        .toIso8601String();
    secrets['userId'] = '12345';
    secrets['accountName'] = 'SyntheticUser';
    secrets['accountTier'] = premium ? 'premium' : 'standard';
  }

  Future<Object?> host(String op, Map<String, dynamic> args) async {
    if (op == 'credentials') return {...secrets};
    if (op == 'secretWrite') {
      secrets['${args['field']}'] = '${args['value']}';
      return {'ok': true};
    }
    if (op == 'html') return extractHtml(args);
    if (op == 'crypto') {
      final kind = args['kind'];
      if (kind == 'pkce') {
        return {
          'verifier': 'synthetic_verifier_123456789012345678901234567890',
          'challenge': 'synthetic_challenge_123456789012345678901234567',
        };
      }
      if (kind == 'clientTime') {
        return {'time': '2026-12-25T12:00:00+00:00'};
      }
      if (kind == 'md5') {
        return {
          'value': md5.convert(utf8.encode('${args['text'] ?? ''}')).toString(),
        };
      }
      throw StateError('Unexpected crypto kind: $kind');
    }
    if (op == 'http') {
      requests.add(Map<String, dynamic>.from(args));
      final uri = Uri.parse('${args['url']}');
      final key = '${uri.host}${uri.path}';
      final handler = handlers[key] ?? handlers[uri.path];
      if (handler != null) return handler(args);
      return {
        'status': 404,
        'data': <String, dynamic>{},
        'headers': <String, String>{},
      };
    }
    throw StateError('Unexpected host op: $op');
  }
}

Map<String, dynamic> _workSummary(
  String id, {
  String title = 'Artwork',
  String userId = '77',
  String userName = 'Painter',
  int xRestrict = 0,
  int aiType = 1,
}) => {
  'id': id,
  'title': title,
  'userId': userId,
  'userName': userName,
  'xRestrict': xRestrict,
  'aiType': aiType,
  'pageCount': 1,
  'url': 'https://i.pximg.net/c/250x250_80_a2/img-master/img/${id}_p0.jpg',
  'urls': {
    'thumb': 'https://i.pximg.net/c/250x250_80_a2/img-master/img/${id}_p0.jpg',
    'regular': 'https://i.pximg.net/img-master/img/${id}_p0_master1200.jpg',
    'original': 'https://i.pximg.net/img-original/img/${id}_p0.png',
  },
  'tags': ['original', 'sky'],
};

void main() {
  final dir = Platform.environment['WOWGALLERY_EXAMPLE'];
  if (dir == null || dir.isEmpty) {
    throw StateError(
      'Set WOWGALLERY_EXAMPLE to the absolute plugins/pixiv directory.',
    );
  }
  final manifestFile = File('$dir/manifest.json');
  final sourceFile = File('$dir/main.dart');

  test('manifest & describe declare direct built-in WebView login and mediaMirrors', () async {
    final raw = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
    final manifest = PluginManifest.fromJson(raw);
    expect(manifest.id, 'pixiv');
    expect(manifest.publisher, 'wowgallery.sites');
    expect(manifest.version, '1.6.5');
    expect(manifest.domainSlots.map((s) => s.id), ['mediaMirrors']);
    expect(manifest.requiredHostCapabilities, containsAll([
      'http.userConfiguredDomains',
      'auth.atomicSession',
      'auth.publicReads',
    ]));

    final source = sourceFile.readAsStringSync();
    const runtime = PluginRuntime();
    final h = _PixivHarness();
    final desc = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'describe', 'validateOnly': true},
        host: h.host,
      ) as Map,
    );
    final layout = (desc['presentation'] as Map)['browse']['layoutConfig'] as Map;
    expect(layout['columns'], 2);
    expect(layout['showCreator'], true);
    expect(layout['showTime'], false);
    final destinations = (desc['navigation']['destinations'] as List).cast<Map>();
    expect(destinations.singleWhere((e) => e['id'] == 'followingCreators')['section'], 'personal');
    expect(destinations.singleWhere((e) => e['id'] == 'favorites')['section'], 'personal');
    final activity = destinations.singleWhere((e) => e['id'] == 'following');
    expect(activity['section'], 'activity');
    expect(activity['entries'], ['following', 'watchlist']);
    final auth = desc['auth'] as Map;
    expect(auth['kind'], 'webview');
    expect(auth['refreshOperation'], 'refreshAuth');
    expect((desc['settings'] as List).map((s) => (s as Map)['key']), contains('refreshToken'));
    expect(
      (desc['settings'] as List).map((s) => (s as Map)['key']),
      isNot(contains('oauthConfigJson')),
    );
  });

  test('direct built-in WebView PKCE beginAuth, code exchange, and refreshAuth work out of the box', () async {
    const runtime = PluginRuntime();
    final source = sourceFile.readAsStringSync();
    final h = _PixivHarness();

    // 1. beginAuth immediately launches built-in WebView PKCE without requiring prior OAuth JSON setup.
    final webview = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'beginAuth', 'parameters': {}},
        host: h.host,
      ) as Map,
    );
    expect(webview['kind'], 'webview');
    expect('${webview['url']}', startsWith('https://app-api.pixiv.net/web/v1/login?'));
    expect('${webview['url']}', contains('code_challenge=synthetic_challenge_'));
    expect('${webview['url']}', contains('client=pixiv-android'));
    expect(webview['callbackScheme'], 'pixiv');
    expect(webview['callbackHost'], 'account');
    expect(webview['codeParameter'], 'code');
    expect(h.secrets['codeVerifier'], startsWith('synthetic_verifier_'));

    // 2. Exchange authorization code directly via oauth.secure.pixiv.net/auth/token.
    h.handlers['oauth.secure.pixiv.net/auth/token'] = (req) {
      final data = req['data'] as Map;
      final headers = req['headers'] as Map;
      expect(data['grant_type'], 'authorization_code');
      expect(data['code'], 'synthetic_code');
      expect(data['code_verifier'], h.secrets['codeVerifier']);
      expect(data['client_id'], isNotEmpty);
      expect(data['client_secret'], isNotEmpty);
      expect(headers['X-Client-Time'], '2026-12-25T12:00:00+00:00');
      expect('${headers['X-Client-Hash']}', hasLength(32));
      return {
        'status': 200,
        'data': {
          'access_token': 'synthetic_at_001',
          'refresh_token': 'synthetic_rt_001',
          'expires_in': 3600,
          'user': {'id': '99999', 'name': 'DemoArtist', 'is_premium': true},
        },
      };
    };

    final completed = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'completeAuth', 'parameters': {'code': 'synthetic_code'}},
        host: h.host,
      ) as Map,
    );
    expect(completed['ok'], isTrue);
    expect(h.secrets['accessToken'], 'synthetic_at_001');
    expect(h.secrets['refreshToken'], 'synthetic_rt_001');
    expect(h.secrets['userId'], '99999');
    expect(h.secrets['accountTier'], 'premium');

    // 3. Refresh token advanced recovery works cleanly via refreshAuth.
    final h2 = _PixivHarness();
    h2.secrets['refreshToken'] = 'synthetic_rt_recovery';
    h2.handlers['oauth.secure.pixiv.net/auth/token'] = (req) {
      final data = req['data'] as Map;
      expect(data['grant_type'], 'refresh_token');
      expect(data['refresh_token'], 'synthetic_rt_recovery');
      return {
        'status': 200,
        'data': {
          'access_token': 'synthetic_at_002',
          'refresh_token': 'synthetic_rt_002',
          'expires_in': 3600,
          'user': {'id': '77777', 'name': 'RecoveredUser', 'is_premium': false},
        },
      };
    };
    final refreshed = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'refreshAuth', 'parameters': {}},
        host: h2.host,
      ) as Map,
    );
    expect(refreshed['ok'], isTrue);
    expect(h2.secrets['accessToken'], 'synthetic_at_002');
    expect(h2.secrets['accountName'], 'RecoveredUser');
  });

  test('app-api getWork, creator, comments, ugoira, and mediaMirrors work identically to private pixiv', () async {
    const runtime = PluginRuntime();
    final source = sourceFile.readAsStringSync();
    final h = _PixivHarness()..login();

    h.handlers['app-api.pixiv.net/v1/illust/detail'] = (_) => {
      'status': 200,
      'data': {
        'illust': {
          'id': 2001,
          'title': 'Ugoira Demo',
          'type': 'ugoira',
          'caption': 'Animated caption',
          'create_date': '2026-12-25T00:00:00+09:00',
          'page_count': 1,
          'width': 1200,
          'height': 1600,
          'x_restrict': 0,
          'illust_ai_type': 1,
          'total_view': 5000,
          'total_bookmarks': 800,
          'is_bookmarked': true,
          'image_urls': {
            'square_medium': 'https://i.pximg.net/c/360x360_70/img-master/2001_sq.jpg',
            'medium': 'https://i.pximg.net/c/540x540_70/img-master/2001_m.jpg',
            'large': 'https://i.pximg.net/img-master/2001_l.jpg',
          },
          'meta_single_page': {
            'original_image_url': 'https://i.pximg.net/img-original/2001_p0.png',
          },
          'tags': [{'name': 'original', 'translated_name': '原创'}],
          'user': {
            'id': 77,
            'name': 'MasterPainter',
            'account': 'painter77',
            'profile_image_urls': {
              'medium': 'https://i.pximg.net/user-profile/img/77_170.jpg',
            },
            'is_followed': true,
          },
        },
      },
    };
    h.handlers['app-api.pixiv.net/v1/ugoira/metadata'] = (_) => {
      'status': 200,
      'data': {
        'ugoira_metadata': {
          'zip_urls': {'medium': 'https://i.pximg.net/img-zip-ugoira/2001.zip'},
          'frames': [
            {'file': '000000.jpg', 'delay': 60},
            {'file': '000001.jpg', 'delay': 60},
          ],
        },
      },
    };
    h.handlers['app-api.pixiv.net/v3/illust/comments'] = (_) => {
      'status': 200,
      'data': {
        'comments': [
          {
            'id': 8001,
            'comment': 'Great art!',
            'date': '2026-12-25T01:00:00+09:00',
            'has_replies': false,
            'user': {
              'id': 88,
              'name': 'Fan',
              'profile_image_urls': {'medium': 'https://i.pximg.net/user-profile/img/88_170.jpg'},
            },
          },
        ],
      },
    };

    final work = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {
          'operation': 'getWork',
          'parameters': {'id': '2001'},
          'domainSlots': {'mediaMirrors': ['mirror.example.org']},
        },
        host: h.host,
      ) as Map,
    );
    expect(work['type'], 'ugoira');
    final asset = (work['assets'] as List).single as Map;
    expect(
      (asset['thumbnailResource'] as Map)['locator'],
      'https://mirror.example.org/c/540x540_70/img-master/2001_m.jpg',
    );
    expect(
      (asset['thumbnailResource'] as Map)['headers'],
      {'Referer': 'https://app-api.pixiv.net/'},
    );
    expect(
      ((work['creator'] as Map)['avatarResource'] as Map)['locator'],
      'https://mirror.example.org/user-profile/img/77_170.jpg',
    );
    expect(
      ((work['animation'] as Map)['resource'] as Map)['locator'],
      'https://mirror.example.org/img-zip-ugoira/2001.zip',
    );

    final resolved = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {
          'operation': 'resolveMedia',
          'parameters': {'workId': '2001', 'id': '2001', 'quality': 'original'},
          'domainSlots': {'mediaMirrors': ['mirror.example.org']},
        },
        host: h.host,
      ) as Map,
    );
    expect(resolved['quality'], 'original');
    expect(resolved['locator'], 'https://mirror.example.org/img-original/2001_p0.png');

    final comments = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'comments', 'parameters': {'id': '2001'}},
        host: h.host,
      ) as Map,
    );
    expect((comments['comments'] as List).single['id'], '8001');
    expect(
      (((comments['comments'] as List).single['author'] as Map)['avatarResource'] as Map)['locator'],
      'https://i.pximg.net/user-profile/img/88_170.jpg',
    );
  });
  test('public collections and Pixivision articles work cleanly without sending Cookie', () async {
    const runtime = PluginRuntime();
    final h = _PixivHarness()..login();

    h.handlers['www.pixiv.net/ajax/user/77/profile/all'] = (req) {
      expect((req['headers'] as Map).keys.map((k)=>k.toString().toLowerCase()), isNot(contains(anyOf('cookie','authorization'))));
      return {
        'status': 200,
        'data': {'error': false, 'body': {'collectionIds': ['555']}},
      };
    };
    h.handlers['www.pixiv.net/ajax/user/77/profile/collections'] = (req) {
      expect((req['headers'] as Map).keys.map((k)=>k.toString().toLowerCase()), isNot(contains(anyOf('cookie','authorization'))));
      return {
        'status': 200,
        'data': {
          'error': false,
          'body': {
            'works': [
              {'id': '555', 'title': 'Curated Set', 'userId': '77', 'userName': 'Curator'},
            ],
          },
        },
      };
    };
    h.handlers['www.pixiv.net/ajax/collection/555'] = (req) {
      expect((req['headers'] as Map).keys.map((k)=>k.toString().toLowerCase()), isNot(contains(anyOf('cookie','authorization'))));
      return {
        'status': 200,
        'data': {
          'error': false,
          'body': {
            'data': {
              'userCollections': {
                '555': {
                  'id': '555',
                  'title': 'Curated Set',
                  'status': 'public',
                  'xRestrict': 0,
                  'userId': '77',
                  'userName': 'Curator',
                },
              },
              'detail': {
                'tiles': [
                  {
                    'id': 't1',
                    'type': 'Work',
                    'workType': 'illust',
                    'workId': '2001',
                    'status': 'Active',
                    'xRestrict': 0,
                    'layout': {'position': {'x': 0, 'y': 0}},
                  },
                ],
              },
            },
            'thumbnails': {
              'illust': [_workSummary('2001')],
            },
          },
        },
      };
    };
    h.handlers['app-api.pixiv.net/v1/spotlight/articles'] = (req) {
      return {
        'status':200,
        'data':{'spotlight_articles':[
          {'id':9999,'pure_title':'Winter Art','thumbnail':'https://i.pximg.net/c/1200x630/img-original/9999.png','article_url':'https://www.pixivision.net/zh/a/9999'},
        ]},
      };
    };
    h.handlers['www.pixivision.net/zh/a/9999'] = (req) {
      final headers=Map.from(req['headers']??{});
      expect(headers.keys.map((key)=>key.toString().toLowerCase()),isNot(contains(anyOf('cookie','authorization'))));
      expect((req['headers'] as Map).keys.map((k)=>k.toString().toLowerCase()), isNot(contains(anyOf('cookie','authorization'))));
      return {
        'status': 200,
        'data': '''
          <article>
            <h1 class="am__title">Winter Art</h1>
            <time class="am__sub-info__date" datetime="2026-12-01"></time>
            <div class="am__body">
              <div class="_feature-article-body__paragraph"><div class="fab__paragraph"><p>Intro text</p></div></div>
              <div class="am__work">
                <div class="am__work__title"><a href="https://www.pixiv.net/artworks/2001">Snow</a></div>
                <img class="am__work__illust" src="https://i.pximg.net/img-master/2001.jpg" />
                <div class="am__work__user-name"><a href="https://www.pixiv.net/users/77">Painter</a></div>
                <img class="am__work__uesr-icon" src="https://i.pximg.net/user/77.jpg" />
              </div>
            </div>
          </article>
        ''',
      };
    };

    final cc = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'creatorCollections', 'parameters': {'id': '77'}},
        host: h.host,
      ) as Map,
    );
    expect((cc['records'] as List).single['id'], '555');

    // Search with collection URL routes directly to pixivCollection.
    final col = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'search',
          'parameters': {'query': 'https://www.pixiv.net/collections/555'},
        },
        host: h.host,
      ) as Map,
    );
    expect((col['records'] as List), hasLength(2));
    expect((col['records'] as List)[1]['contentType'], 'work');

    final articles = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'articles'},
        host: h.host,
      ) as Map,
    );
    final artRec = (articles['records'] as List).single as Map;
    expect(artRec['id'], '9999');
    expect(artRec['coverUrl'], 'https://i.pximg.net/c/1200x630/img-original/9999.png');
    expect(
      (artRec['coverResource'] as Map)['headers'],
      {'Referer': 'https://app-api.pixiv.net/'},
    );

    final article = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'article',
          'parameters': {'id': '9999', 'url': 'https://www.pixivision.net/zh/a/9999'},
        },
        host: h.host,
      ) as Map,
    );
    expect((article['article'] as Map)['title'], 'Winter Art');
    expect((article['items'] as List).single['id'], '2001');
  });


  test('list cards preserve media and policy fields, previews hydrate on open', () async {
    final source = sourceFile.readAsStringSync();
    final h = _PixivHarness()..login();
    final artist = {'id': 73, 'name': 'Artist', 'is_followed': true};
    final row = {
      'id': 99778, 'type': 'illust', 'user': artist,
      'page_count': 3, 'x_restrict': 2, 'illust_ai_type': 2,
      'tags': [{'name':'cat','translated_name':'猫'}],
      'total_bookmarks': 100, 'total_view': 240, 'is_bookmarked': true,
      'meta_pages': [
        for (final i in [0,1,2])
          {'image_urls': {'medium':'https://i.pximg.net/$i.jpg',
            'large':'https://i.pximg.net/$i-large.jpg',
            'original':'https://i.pximg.net/$i.png'}},
      ],
    };
    for (final path in ['/v1/illust/recommended', '/v1/user/following',
        '/v1/user/illusts', '/v2/illust/related', '/v1/illust/detail']) {
      h.handlers[path] = (_) => {'status':200, 'data':{
        'illusts':[row], 'illust':row,
        'user_previews':[{'user':artist,'illusts':[row]}],
        'next_url':'https://app-api.pixiv.net$path?offset=30',
      }};
    }
    Future<Map> read(String op, Map<String,dynamic> parameters, {Map<String,dynamic> config=const {}}) async =>
        await const PluginRuntime().execute(source:source,request:{
          'operation':op, 'parameters':parameters, 'config':config,
        },host:h.host) as Map;
    for (final op in ['browse','creatorWorks','related']) {
      final page = await read(op, {'id':'73','type':'manga'});
      final work = (page['items'] as List).single;
      expect(page['cursor']['raw'], contains('offset=30'));
      expect(work['assets'], hasLength(3));
      expect(work['assets'][2]['originalUrl'], endsWith('/2.png'));
      expect(work['stats']['bookmarks'], 100);
      expect(work['creator']['canonicalKey'],'pixiv:73');
      expect(work['isFavorite'],isTrue);
      expect(work['tags'][0]['translatedName'],'猫');
    }
    for (final config in [{'aiWorkPolicy':'hideAll'},{'hideRestrictedWorks':true}]) {
      expect((await read('browse',{},config:config))['items'],isEmpty);
    }
    final creators = await read('followingCreators',{'restrict':'private'});
    expect(h.requests.last['query']['restrict'], 'private');
    final cover = creators['creators'][0]['previewWorks'][0];
    expect(cover['assets'], hasLength(1));
    expect(cover['pageCount'],3);
    expect(cover['mediaComplete'],isFalse);
    expect(cover['isAiGenerated'],isTrue);
    expect(cover['rating'],'r18g');
    expect(cover['tags'][0]['name'],'cat');
    await read('followingCreators',{'id':'73','restrict':'private'});
    expect(h.requests.last['query']['restrict'], 'public');
    expect((await read('getWork',{'id':'99778'}))['assets'],hasLength(3));
    expect((await read('search',{'query':'99778'}))['items'][0]['assets'],hasLength(3));
    expect(h.requests,hasLength(9));
  });

  test('creator fields keep order and expose only public profile links', () async {
    final source = sourceFile.readAsStringSync();
    for (final visible in [true, false, null]) {
      final h = _PixivHarness()..login();
      h.handlers['/v1/user/detail'] = (_) => {
        'status': 200,
        'data': {
          'user': {'id': 42, 'name': 'Example'},
          'profile': {
            'region': 'Springfield',
            'job': '',
            'webpage': 'https://example.org',
            'twitter_account': 'example',
            'pawoo_url': 'https://example.org/p',
          },
          if (visible != null) 'profile_publicity': {'pawoo': visible},
        },
      };
      final result = await const PluginRuntime().execute(
        source: source,
        request: {'operation': 'creator', 'parameters': {'id': '42'}},
        host: h.host,
      ) as Map;
      final fields = (result['profileFields'] as List).cast<Map>();
      expect(fields.map((field) => field['value']), [
        '42', 'https://example.org', 'Springfield', 'example',
        if (visible == true) 'https://example.org/p',
      ]);
      expect(fields.map((field) => field['url']).whereType<String>(), [
        'https://example.org', if (visible == true) 'https://example.org/p',
      ]);
    }
  });
}
