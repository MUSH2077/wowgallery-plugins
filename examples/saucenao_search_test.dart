// Run in the public host's client/ with WOWGALLERY_EXAMPLE set to the
// absolute path of plugins/saucenao. Only synthetic host calls are accepted.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

void main() {
  final root = Platform.environment['WOWGALLERY_EXAMPLE']!;
  final source = File('$root/main.dart').readAsStringSync();
  final uploads = <Map>[];
  setUp(uploads.clear);

  Future<Map> search({Object? key, Object? mode, Object? data}) async {
    final result = await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {
        'operation': 'imageSearch',
        'parameters': {'inputHandle': 'synthetic', 'attemptId': 'one'},
        'config': {if (mode != null) 'mode': mode},
      },
      host: (op, args) async {
        if (op == 'credentials') return {if (key != null) 'apiKey': key};
        if (op != 'imageUpload') throw StateError('Unexpected call $op');
        uploads.add(args);
        return {'status': data == null ? 429 : 200, 'data': data};
      },
    );
    return result as Map;
  }

  for (final mode in ['auto', 'api']) {
    test('$mode never uploads with a malformed credential', () async {
      for (final key in [
        1,
        ' ',
        ' key',
        'key ',
        'bad\nkey',
        'bad key',
        'bad\tkey',
      ]) {
        expect((await search(key: key, mode: mode))['code'], 'auth');
        expect(uploads, isEmpty);
      }
    });

    test('$mode keeps API traffic on the requested route', () async {
      expect(
        (await search(key: 'fixture', mode: mode))['code'],
        'rate_limited',
      );
      expect(uploads.single['fields']['api_key'], 'fixture');
      expect(uploads.single['responseType'], 'json');
    });
  }
  test('anonymous never forwards even a malformed stored credential', () async {
    await search(key: 'bad\nkey', mode: 'anonymous');
    expect(uploads.single['fields'], {'hide': '3'});
    expect(uploads.single['responseType'], 'text');
  });
  test('empty credential preserves default web selection', () async {
    await search(key: '');
    expect(uploads.single['fields'], {'hide': '3'});
  });
  test('reject malformed mode without sending the image', () async {
    expect((await search(mode: 'unknown'))['code'], 'query');
    expect(uploads, isEmpty);
  });
}
