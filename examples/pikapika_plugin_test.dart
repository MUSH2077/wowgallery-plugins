// Run in host/client with WOWGALLERY_EXAMPLE pointing to plugins/pikapika.
// No WebView, real credentials, site content or live requests.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

void main() {
  final root = Platform.environment['WOWGALLERY_EXAMPLE']!;
  final source = File('$root/main.dart').readAsStringSync();
  const id = 'ab1234567890123456789012';
  const connection = {'apiKey': 'test-app', 'clientSecret': 'test-only'};
  const input = {'email': '  example-user ', 'password': ' test value '};
  final store = <String, dynamic>{};
  final calls = <String>[];
  var status = 200;
  var rejectProfile = false;
  setUp(() {
    status = 200;
    rejectProfile = false;
    calls.clear();
    store.clear();
  });

  Future<Map> call(String op, [Map<String, dynamic> params = const {}]) async {
    return await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {'operation': op, 'parameters': params, 'config': {}},
      host: (method, args) async {
        if (method == 'credentials') return {...store};
        if (method == 'sessionCache') {
          if (args['action'] == 'get') return {'hit': false, 'revision': 0};
          expect(args['key'], 'pages:$id:1');
          return {'ok': true};
        }
        if (method == 'secretWrite') {
          store[args['field']] = args['value'];
          return {'ok': true};
        }
        if (method == 'crypto') {
          return {'challenge': '0123456789abcdefghijklmnopqrstuvwxyz'};
        }
        if (method != 'http') throw StateError(method);
        final uri = Uri.parse(args['url'] as String);
        expect(uri.origin, 'https://picaapi.picacomic.com');
        expect(args['redirectPolicy'], 'reject');
        final headers = args['headers'] as Map;
        expect(headers['api-key'], connection['apiKey']);
        expect(headers['signature'], isNotEmpty);
        calls.add(uri.path);
        if (uri.path == '/auth/sign-in') {
          expect(headers.containsKey('authorization'), isFalse);
          expect(args['method'], 'POST');
          expect(args['data'], {
            'email': 'example-user',
            'password': input['password'],
          });
        } else {
          expect(headers['authorization'], 'test-session');
        }
        if (status != 200) return {'status': status};
        final data = switch (uri.path) {
          '/auth/sign-in' => {'token': 'test-session'},
          '/users/profile' => {
            'user': {'_id': rejectProfile ? '' : 'sample', 'name': 'Reader'},
          },
          '/comics/advanced-search' => {
            'comics': {
              'docs': [
                {
                  '_id': id,
                  'title': 'Example',
                  'thumb': {'path': 'jacket.png'},
                },
              ],
              'page': 1,
              'pages': 1,
            },
          },
          '/comics/$id' => {
            'comic': {
              '_id': id,
              'title': 'Example',
              'thumb': {'path': 'jacket.png'},
            },
          },
          '/comics/$id/order/1/pages' => {
            'ep': {'title': 'Chapter'},
            'pages': {
              'docs': [
                for (final index in [1, 2])
                  {
                    '_id': 'dc123456789012345678901$index',
                    'media': {'path': 'page$index.png'},
                  },
              ],
              'page': 1,
              'pages': 1,
            },
          },
          '/comics/$id/eps' => {
            'eps': {
              'docs': [
                {'order': 1, 'title': 'Chapter'},
              ],
              'page': 1,
              'pages': 1,
            },
          },
          _ => throw StateError('Unexpected path'),
        };
        return {
          'status': 200,
          'data': {'code': 200, 'data': data},
        };
      },
    ) as Map;
  }

  test('application settings and login state are independent', () async {
    final desc = await call('describe');
    final fields = desc['settings'] as List;
    expect(fields.map((f) => f['key']), unorderedEquals(connection.keys));
    expect(
      fields.every((f) => f['secret'] == true && f['group'] == 'connection'),
      isTrue,
    );
    expect(
      desc['auth']['credentialKeys'],
      unorderedEquals(['userId', 'authToken', 'accountName']),
    );
    expect((desc['auth']['methods'] as List).single['id'], 'api');
    expect((await call('beginAuth', {'method': 'web'}))['code'], 'unsupported');
    expect((await call('beginAuth'))['messageKey'], 'setup');
    expect(
      (await call('getWork', {'id': 'web:$id'}))['extensions']['readerSetup'],
      'connection',
    );
    expect((await call('search', {'query': 'example'}))['messageKey'], 'setup');
    for (final partial in [
      {},
      {'apiKey': 'test-app'},
      {'apiKey': 'bad key', 'clientSecret': 'x'},
    ]) {
      store
        ..clear()
        ..addAll(Map<String, dynamic>.from(partial));
      final form = await call('beginAuth', {'method': 'api'});
      expect(form['messageKey'], 'setup');
      expect(form.containsKey('fields'), isFalse);
      expect(
        (await call('completeAuth', {...input, ...connection}))['messageKey'],
        'setup',
      );
    }
    expect(calls, isEmpty);
  });

  test(
    'two fields only, password is transient and old token never goes to login',
    () async {
      store.addAll({...connection, 'authToken': 'previous', 'userId': 'old'});
      final form = await call('beginAuth', {'method': 'api'});
      final fields = form['fields'] as List;
      expect(form['kind'], 'form');
      expect(fields.map((f) => f['key']), ['email', 'password']);
      expect(fields.last['secret'], isTrue);
      expect(fields.every((f) => f['required'] == true), isTrue);
      final before = {...store};
      rejectProfile = true;
      expect((await call('completeAuth', input))['_error'], isNotNull);
      expect(store, before);
      rejectProfile = false;
      expect((await call('completeAuth', input))['ok'], isTrue);
      expect(store, {
        ...connection,
        'userId': 'sample',
        'accountName': 'Reader',
        'authToken': 'test-session',
      });
      expect(calls, [
        '/auth/sign-in',
        '/users/profile',
        '/auth/sign-in',
        '/users/profile',
      ]);
    },
  );

  test(
    'native search, link, cover and pages never request a web reader',
    () async {
      store.addAll(connection);
      expect((await call('beginAuth'))['kind'], 'form');
      expect((await call('completeAuth', input))['ok'], isTrue);
      final found = (await call('search', {
        'query': 'Example',
      }))['items'].single;
      expect(found['id'], id);
      expect(found['assets'].single['id'], 'cover');
      final linked = (await call('search', {
        'query': 'https://manhuabika.com/comic/$id',
      }))['items'].single;
      expect(linked['id'], 'web:$id');
      expect(linked['title'], 'Example');
      expect(
        linked['assets'].single['thumbnailResource']['locator'],
        endsWith('jacket.png'),
      );
      final chapter = linked['extensions']['chapters'].single['id'];
      final pages = await call('getWork', {'id': chapter});
      expect(pages['pageCount'], 2);
      expect(
        pages['assets'].first['thumbnailResource']['locator'],
        endsWith('page1.png'),
      );
      expect(calls, [
        '/auth/sign-in',
        '/users/profile',
        '/comics/advanced-search',
        '/comics/$id',
        '/comics/$id/eps',
        '/comics/$id/order/1/pages',
      ]);
      expect(store.containsKey('password'), isFalse);
    },
  );
  test(
    'one native chapter identity across original books and web bookmarks',
    () async {
      const ref = {'id': 'web:$id'};
      store.addAll(connection);
      final plain = await call('getWork', ref);
      expect(plain['pageUrl'], 'https://manhuabika.com/comic/$id');
      expect(plain['extensions'], {'readerSetup': 'account'});
      expect((await call('getWork', {'id': 'web:$id:1'}))['code'], 'query');
      expect(calls, isEmpty);
      store.addAll({'authToken': 'test-session', 'userId': 'sample'});
      final linked = await call('getWork', ref);
      expect(linked['id'], ref['id']);
      expect(linked['title'], 'Example');
      final direct = await call('getWork', {'id': id});
      expect(linked['extensions'], direct['extensions']);
      expect(linked['extensions']['chapters'].single['id'], '$id:1');
      status = 401;
      expect((await call('getWork', ref))['messageKey'], 'expired');
      expect(calls.length, 5);
      store.remove('authToken');
      expect((await call('getWork', ref)), plain);
      expect(calls.length, 5);
    },
  );

  test('uses randomHex and hmacSha256 without pkce, and batches multi-page eps', () async {
    final cryptoKinds = <String>[];
    final epsOrder = <int>[];
    store
      ..addAll(connection)
      ..addAll({'authToken': 'test-session', 'userId': 'sample'});
    final res = await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {
        'operation': 'getWork',
        'parameters': {'id': id},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {...store};
        if (method == 'crypto') {
          cryptoKinds.add('${args['kind']}');
          if (args['kind'] == 'randomHex') {
            return {'value': '0123456789abcdef0123456789abcdef'};
          }
          if (args['kind'] == 'hmacSha256') {
            return {'value': List.filled(64, 'a').join()};
          }
          throw StateError('Unexpected crypto kind ${args['kind']}');
        }
        if (method != 'http') throw StateError(method);
        final uri = Uri.parse(args['url'] as String);
        if (uri.path == '/comics/$id') {
          return {
            'status': 200,
            'data': {
              'code': 200,
              'data': {
                'comic': {
                  '_id': id,
                  'title': 'Batched',
                  'thumb': {'path': 'jacket.png'},
                },
              },
            },
          };
        }
        final page = int.parse(uri.queryParameters['page'] ?? '1');
        epsOrder.add(page);
        if (page > 1) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        return {
          'status': 200,
          'data': {
            'code': 200,
            'data': {
              'eps': {
                'docs': [
                  {'order': page, 'title': 'Ep $page'},
                ],
                'page': page,
                'pages': 5,
              },
            },
          },
        };
      },
    ) as Map;
    expect(cryptoKinds, isNot(contains('pkce')));
    expect(cryptoKinds, contains('randomHex'));
    expect(cryptoKinds, contains('hmacSha256'));
    expect(epsOrder.first, 1);
    expect(epsOrder.toSet(), {1, 2, 3, 4, 5});
    final chapters = (res['extensions']['chapters'] as List).cast<Map>();
    expect(chapters.map((c) => c['order']), [1, 2, 3, 4, 5]);
  });

  test('describe declares top-level sorts and search sends selected sort', () async {
    final desc = await const PluginRuntime().execute(
      source: source,
      request: {'operation': 'describe', 'parameters': {}, 'config': {}},
      host: (_, __) async => {},
    ) as Map;
    final specs = (desc['browseSpecs'] as List).cast<Map>();
    final home = specs.singleWhere((s) => s['entry'] == 'home');
    expect((home['sorts'] as List).map((s) => s['value']), [
      'dd',
      'da',
      'ld',
      'vd',
    ]);
    store
      ..addAll(connection)
      ..addAll({'authToken': 'test-session', 'userId': 'sample'});
    Map? seenBody;
    await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'search',
        'parameters': {'query': 'demo', 'sort': 'ld'},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {...store};
        if (method == 'crypto') {
          if (args['kind'] == 'randomHex') {
            return {'value': '0123456789abcdef0123456789abcdef'};
          }
          return {'value': List.filled(64, 'b').join()};
        }
        seenBody = args['data'] as Map?;
        return {
          'status': 200,
          'data': {
            'code': 200,
            'data': {
              'comics': {'docs': [], 'page': 1, 'pages': 1},
            },
          },
        };
      },
    );
    expect(seenBody?['s'], 'ld');
  });

  test('describe declares read-only threaded comments and fetches comments/replies', () async {
    final desc = await const PluginRuntime().execute(
      source: source,
      request: {'operation': 'describe', 'parameters': {}, 'config': {}},
      host: (_, __) async => {},
    ) as Map;
    expect(desc['operations'] as List, containsAll(['comments', 'commentReplies']));
    final feed = desc['commentFeed'] as Map;
    expect(feed['readOnly'], isTrue);
    expect(feed['threads'], isTrue);
    expect(feed['repliesOperation'], 'commentReplies');
    store
      ..addAll(connection)
      ..addAll({'authToken': 'test-session', 'userId': 'sample'});
    final res = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'comments',
        'parameters': {'id': 'web:$id'},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {...store};
        if (method == 'crypto') {
          if (args['kind'] == 'randomHex') {
            return {'value': '0123456789abcdef0123456789abcdef'};
          }
          return {'value': List.filled(64, 'c').join()};
        }
        final path = Uri.parse(args['url'] as String).path;
        expect(path, '/comics/$id/comments');
        return {
          'status': 200,
          'data': {
            'code': 200,
            'data': {
              'comments': {
                'docs': [
                  {
                    '_id': 'cc1234567890123456789012',
                    'content': 'Nice chapter!',
                    'created_at': '2026-12-31T08:00:00Z',
                    'likesCount': 7,
                    'commentsCount': 2,
                    'user': {
                      '_id': 'uu1234567890123456789012',
                      'name': 'PikaReader',
                      'avatar': {'path': 'av.jpg'},
                    },
                  },
                ],
                'page': 1,
                'pages': 2,
              },
            },
          },
        };
      },
    ) as Map;
    final comments = (res['comments'] as List).cast<Map>();
    expect(comments.length, 1);
    expect(comments.single['text'], 'Nice chapter!');
    expect((comments.single['stats'] as Map)['likes'], 7);
    expect(res['cursor'], {'page': 2});
  });
}
