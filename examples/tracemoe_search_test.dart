// Run in the public host's client/ with WOWGALLERY_EXAMPLE set to the
// absolute path of plugins/tracemoe. Only synthetic host calls are accepted.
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
        'config': {if (mode != null) 'cutBorders': mode},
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

  for (final score in [0.64085, 0.8999, 0.90, 0.98906]) {
    test('keep scene and distinguish weak similarity $score', () async {
      final result = await search(
        data: {
          'error': '',
          'result': [
            {
              'anilist': 42,
              'episode': 3,
              'from': 12.3,
              'to': 14.1,
              'similarity': score,
            },
          ],
        },
      );
      final hit = (result['candidates'] as List).single;
      expect(hit['score']['value'], score);
      expect(
        hit['score']['label'].toString().contains('Low similarity'),
        score < 0.9,
      );
      expect(hit['scene']['episode'], '3');
      expect(uploads.single['url'], endsWith('cutBorders=0'));
    });
  }

  test('malformed credential never reaches upload', () async {
    for (final invalid in [
      ' ',
      ' key',
      'key ',
      'bad\nkey',
      'bad key',
      'bad\tkey',
      1,
    ]) {
      expect((await search(key: invalid))['code'], 'auth');
      expect(uploads, isEmpty);
    }
  });

  for (final mode in ['0', '1', '2']) {
    test('query $mode cannot switch mode or silently retry', () async {
      expect(
        (await search(key: 'fixture', mode: mode))['code'],
        'rate_limited',
      );
      expect(uploads.single['url'], endsWith('cutBorders=$mode'));
      expect(uploads.single['headers'], {'x-trace-key': 'fixture'});
    });
  }
}
