// Offline regression suite for plugins/pixiv-web (P1 zero-secret Web Ajax).
// Set WOWGALLERY_EXAMPLE to the absolute path of plugins/pixiv-web.
// Only synthetic host calls are accepted; zero live network requests.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

class _PixivWebHarness {
  final secrets = <String, String>{};
  final requests = <Map<String, dynamic>>[];
  final handlers = <String, Map<String, dynamic> Function(Map<String, dynamic>)>{};

  void login({String userId = '12345', String csrf = '0123456789abcdef0123456789abcdef'}) {
    secrets['authToken'] = jsonEncode({'PHPSESSID': '${userId}_syntheticToken'});
    secrets['userId'] = userId;
    secrets['csrfToken'] = csrf;
    secrets['accountName'] = 'SyntheticUser';
  }

  Future<Object?> host(String op, Map<String, dynamic> args) async {
    if (op == 'credentials') return {...secrets};
    if (op == 'secretWrite') {
      secrets['${args['field']}'] = '${args['value']}';
      return {'ok': true};
    }
    if (op == 'http') {
      requests.add(Map<String, dynamic>.from(args));
      final uri = Uri.parse('${args['url']}');
      expect(uri.host, 'www.pixiv.net');
      expect(args['redirectPolicy'], 'reject');
      final handler = handlers[uri.path];
      if (handler != null) return handler(args);
      return {'status': 404, 'data': {'error': true}, 'headers': <String, String>{}};
    }
    throw StateError('Unexpected host op: $op');
  }
}

void main() {
  final dir = Platform.environment['WOWGALLERY_EXAMPLE'];
  if (dir == null || dir.isEmpty) {
    throw StateError('Set WOWGALLERY_EXAMPLE to the absolute plugins/pixiv-web directory.');
  }
  final manifestFile = File('$dir/manifest.json');
  final sourceFile = File('$dir/main.dart');

  test('manifest satisfies public wowgallery.sites contract with zero client_secret', () {
    final raw = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
    final manifest = PluginManifest.fromJson(raw);
    expect(manifest.id, 'pixiv-web');
    expect(manifest.publisher, 'wowgallery.sites');
    expect(manifest.version, '0.1.0');
    expect(manifest.domains, ['www.pixiv.net', 'accounts.pixiv.net', '*.pximg.net']);
    final source = sourceFile.readAsStringSync();
    expect(source, isNot(contains('client_secret')));
    expect(source, isNot(contains('PixivAndroidApp')));
  });

  test('anonymous ranking browse parses works and enforces AI / R-18 config filters', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    h.handlers['/ranking.php'] = (_) => {
      'status': 200,
      'data': {
        'contents': [
          {
            'illust_id': 1001,
            'title': 'Normal Art',
            'user_id': 11,
            'user_name': 'ArtistA',
            'url': 'https://i.pximg.net/c/240x480/img-master/img/1001_p0_master1200.jpg',
            'tags': ['landscape'],
            'illust_page_count': '1',
            'illust_ai_type': 1,
            'illust_content_type': {'sexual': 0},
          },
          {
            'illust_id': 1002,
            'title': 'AI Art',
            'user_id': 12,
            'user_name': 'ArtistB',
            'url': 'https://i.pximg.net/c/240x480/img-master/img/1002_p0_master1200.jpg',
            'tags': ['ai'],
            'illust_page_count': '1',
            'illust_ai_type': 2,
            'illust_content_type': {'sexual': 0},
          },
          {
            'illust_id': 1003,
            'title': 'Restricted Art',
            'user_id': 13,
            'user_name': 'ArtistC',
            'url': 'https://i.pximg.net/c/240x480/img-master/img/1003_p0_master1200.jpg',
            'tags': ['r18'],
            'illust_page_count': '1',
            'illust_ai_type': 1,
            'illust_content_type': {'sexual': 1},
          },
        ],
        'next': 2,
      },
    };
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'browse',
          'parameters': {'entry': 'ranking'},
          'config': {'aiWorkPolicy': 'hideAll', 'hideRestrictedWorks': true},
        },
        host: h.host,
      ) as Map,
    );
    final items = (res['items'] as List).cast<Map>();
    expect(items, hasLength(1));
    expect(items.single['id'], '1001');
    expect(res['cursor'], {'page': 2});
  });

  test('getWork and resolveMedia validate pximg URLs and return multi-page assets', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    h.handlers['/ajax/illust/2001'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'id': '2001',
          'title': 'Multi Page',
          'description': 'Hello',
          'userId': '77',
          'userName': 'Painter',
          'xRestrict': 0,
          'aiType': 1,
          'pageCount': 2,
          'urls': {
            'thumb': 'https://i.pximg.net/c/250x250_80_a2/img-master/img/2001_p0.jpg',
            'regular': 'https://i.pximg.net/img-master/img/2001_p0_master1200.jpg',
            'original': 'https://i.pximg.net/img-original/img/2001_p0.png',
          },
          'tags': {'tags': [{'tag': 'original'}]},
        },
      },
    };
    h.handlers['/ajax/illust/2001/pages'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': [
          {
            'urls': {
              'thumb_mini': 'https://i.pximg.net/c/128x128/2001_p0.jpg',
              'regular': 'https://i.pximg.net/img-master/2001_p0.jpg',
              'original': 'https://i.pximg.net/img-original/2001_p0.png',
            },
            'width': 1200,
            'height': 1600,
          },
          {
            'urls': {
              'thumb_mini': 'https://i.pximg.net/c/128x128/2001_p1.jpg',
              'regular': 'https://i.pximg.net/img-master/2001_p1.jpg',
              'original': 'https://i.pximg.net/img-original/2001_p1.png',
            },
            'width': 1200,
            'height': 1600,
          },
        ],
      },
    };
    final work = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'getWork', 'parameters': {'id': '2001'}},
        host: h.host,
      ) as Map,
    );
    expect((work['assets'] as List), hasLength(2));
    final media = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'resolveMedia',
          'parameters': {'workId': '2001', 'assetId': '2001_p1', 'quality': 'original'},
        },
        host: h.host,
      ) as Map,
    );
    expect(media['locator'], 'https://i.pximg.net/img-original/2001_p1.png');
    expect(media['mimeType'], 'image/png');
    expect((media['headers'] as Map)['Referer'], 'https://www.pixiv.net/');
  });

  test('completeAuth filters non-whitelisted cookies and extracts userId and csrfToken', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    h.handlers['/ajax/user/extra'] = (_) => {
      'status': 200,
      'data': {'error': false, 'body': {'is_premium': false}},
    };
    h.handlers['/'] = (_) => {
      'status': 200,
      'data': '<meta name="global-data" content="{&quot;token&quot;:&quot;abcdef0123456789abcdef0123456789&quot;}">',
    };
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'completeAuth',
          'parameters': {
            'cookie': 'PHPSESSID=88888_demoSession; evil=drop; device_token=dev1',
          },
        },
        host: h.host,
      ) as Map,
    );
    expect(res['ok'], isTrue);
    expect(res['userId'], '88888');
    final saved = jsonDecode(h.secrets['authToken']!) as Map<String, dynamic>;
    expect(saved['PHPSESSID'], '88888_demoSession');
    expect(saved['device_token'], 'dev1');
    expect(saved.containsKey('evil'), isFalse);
    expect(h.secrets['csrfToken'], 'abcdef0123456789abcdef0123456789');
  });

  test('authenticated entries require login and favorite sends x-csrf-token', () async {
    const runtime = PluginRuntime();
    final anon = _PixivWebHarness();
    final unauth = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'browse', 'parameters': {'entry': 'following'}},
        host: anon.host,
      ) as Map,
    );
    expect(unauth['code'], 'auth');

    final h = _PixivWebHarness()..login();
    h.handlers['/ajax/illusts/bookmarks/add'] = (req) {
      expect((req['headers'] as Map)['x-csrf-token'], '0123456789abcdef0123456789abcdef');
      return {'status': 200, 'data': {'error': false, 'body': {'last_bookmark_id': '999'}}};
    };
    final fav = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'favorite', 'parameters': {'id': '2001', 'value': true}},
        host: h.host,
      ) as Map,
    );
    expect(fav['ok'], isTrue);
    expect(fav['favorited'], isTrue);
  });
}
