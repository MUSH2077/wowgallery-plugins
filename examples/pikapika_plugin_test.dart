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
          '/comics/$id' => {
            'comic': {'_id': id, 'title': 'Example'},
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
    final web = await call('beginAuth', {'method': 'web'});
    expect(web['kind'], 'webview');
    expect(web.containsKey('captureCookies'), isFalse);
    expect(web.containsKey('localStorage'), isFalse);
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
    'one native chapter identity across original books and web bookmarks',
    () async {
      const ref = {'id': 'web:$id'};
      store.addAll(connection);
      final plain = await call('getWork', ref);
      expect(plain['pageUrl'], 'https://manhuabika.com/comic/$id');
      expect(plain['extensions'], isNull);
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
}
