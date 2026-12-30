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
}
