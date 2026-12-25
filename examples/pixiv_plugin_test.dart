// Offline regression suite for plugins/pixiv 1.6.1 (built-in WebView PKCE + mediaMirrors).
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
    expect(manifest.version, '1.6.1');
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
}
