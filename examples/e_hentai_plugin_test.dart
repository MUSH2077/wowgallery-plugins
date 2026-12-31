// Run from host/client with WOWGALLERY_EXAMPLE pointing to plugins/e-hentai.
// All host calls are synthetic fixtures.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wowgallery/plugins/html_bridge.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

void main() {
  final root = Platform.environment['WOWGALLERY_EXAMPLE']!;
  final source = File('$root/main.dart').readAsStringSync();

  test('describe declares category filter without fabricated remote sort', () async {
    final desc = await const PluginRuntime().execute(
      source: source,
      request: {'operation': 'describe', 'parameters': {}, 'config': {}},
      host: (_, __) async => {},
    ) as Map;
    final specs = (desc['browseSpecs'] as List).cast<Map>();
    expect(specs.any((s) => s['entry'] == 'home'), isTrue);
    expect(specs.any((s) => s['operation'] == 'search'), isTrue);
    for (final spec in specs) {
      expect(spec['sorts'], isNull);
      final filters = (spec['filters'] as List).cast<Map>();
      final group = filters.single;
      final children = (group['children'] as List).cast<Map>();
      expect(children.single['key'], 'category');
    }
    expect((desc['presentation'] as Map)['presets'], isNotEmpty);
  });

  test('browse passes f_cats filter and parses listing cursor', () async {
    Map<String, dynamic>? lastQuery;
    final res = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'browse',
        'parameters': {
          'filters': {'category': '1019'},
        },
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {};
        if (method == 'html') return extractHtml(args);
        if (method != 'http') throw StateError(method);
        lastQuery = Map<String, dynamic>.from(args['query'] as Map);
        return {
          'status': 200,
          'data': '''
            <table class="itg"><tr>
              <td><a href="https://e-hentai.org/g/12345/abcdef1234/"><div class="glink">Sample</div><img src="https://ehgt.org/t/12/34/sample.jpg"></a></td>
            </tr></table>
            <a id="dnext" href="https://e-hentai.org/?next=67890">Next</a>
          ''',
        };
      },
    ) as Map;
    expect(lastQuery?['f_cats'], '1019');
    expect((res['items'] as List).single['id'], '12345:abcdef1234');
    expect(res['cursor'], {'next': '67890'});
  });

  test('resolveMedia reloads once on non-443 H@H port then rejects', () async {
    final queries = <Map>[];
    final res = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'resolveMedia',
        'parameters': {'workId': '12345:abcdef1234:pages', 'id': 'abc12345:12345-1'},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {};
        if (method == 'html') return extractHtml(args);
        if (method != 'http') throw StateError(method);
        queries.add(Map.from(args['query'] as Map));
        return {
          'status': 200,
          'data':
              '<img id="img" src="https://node.hath.network:8443/h/abc/key.jpg">'
              '<a onclick="return nl(\'tok-1\')">Reload</a>',
        };
      },
    ) as Map;
    expect(queries.length, 2);
    expect(queries.last['nl'], 'tok-1');
    expect(res['messageKey'], 'node');
  });

  test('eh_guide Surface renders read-only view and filters by category', () async {
    final desc = await const PluginRuntime().execute(
      source: source,
      request: {'operation': 'describe', 'parameters': {}, 'config': {}},
      host: (_, __) async => {},
    ) as Map;
    expect((desc['operations'] as List), containsAll(['renderSurface', 'onAction']));
    expect(((desc['presentation'] as Map)['surfaces'] as Map)['guide'], 'eh_guide');

    final view = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'renderSurface',
        'parameters': {'surfaceId': 'eh_guide'},
        'config': {},
      },
      host: (_, __) async => {},
    ) as Map;
    expect(view['schemaVersion'], 1);
    expect((view['layout'] as Map)['body'], isNotEmpty);

    final acted = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'onAction',
        'parameters': {
          'surfaceId': 'eh_guide',
          'event': 'select_category',
          'payload': {'value': '1019'},
        },
        'config': {},
      },
      host: (_, __) async => {},
    ) as Map;
    expect(acted['ok'], isTrue);
    expect((acted['state'] as Map)['category'], '1019');
  });

  test('describe declares read-only comments and parses gallery comments', () async {
    final desc = await const PluginRuntime().execute(
      source: source,
      request: {'operation': 'describe', 'parameters': {}, 'config': {}},
      host: (_, __) async => {},
    ) as Map;
    expect(desc['operations'] as List, contains('comments'));
    expect((desc['commentFeed'] as Map)['readOnly'], isTrue);
    final actions = (desc['actions'] as List).cast<Map>();
    expect(actions.any((a) => a['id'] == 'comments' && a['page'] == true), isTrue);

    final res = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'comments',
        'parameters': {'id': '12345:abcdef1234:pages'},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {};
        if (method == 'html') return extractHtml(args);
        return {
          'status': 200,
          'data': '''
            <div id="cdiv">
              <div class="c1">
                <a name="c101"></a>
                <div class="c3">Posted on 31 December 2026, 10:00 by <a href="https://e-hentai.org/u/1">ReaderA</a></div>
                <div class="c5"><span>+12</span></div>
                <div class="c6">Great gallery!</div>
              </div>
            </div>
          ''',
        };
      },
    ) as Map;
    final comments = (res['comments'] as List).cast<Map>();
    expect(comments.length, 1);
    expect(comments.single['id'], 'c101');
    expect(comments.single['text'], 'Great gallery!');
    expect((comments.single['author'] as Map)['name'], 'ReaderA');
    expect((comments.single['stats'] as Map)['score'], 12);
  });
}
