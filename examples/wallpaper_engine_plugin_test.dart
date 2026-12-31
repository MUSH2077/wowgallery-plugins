// Run in the host's client/ with WOWGALLERY_EXAMPLE set to the absolute path
// of plugins/wallpaper-engine. All host calls are synthetic fixtures.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

void main() {
  final root = Platform.environment['WOWGALLERY_EXAMPLE']!;
  final source = File('$root/main.dart').readAsStringSync();

  String ssrHtml({
    required String sort,
    required int page,
    int? days,
    required List<Map<String, dynamic>> results,
    int totalPages = 2,
  }) {
    final queryData = jsonEncode({
      'queries': [
        {
          'queryKey': [
            'workshop_browse',
            {
              'appid': 431960,
              'browse_sort': sort,
              'page': page,
              if (days != null) 'trend_days': days,
            },
          ],
          'state': {
            'data': {
              'eresult': 1,
              'total_pages': totalPages,
              'results': results,
              'creator_player_link_details': [
                {
                  'public_data': {
                    'steamid': '76561198000000001',
                    'persona_name': 'Alice',
                  },
                },
              ],
            },
          },
        },
      ],
    });
    final payload = jsonEncode({'renderContext': {'queryData': queryData}});
    return '<html><script id="valve-ssr-data">$payload</script></html>';
  }

  test('browse falls back to Valve SSR JSON when signed out', () async {
    final result = await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {
        'operation': 'browse',
        'parameters': {'entry': 'video', 'sort': 'trend', 'period': '7'},
        'config': {},
      },
      host: (op, args) async {
        if (op == 'credentials') return {};
        if (op == 'http') {
          expect(args['url'], 'https://steamcommunity.com/workshop/browse/');
          return {
            'status': 200,
            'data': ssrHtml(
              sort: 'trend',
              page: 1,
              days: 7,
              results: [
                {
                  'consumer_appid': 431960,
                  'publishedfileid': '123456789',
                  'creator': '76561198000000001',
                  'title': 'Neon Rain',
                  'short_description': 'Looping rain scene',
                  'preview_url': 'https://images.steamusercontent.com/ugc/1/preview.jpg',
                  'file_size': 12345678,
                  'time_updated': 1700000000,
                  'tags': [
                    {'tag': 'Video'},
                    {'tag': 'Everyone'},
                  ],
                },
                {
                  'consumer_appid': 999999,
                  'publishedfileid': '999',
                  'title': 'Wrong App',
                },
              ],
            ),
          };
        }
        throw StateError('Unexpected host call: $op');
      },
    ) as Map;

    final items = result['items'] as List;
    expect(items, hasLength(1));
    final item = items.single as Map;
    expect(item['id'], '123456789');
    expect(item['title'], 'Neon Rain');
    expect(item['mediaType'], 'video');
    expect((item['creator'] as Map)['name'], 'Alice');
    expect(
      ((item['assets'] as List).single as Map)['originalUrl'],
      'steamworkshop:video:123456789',
    );
    expect(result['cursor'], {'page': 2});
  });

  test('mobileOnly routes strictly through steamWorkshop CM query', () async {
    String? calledAction;
    final result = await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {
        'operation': 'search',
        'parameters': {'query': 'rain', 'mobileOnly': true, 'sort': 'mostupvotes'},
        'config': {},
      },
      host: (op, args) async {
        if (op == 'credentials') return {};
        if (op == 'steamWorkshop') {
          calledAction = '${args['action']}';
          expect(args['mobileOnly'], isTrue);
          return {
            'total_pages': 1,
            'results': [
              {
                'consumer_appid': 431960,
                'publishedfileid': '555666',
                'title': 'Mobile Web Clock',
                'tags': [
                  {'tag': 'Web'},
                ],
              },
            ],
          };
        }
        throw StateError('Unexpected call: $op');
      },
    ) as Map;
    expect(calledAction, 'query');
    final item = (result['items'] as List).single as Map;
    expect(item['id'], '555666');
    expect(item['badgeKey'], 'typeWeb');
  });

  test('QR auth stores only username/refreshToken/accountName/userId', () async {
    final written = <String, String>{};
    final begin = await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {'operation': 'beginAuth', 'parameters': {'method': 'qr'}},
      host: (op, args) async {
        if (op != 'steamWorkshop') throw StateError('Unexpected $op');
        if (args['action'] == 'authBeginQr') {
          return {'sessionId': 's1', 'status': 'connecting'};
        }
        return {
          'sessionId': 's1',
          'status': 'qr',
          'challengeUrl': 'https://s.team/q/1/2',
        };
      },
    ) as Map;
    expect(begin['kind'], 'qr');
    expect(begin['url'], 'https://s.team/q/1/2');

    final done = await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {
        'operation': 'completeAuth',
        'parameters': {'method': 'qr', 'sessionId': 's1'},
      },
      host: (op, args) async {
        if (op == 'steamWorkshop') {
          return {
            'status': 'ready',
            'accountName': 'alice',
            'refreshToken': 'tok_123',
            'steamId': '76561198000000001',
            'ownsWallpaperEngine': true,
          };
        }
        if (op == 'secretWrite') {
          written['${args['field']}'] = '${args['value']}';
          return {'ok': true};
        }
        throw StateError('Unexpected $op');
      },
    ) as Map;
    expect(done['ok'], isTrue);
    expect(written, {
      'username': 'alice',
      'refreshToken': 'tok_123',
      'accountName': 'alice',
      'userId': '76561198000000001',
    });
  });

  test('download requires signed-in Steam account', () async {
    final result = await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {
        'operation': 'downloadWorkshop',
        'parameters': {'id': '123456789', 'kind': 'video'},
      },
      host: (op, args) async {
        if (op == 'credentials') return {};
        throw StateError('Should not invoke $op without login');
      },
    ) as Map;
    expect(result['code'], 'auth');
    expect(result['messageKey'], 'loginRequired');
  });
}
