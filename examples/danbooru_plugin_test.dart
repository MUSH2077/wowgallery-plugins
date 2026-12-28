// Run from the host client with WOWGALLERY_EXAMPLE pointing to plugins/danbooru.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

void main() {
  final directory = Platform.environment['WOWGALLERY_EXAMPLE']!;
  final source = File('$directory/main.dart').readAsStringSync();

  Future<Map> readPage(
    String operation,
    Map<String, dynamic> parameters,
    String path,
    List<Map> rows,
  ) async {
    return await const PluginRuntime().execute(
      source: source,
      request: {'operation': operation, 'parameters': parameters},
      host: (op, args) async {
        if (op == 'credentials') return <String, dynamic>{};
        if (op != 'http') throw StateError(op);
        final uri = Uri.parse(args['url'] as String);
        expect(uri.path, path);
        expect(args['method'], 'GET');
        return {
          'status': 200,
          'data': uri.queryParameters['limit'] == '2' ? [] : rows,
        };
      },
    ) as Map;
  }

  test('pool pages keep old cursor order and emit each new ID once', () async {
    final page = await readPage(
      'postPools',
      {
        'id': '42',
        'cursor': {
          'postId': '42',
          'nextPage': 2,
          'seenIds': ['2', '2', '1'],
        },
      },
      '/pools.json',
      [
        for (var i = 0; i < 30; i++) {'id': i % 4 + 1, 'name': 'pool$i'},
      ],
    );
    expect((page['records'] as List).map((r) => r['id']), ['3', '4']);
    expect(page['cursor'], {
      'postId': '42',
      'nextPage': 3,
      'seenIds': ['2', '2', '1', '3', '4'],
    });
  });

  test('duplicate aliases keep the cursor for a full raw page', () async {
    final page = await readPage(
      'tagAliases',
      {'query': 'blue'},
      '/tag_aliases.json',
      [
        for (var i = 0; i < 30; i++)
          {
            'status': 'active',
            'antecedent_name': 'alias${i % 2}',
            'consequent_name': 'blue',
          },
      ],
    );
    expect(page['tags'], [
      {'name': 'alias0'},
      {'name': 'alias1'},
    ]);
    expect(page['cursor'], {'nextPage': 2});
  });
}
