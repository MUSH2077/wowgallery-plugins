// Run from host/client with WOWGALLERY_EXAMPLE pointing to plugins/jmcomic.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wowgallery/plugins/html_bridge.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

void main() {
  final root = Platform.environment['WOWGALLERY_EXAMPLE']!;
  final source = File('$root/main.dart').readAsStringSync();
  const cdn = 'https://cdn.18comic.ink/media';
  const logo = '$cdn/logo/new_logo.png';
  const album = '$cdn/albums/127.jpg';
  const thumb = '$cdn/albums/127_3x4.jpg';

  Future<Map> call(String html, [String operation = 'getWork']) async {
    return await const PluginRuntime(diagnostics: true).execute(
      source: source,
      request: {
        'operation': operation,
        'parameters': switch (operation) {
          'resolveMedia' => {'id': 'cover', 'workId': '127'},
          'search' => {'query': 'sample'},
          _ => {'id': '127'},
        },
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {};
        if (method == 'html') return extractHtml(args);
        if (method != 'http') throw StateError(method);
        expect(
          Uri.parse(args['url']).path,
          operation == 'search' ? '/search/photos' : '/album/127',
        );
        return {'status': 200, 'data': '$html<div id="book-name">Sample</div>'};
      },
    ) as Map;
  }

  String cover(Map work) =>
      work['assets'].single['thumbnailResource']['locator'];

  test(
    'album artwork wins over the site logo, including media refresh',
    () async {
      const html =
          '<meta property="og:image" content="$logo">'
          '<div class="cover-view"><a><img src="$album"></a></div>';
      expect(cover(await call(html)), album);
      expect((await call(html, 'resolveMedia'))['locator'], album);
    },
  );

  test('lazy thumbnail, full cover and original fallback keep their roles', () async {
    final list = await call(
      '<div class="thumb-overlay-albums"><a href="/album/127">'
          '<img data-original="$thumb" src="$logo"></a></div>',
      'search',
    );
    expect(cover(list['items'].single), thumb);
    expect(
      cover(
        await call(
          '<div class="cover-view"><img data-original="$album" src="$logo"></div>',
        ),
      ),
      album,
    );
    expect(
      cover(await call('<meta property="og:image" content="$album">')),
      album,
    );
  });

  test('invalid lazy image does not shadow a valid declared URL', () async {
    expect(
      cover(
        await call(
          '<div class="cover-view"><img data-original="https://example.org/no.jpg" src="$album"></div>',
        ),
      ),
      album,
    );
    final list = await call(
      '<div class="thumb-overlay-albums"><a href="/album/127">'
          '<img data-original="$logo" src="$thumb"></a></div>',
      'search',
    );
    expect(cover(list['items'].single), thumb);
  });

  test(
    'no borrowed cover from another album, the site or a reading page',
    () async {
      for (final value in [
        logo,
        '$cdn/photos/127/001.jpg',
        '$cdn/albums/1270.jpg',
        'https://example.org/127.jpg',
      ]) {
        final work = await call(
          '<meta property="og:image" content="$value">'
          '<div class="cover-view"><img src="$value"></div><img src="$album">',
        );
        expect(work['assets'], isEmpty);
      }
    },
  );

  test(
    '50-page tiled chapter batches MD5 into a single crypto RPC with matching bands',
    () async {
      final cryptoCalls = <Map>[];
      final names = [
        for (var i = 1; i <= 50; i++) i.toString().padLeft(5, '0'),
      ];
      final imgs = [
        for (final name in names)
          '<img id="album_photo_$name" data-original="$cdn/photos/500000/$name.jpg">',
      ].join();
      final pageArr = names.map((n) => '"$n.jpg"').join(',');
      final res = await const PluginRuntime(diagnostics: true).execute(
        source: source,
        request: {
          'operation': 'getWork',
          'parameters': {'id': '127:photo:500000'},
          'config': {},
        },
        host: (method, args) async {
          if (method == 'credentials') return {};
          if (method == 'sessionCache') {
            return args['action'] == 'get'
                ? {'hit': false, 'revision': 0}
                : {'ok': true};
          }
          if (method == 'html') return extractHtml(args);
          if (method == 'crypto') {
            cryptoCalls.add(Map.from(args));
            final texts = (args['texts'] as List).cast<String>();
            return {
              'values': [
                for (var i = 0; i < texts.length; i++)
                  '0000000000000000000000000000000${(i % 10)}',
              ],
            };
          }
          if (method != 'http') throw StateError(method);
          return {
            'status': 200,
            'data':
                '<title>Ch</title><script>var scramble_id = 220980; var page_arr = [$pageArr];</script>$imgs',
          };
        },
      ) as Map;
      expect(cryptoCalls.length, 1);
      expect(cryptoCalls.single['kind'], 'md5Batch');
      expect((cryptoCalls.single['texts'] as List).length, 50);
      final assets = (res['assets'] as List).cast<Map>();
      expect(assets.length, 50);
      for (var i = 0; i < 50; i++) {
        final expected = 2 * (1 + ('${i % 10}'.codeUnitAt(0)) % 8);
        expect(assets[i]['extensions']['verticalBands'], expected);
      }
    },
  );

  test('describe declares top-level sorts and listing forwards sort parameter', () async {
    final desc = await const PluginRuntime().execute(
      source: source,
      request: {'operation': 'describe', 'parameters': {}, 'config': {}},
      host: (_, __) async => {},
    ) as Map;
    final specs = (desc['browseSpecs'] as List).cast<Map>();
    final home = specs.singleWhere((s) => s['entry'] == 'home');
    expect((home['sorts'] as List).map((s) => s['value']), [
      'mr',
      'mv',
      'mp',
      'tf',
    ]);
    Map<String, dynamic>? seenQuery;
    await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'browse',
        'parameters': {'sort': 'mv'},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {};
        if (method == 'html') return extractHtml(args);
        seenQuery = Map<String, dynamic>.from(args['query'] as Map);
        return {'status': 200, 'data': '沒有找到'};
      },
    );
    expect(seenQuery?['o'], 'mv');
  });

  test('describe declares read-only comments and parses album comments', () async {
    final desc = await const PluginRuntime().execute(
      source: source,
      request: {'operation': 'describe', 'parameters': {}, 'config': {}},
      host: (_, __) async => {},
    ) as Map;
    expect(desc['operations'] as List, contains('comments'));
    expect((desc['commentFeed'] as Map)['readOnly'], isTrue);
    final res = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'comments',
        'parameters': {'id': '127:photo:500000'},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {};
        if (method == 'html') return extractHtml(args);
        expect(Uri.parse(args['url']).path, '/album/127');
        return {
          'status': 200,
          'data': '''
            <div class="timeline-content" id="comment_9">
              <div class="timeline-username">JMReader</div>
              <div class="timeline-date">2026-12-31</div>
              <p class="timeline-content-text">Awesome art</p>
            </div>
          ''',
        };
      },
    ) as Map;
    final comments = (res['comments'] as List).cast<Map>();
    expect(comments.length, 1);
    expect(comments.single['id'], 'comment_9');
    expect(comments.single['text'], 'Awesome art');
    expect((comments.single['author'] as Map)['name'], 'JMReader');

    final work = await call('''
      <div class="cover-view"><img src="$album"></div>
      <div class="comment-box" id="comment_11">
        <span class="user-name">ReaderTwo</span>
        <time>2026-12-30 14:20</time>
        <div class="comment-body">Nice linework</div>
      </div>
    ''');
    expect((work['stats'] as Map)['replies'], 1);
    final altRes = await const PluginRuntime().execute(
      source: source,
      request: {
        'operation': 'comments',
        'parameters': {'id': '127'},
        'config': {},
      },
      host: (method, args) async {
        if (method == 'credentials') return {};
        if (method == 'html') return extractHtml(args);
        return {
          'status': 200,
          'data': '''
            <div class="comment-box" id="comment_11">
              <span class="user-name">ReaderTwo</span>
              <time>2026-12-30 14:20</time>
              <div class="comment-body">Nice linework</div>
            </div>
          ''',
        };
      },
    ) as Map;
    final altComments = (altRes['comments'] as List).cast<Map>();
    expect(altComments.length, 1);
    expect(altComments.single['id'], 'comment_11');
    expect(altComments.single['text'], 'Nice linework');
    expect(altComments.single['postedAt'], '2026-12-30 14:20');
    expect((altComments.single['author'] as Map)['name'], 'ReaderTwo');
  });
}
