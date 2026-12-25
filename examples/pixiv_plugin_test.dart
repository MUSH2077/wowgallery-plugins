// Offline regression suite for plugins/pixiv 1.6.0 (Zero-secret BYO OAuth + mediaMirrors).
// Set WOWGALLERY_EXAMPLE to the absolute path of plugins/pixiv.
// Only synthetic host calls are accepted; zero live network requests and zero real secrets.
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

  void configureOAuth({
    String id = 'synthetic_client_id_01',
    String secret = 'synthetic_client_secret_example_01',
    String hash = 'synthetic_hash_secret_example_01',
  }) {
    secrets['oauthClientId'] = id;
    secrets['oauthClientSecret'] = secret;
    secrets['oauthHashSecret'] = hash;
  }

  void login({bool premium = false}) {
    configureOAuth();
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

  test('manifest & bundle contain zero hardcoded OAuth secrets and declare mediaMirrors', () async {
    final raw = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
    final manifest = PluginManifest.fromJson(raw);
    expect(manifest.id, 'pixiv');
    expect(manifest.publisher, 'wowgallery.sites');
    expect(manifest.version, '1.6.0');
    expect(manifest.domainSlots.map((s) => s.id), ['mediaMirrors']);
    expect(manifest.requiredHostCapabilities, containsAll([
      'http.userConfiguredDomains',
      'auth.methods',
      'auth.atomicSession',
      'auth.publicReads',
    ]));

    final source = sourceFile.readAsStringSync();
    // Must pass sign_catalog.ps1 zero-embedded-secret guard cleanly.
    expect(
      RegExp(r"""['"]client_secret['"]\s*:\s*['"][a-zA-Z0-9_-]{8,}""").hasMatch(source),
      isFalse,
    );
    expect(source, isNot(contains('MOBrBDS')));
    expect(source, isNot(contains('lsACyCD')));
    expect(source, isNot(contains('28c1fdd')));

    const runtime = PluginRuntime();
    final h = _PixivHarness();
    final desc = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'describe', 'validateOnly': true},
        host: h.host,
      ) as Map,
    );
    expect((desc['auth'] as Map)['methods'], hasLength(2));
    expect((desc['settings'] as List).map((s) => (s as Map)['key']), containsAll([
      'oauthConfigJson',
      'oauthClientId',
      'oauthClientSecret',
      'oauthHashSecret',
      'refreshToken',
    ]));
  });

  test('BYO OAuth config import, PKCE webview flow, and one-step refresh_token exchange', () async {
    const runtime = PluginRuntime();
    final source = sourceFile.readAsStringSync();
    final h = _PixivHarness();

    // 1. WebView login without OAuth config fails cleanly with oauthConfigRequired.
    final missing = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'beginAuth', 'parameters': {'method': 'webview'}},
        host: h.host,
      ) as Map,
    );
    expect(missing['messageKey'], 'oauthConfigRequired');
    expect(missing['code'], 'input');

    // 2. Config form method returns declarative secret fields.
    final form = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'beginAuth', 'parameters': {'method': 'config'}},
        host: h.host,
      ) as Map,
    );
    expect(form['kind'], 'form');
    expect((form['fields'] as List).map((f) => (f as Map)['key']), contains('oauthConfigJson'));

    // 3. Import OAuth JSON without refresh_token commits client params cleanly.
    final savedCfg = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {
          'operation': 'completeAuth',
          'parameters': {
            'oauthConfigJson': jsonEncode({
              'client_id': 'synthetic_cid_123',
              'client_secret': 'synthetic_csec_example_456',
              'hash_secret': 'synthetic_hsec_example_789',
            }),
          },
        },
        host: h.host,
      ) as Map,
    );
    expect(savedCfg['ok'], isTrue);
    expect(savedCfg['noticeKey'], 'oauthConfigSavedSignInNext');
    expect(h.secrets['oauthClientId'], 'synthetic_cid_123');
    expect(h.secrets['oauthClientSecret'], 'synthetic_csec_example_456');
    expect(h.secrets['oauthHashSecret'], 'synthetic_hsec_example_789');

    // 4. Now PKCE webview beginAuth succeeds!
    final webview = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'beginAuth', 'parameters': {'method': 'webview'}},
        host: h.host,
      ) as Map,
    );
    expect(webview['kind'], 'webview');
    expect(webview['callbackScheme'], 'pixiv');
    expect(webview['callbackHost'], 'account');

    // 5. Exchange authorization code using user-configured client params & hash.
    final expectedHash = md5
        .convert(utf8.encode('2026-12-25T12:00:00+00:00synthetic_hsec_example_789'))
        .toString();
    h.handlers['oauth.secure.pixiv.net/auth/token'] = (req) {
      final data = req['data'] as Map;
      final headers = req['headers'] as Map;
      expect(data['client_id'], 'synthetic_cid_123');
      expect(data['client_secret'], 'synthetic_csec_example_456');
      expect(headers['X-Client-Hash'], expectedHash);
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
    expect(h.secrets['userId'], '99999');
    expect(h.secrets['accountTier'], 'premium');

    // 6. One-step JSON import with refresh_token logs in immediately.
    final h2 = _PixivHarness();
    h2.handlers['oauth.secure.pixiv.net/auth/token'] = (req) {
      final data = req['data'] as Map;
      expect(data['grant_type'], 'refresh_token');
      expect(data['refresh_token'], 'synthetic_rt_one_step');
      return {
        'status': 200,
        'data': {
          'access_token': 'synthetic_at_002',
          'refresh_token': 'synthetic_rt_002',
          'expires_in': 3600,
          'user': {'id': '77777', 'name': 'OneStepUser', 'is_premium': false},
        },
      };
    };
    final oneStep = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {
          'operation': 'completeAuth',
          'parameters': {
            'oauthConfigJson': jsonEncode({
              'client_id': 'synthetic_cid_123',
              'client_secret': 'synthetic_csec_example_456',
              'hash_secret': 'synthetic_hsec_example_789',
              'refresh_token': 'synthetic_rt_one_step',
            }),
          },
        },
        host: h2.host,
      ) as Map,
    );
    expect(oneStep['ok'], isTrue);
    expect(h2.secrets['accessToken'], 'synthetic_at_002');
    expect(h2.secrets['accountName'], 'OneStepUser');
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
