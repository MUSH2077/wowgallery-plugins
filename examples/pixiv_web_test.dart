// Offline regression suite for plugins/pixiv-web 0.3.1 (host-aligned full parity).
// Set WOWGALLERY_EXAMPLE to the absolute path of plugins/pixiv-web.
// Only synthetic host calls are accepted; zero live network requests.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_plugin_sdk/source_plugin_sdk.dart';
import 'package:wowgallery/plugins/html_bridge.dart';
import 'package:wowgallery/plugins/plugin_runtime.dart';

class _PixivWebHarness {
  final secrets = <String, String>{};
  final requests = <Map<String, dynamic>>[];
  final handlers =
      <String, Map<String, dynamic> Function(Map<String, dynamic>)>{};

  void login({
    String userId = '12345',
    String csrf = '0123456789abcdef0123456789abcdef',
    bool premium = false,
  }) {
    secrets['authToken'] = jsonEncode({'PHPSESSID': '${userId}_syntheticToken'});
    secrets['userId'] = userId;
    secrets['csrfToken'] = csrf;
    secrets['accountName'] = 'SyntheticUser';
    secrets['accountTier'] = premium ? 'premium' : 'free';
  }

  Future<Object?> host(String op, Map<String, dynamic> args) async {
    if (op == 'credentials') return {...secrets};
    if (op == 'secretWrite') {
      secrets['${args['field']}'] = '${args['value']}';
      return {'ok': true};
    }
    if (op == 'html') {
      return extractHtml(args);
    }
    if (op == 'crypto') {
      if (args['kind'] == 'md5') {
        return {
          'value': md5.convert(utf8.encode('${args['text'] ?? ''}')).toString(),
        };
      }
      throw StateError('Unexpected crypto kind: ${args['kind']}');
    }
    if (op == 'http') {
      requests.add(Map<String, dynamic>.from(args));
      final uri = Uri.parse('${args['url']}');
      expect(
        ['www.pixiv.net', 'www.pixivision.net'],
        contains(uri.host),
        reason: 'Unexpected host ${uri.host}',
      );
      expect(args['redirectPolicy'], 'reject');
      final key = '${uri.host}${uri.path}';
      final handler = handlers[key] ?? handlers[uri.path];
      if (handler != null) return handler(args);
      return {
        'status': 404,
        'data': {'error': true},
        'headers': <String, String>{},
      };
    }
    throw StateError('Unexpected host op: $op');
  }
}

Map<String, dynamic> _workSummary(
  String id, {
  String title = 'Artwork',
  String userId = '77',
  String userName = 'Painter',
  int xRestrict = 0,
  int aiType = 1,
}) => {
  'id': id,
  'title': title,
  'userId': userId,
  'userName': userName,
  'xRestrict': xRestrict,
  'aiType': aiType,
  'pageCount': 1,
  'url': 'https://i.pximg.net/c/250x250_80_a2/img-master/img/${id}_p0.jpg',
  'urls': {
    'thumb': 'https://i.pximg.net/c/250x250_80_a2/img-master/img/${id}_p0.jpg',
    'regular': 'https://i.pximg.net/img-master/img/${id}_p0_master1200.jpg',
    'original': 'https://i.pximg.net/img-original/img/${id}_p0.png',
  },
  'tags': ['original', 'sky'],
};

void main() {
  final dir = Platform.environment['WOWGALLERY_EXAMPLE'];
  if (dir == null || dir.isEmpty) {
    throw StateError(
      'Set WOWGALLERY_EXAMPLE to the absolute plugins/pixiv-web directory.',
    );
  }
  final manifestFile = File('$dir/manifest.json');
  final sourceFile = File('$dir/main.dart');

  test('manifest & describe achieve 1:1 feature parity with zero client_secret', () async {
    final raw = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
    final manifest = PluginManifest.fromJson(raw);
    expect(manifest.id, 'pixiv-web');
    expect(manifest.publisher, 'wowgallery.sites');
    expect(manifest.version, '0.3.1');
    expect(manifest.domainSlots.map((s) => s.id), ['mediaMirrors']);
    expect(
      manifest.requiredHostCapabilities,
      contains('auth.webviewAutoComplete'),
    );
    expect(
      manifest.domains,
      ['www.pixiv.net', 'accounts.pixiv.net', '*.pximg.net', 'www.pixivision.net'],
    );
    final source = sourceFile.readAsStringSync();
    expect(source, isNot(contains('client_secret')));
    expect(source, isNot(contains('PixivAndroidApp')));

    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    final descRaw = Map<String, dynamic>.from(
      await runtime.execute(
        source: source,
        request: {'operation': 'describe'},
        host: h.host,
      ) as Map,
    );
    final desc = SourceDescription.fromJson(descRaw);
    expect(descRaw['operations'], containsAll([
      'browse', 'search', 'searchSuggestions', 'getWork', 'resolveMedia',
      'creator', 'creatorWorks', 'creatorBookmarks', 'favorite', 'editFavorite',
      'bookmarkInfo', 'bookmarkTags', 'follow', 'editFollow', 'followInfo',
      'related', 'series', 'watchlist', 'watchSeries', 'comments',
      'commentReplies', 'sendComment', 'recommendedCreators',
      'followingCreators', 'trendingTags', 'articles', 'article',
      'creatorCollections', 'collection', 'resolveCreator',
      'beginAuth', 'completeAuth', 'accountInfo', 'signOut',
    ]));
    expect((descRaw['entries'] as List).map((e) => (e as Map)['id']), containsAll([
      'home', 'manga', 'recommendedCreators', 'ranking', 'trendingTags',
      'articles', 'following', 'watchlist', 'followingCreators',
      'favorites', 'bookmarkTags',
    ]));
    expect(desc.navigation.destinations, hasLength(6));
    expect((descRaw['commentEmojis'] as List), hasLength(38));
    expect((descRaw['searchHints'] as List), hasLength(5));
    expect((descRaw['settings'] as List), hasLength(12));
    expect((descRaw['actions'] as List), hasLength(5));
    expect((descRaw['creatorIntegration'] as Map)['streams'], hasLength(2));
  });

  test('ranking omits content=illust for male/female/original/ai modes and emits thumbnailResource + avatarResource', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    h.handlers['/ranking.php'] = (req) {
      final q = req['query'] as Map;
      if (q['mode'] == 'weekly') {
        expect(q['date'], '20261201');
        expect(q['content'], 'illust');
      } else if (q['mode'] == 'male') {
        expect(q.containsKey('content'), isFalse);
      }
      return {
        'status': 200,
        'data': {
          'contents': [
            {
              'illust_id': 1001,
              'title': 'Normal Art',
              'user_id': 11,
              'user_name': 'ArtistA',
              'profile_img': 'https://i.pximg.net/user-profile/img/11_50.png',
              'url': 'https://i.pximg.net/c/240x480/img-master/img/1001_p0.jpg',
              'tags': ['landscape'],
              'illust_page_count': '1',
              'illust_ai_type': 1,
              'illust_content_type': {'sexual': 0},
            },
            {
              'illust_id': 1002,
              'title': 'AI Art',
              'user_id': 12,
              'user_name': 'ArtistB',
              'url': 'https://i.pximg.net/c/240x480/img-master/img/1002_p0.jpg',
              'tags': ['ai'],
              'illust_page_count': '1',
              'illust_ai_type': 2,
              'illust_content_type': {'sexual': 0},
            },
            {
              'illust_id': 1003,
              'title': 'Restricted Art',
              'user_id': 13,
              'user_name': 'ArtistC',
              'url': 'https://i.pximg.net/c/240x480/img-master/img/1003_p0.jpg',
              'tags': ['r18'],
              'illust_page_count': '1',
              'illust_ai_type': 1,
              'illust_content_type': {'sexual': 1},
            },
          ],
          'next': 2,
        },
      };
    };
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'browse',
          'parameters': {'entry': 'ranking', 'sort': 'week', 'date': '2026-12-01'},
          'config': {'aiWorkPolicy': 'hideAll', 'hideRestrictedWorks': true},
        },
        host: h.host,
      ) as Map,
    );
    expect((res['items'] as List), hasLength(1));
    final first = (res['items'] as List).single as Map;
    expect(first['id'], '1001');
    expect(first['type'], 'illust');
    expect(first['mediaComplete'], isFalse);
    final asset = (first['assets'] as List).single as Map;
    expect(
      (asset['thumbnailResource'] as Map)['headers'],
      {'Referer': 'https://www.pixiv.net/'},
    );
    expect(
      ((first['creator'] as Map)['avatarResource'] as Map)['headers'],
      {'Referer': 'https://www.pixiv.net/'},
    );
    expect((first['creator'] as Map)['canonicalKey'], 'pixiv:11');
    expect(res['cursor'], {'page': 2});

    // Overall modes like male/original/daily_ai must omit content=illust.
    final maleRes = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'browse',
          'parameters': {'entry': 'ranking', 'sort': 'male'},
        },
        host: h.host,
      ) as Map,
    );
    expect((maleRes['items'] as List), hasLength(3));

    // R-18 ranking requires login when hideRestrictedWorks is false.
    final r18Anon = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'browse',
          'parameters': {'entry': 'ranking', 'sort': 'daily_r18'},
        },
        host: h.host,
      ) as Map,
    );
    expect(r18Anon['code'], 'auth');
  });

  test('getWork returns multi-page variants + ugoira metadata, resolveMedia handles creator avatar/bg', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    h.handlers['/ajax/illust/2001'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'id': '2001',
          'title': 'Ugoira Work',
          'description': 'Animated',
          'userId': '77',
          'userName': 'Painter',
          'illustType': 2,
          'xRestrict': 0,
          'aiType': 1,
          'pageCount': 1,
          'bookmarkCount': 321,
          'viewCount': 1234,
          'commentCount': 9,
          'seriesNavData': {'seriesId': '901', 'title': 'My Series'},
          'urls': {
            'thumb': 'https://i.pximg.net/c/250x250/2001_p0.jpg',
            'regular': 'https://i.pximg.net/img-master/2001_p0.jpg',
            'original': 'https://i.pximg.net/img-original/2001_p0.png',
          },
          'tags': {'tags': [{'tag': 'original', 'translation': {'zh': '原创'}}]},
        },
      },
    };
    h.handlers['/ajax/illust/2001/pages'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': [
          {
            'urls': {
              'thumb_mini': 'https://i.pximg.net/c/128x128/2001_p0.jpg',
              'small': 'https://i.pximg.net/c/540x540_70/img-master/2001_p0_master1200.jpg',
              'regular': 'https://i.pximg.net/img-master/2001_p0_master1200.jpg',
              'original': 'https://i.pximg.net/img-original/2001_p0.png',
            },
            'width': 1200,
            'height': 1600,
          },
        ],
      },
    };
    h.handlers['/ajax/illust/2001/ugoira_meta'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'src': 'https://i.pximg.net/img-zip-ugoira/img/2001_ugoira600x600.zip',
          'frames': [
            {'file': '000000.jpg', 'delay': 60},
            {'file': '000001.jpg', 'delay': 80},
          ],
        },
      },
    };
    h.handlers['/ajax/user/77'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'userId': '77',
          'name': 'Painter',
          'comment': 'Hello bio',
          'imageBig': 'https://i.pximg.net/user-profile/img/77_170.jpg',
          'background': {'url': 'https://i.pximg.net/background/img/77_bg.jpg'},
          'following': 42,
          'isFollowed': true,
          'webpage': 'https://example.org/artist',
          'region': {'name': 'Tokyo'},
          'social': {'twitter': {'url': 'https://x.com/painter'}},
        },
      },
    };
    h.handlers['/ajax/user/77/profile/all'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'illusts': {'2001': null, '2002': null},
          'manga': {'3001': null},
          'collectionIds': ['555'],
        },
      },
    };

    final work = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'getWork', 'parameters': {'id': '2001'}},
        host: h.host,
      ) as Map,
    );
    expect(work['type'], 'ugoira');
    expect(work['mediaComplete'], isTrue);
    final workAsset = (work['assets'] as List).single as Map;
    expect(workAsset['id'], '2001');
    expect(
      (workAsset['thumbnailResource'] as Map)['locator'],
      'https://i.pximg.net/c/540x540_70/img-master/2001_p0_master1200.jpg',
    );
    expect(
      (workAsset['thumbnailResource'] as Map)['headers'],
      {'Referer': 'https://www.pixiv.net/'},
    );
    expect(workAsset['variants'], hasLength(3));
    expect((work['animation'] as Map)['assetId'], 'animation');
    expect(
      ((work['animation'] as Map)['resource'] as Map)['locator'],
      'https://i.pximg.net/img-zip-ugoira/img/2001_ugoira600x600.zip',
    );
    expect((work['animation'] as Map)['frames'], hasLength(2));
    expect((work['series'] as Map)['id'], '901');
    expect((work['tags'] as List).single['translatedName'], '原创');

    final animMedia = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'resolveMedia',
          'parameters': {'workId': '2001', 'assetId': 'animation', 'quality': 'animation'},
        },
        host: h.host,
      ) as Map,
    );
    expect(animMedia['mimeType'], 'application/zip');
    expect(animMedia['locator'], 'https://i.pximg.net/img-zip-ugoira/img/2001_ugoira600x600.zip');

    final largeMedia = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'resolveMedia',
          'parameters': {'workId': '2001', 'assetId': '2001', 'quality': 'large'},
        },
        host: h.host,
      ) as Map,
    );
    expect(largeMedia['quality'], 'large');
    expect(largeMedia['locator'], 'https://i.pximg.net/img-master/2001_p0_master1200.jpg');

    final creator = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'creator', 'parameters': {'id': '77'}},
        host: h.host,
      ) as Map,
    );
    expect(creator['totalWorks'], 2);
    expect(creator['totalManga'], 1);
    expect(creator['canonicalKey'], 'pixiv:77');
    expect((creator['identity'] as Map)['namespace'], 'pixiv');
    expect(
      (creator['avatarResource'] as Map)['headers'],
      {'Referer': 'https://www.pixiv.net/'},
    );
    expect(
      (creator['backgroundResource'] as Map)['headers'],
      {'Referer': 'https://www.pixiv.net/'},
    );
    expect((creator['pages'] as List), hasLength(4));
    expect((creator['profileFields'] as List).length, greaterThanOrEqualTo(3));

    final resolvedCreator = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'resolveCreator',
          'parameters': {'url': 'https://www.pixiv.net/users/77'},
        },
        host: h.host,
      ) as Map,
    );
    expect((resolvedCreator['creator'] as Map)['id'], '77');

    final bg = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'resolveMedia',
          'parameters': {
            'workId': 'creator-background-77',
            'assetId': 'creator-background',
          },
        },
        host: h.host,
      ) as Map,
    );
    expect(bg['locator'], 'https://i.pximg.net/background/img/77_bg.jpg');
  });

  test('home, manga, search (filters, popular_preview, premium gate, creators), trendingTags, suggestions', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness()..login(premium: false);
    h.handlers['/ajax/top/manga'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'thumbnails': {'illust': [_workSummary('4001', title: 'Manga 1')]},
          'tagTranslation': {'original': {'zh': '原创'}},
        },
      },
    };
    h.handlers['/ajax/top/illust'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'thumbnails': {'illust': [_workSummary('4002', title: 'Trend Work')]},
          'tagTranslation': {'landscape': {'zh': '风景'}},
          'page': {'tags': [{'tag': 'landscape', 'ids': ['4002']}]},
        },
      },
    };
    h.handlers['/ajax/search/artworks/sky'] = (req) {
      final q = req['query'] as Map;
      if (q['scd'] != null) {
        expect(q['scd'], '2026-01-01');
        expect(q['blt'], '500');
        expect(q['ai_type'], '1');
      }
      return {
        'status': 200,
        'data': {
          'error': false,
          'body': {
            'illustManga': {'data': [_workSummary('5001', title: 'Sky Art')], 'total': 1},
            'popular': {
              'recent': [_workSummary('5002', title: 'Popular Recent')],
              'permanent': [_workSummary('5003', title: 'Popular Perm')],
            },
          },
        },
      };
    };
    h.handlers['/ajax/search/users'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'total': 1,
          'users': [
            {
              'userId': '88',
              'userName': 'SkyArtist',
              'profileImageUrl': 'https://i.pximg.net/user/88.jpg',
              'illusts': [_workSummary('5009')],
            },
          ],
        },
      },
    };
    h.handlers['/rpc/cps.php'] = (_) => {
      'status': 200,
      'data': {
        'candidates': [
          {'tag_name': 'sky', 'tag_translation': '天空'},
        ],
      },
    };

    final manga = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'browse', 'parameters': {'entry': 'manga'}},
        host: h.host,
      ) as Map,
    );
    expect((manga['items'] as List).single['id'], '4001');

    final trending = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'trendingTags'},
        host: h.host,
      ) as Map,
    );
    expect((trending['tags'] as List).single['translatedName'], '风景');
    expect(((trending['tags'] as List).single['work'] as Map)['id'], '4002');

    // Free account blocked on popular_desc, succeeds on popular_preview & filtered search.
    final blocked = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'search',
          'parameters': {'query': 'sky', 'sort': 'popular_desc'},
        },
        host: h.host,
      ) as Map,
    );
    expect(blocked['code'], 'permission');

    final preview = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'search',
          'parameters': {'query': 'sky', 'sort': 'popular_preview'},
        },
        host: h.host,
      ) as Map,
    );
    expect((preview['items'] as List), hasLength(2));
    expect(preview['warningKey'], 'popularPreviewWarning');

    final filtered = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'search',
          'parameters': {'query': 'sky', 'start_date': '2026-01-01'},
          'config': {'defaultMinBookmarks': '500', 'aiWorkPolicy': 'hideSearch'},
        },
        host: h.host,
      ) as Map,
    );
    expect((filtered['items'] as List).single['id'], '5001');

    final creators = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'search',
          'parameters': {'query': 'SkyArtist', 'resultType': 'creators'},
        },
        host: h.host,
      ) as Map,
    );
    expect((creators['creators'] as List).single['id'], '88');
    expect(((creators['creators'] as List).single['previewWorks'] as List), hasLength(1));

    final sug = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'searchSuggestions', 'parameters': {'query': 'sky'}},
        host: h.host,
      ) as Map,
    );
    expect((sug['tags'] as List).single['translatedName'], '天空');
  });

  test('editFavorite, bookmarkInfo, bookmarkTags, editFollow, followInfo, followingCreators, recommendedCreators', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness()..login();
    Map<String, dynamic>? savedBookmarkBody;
    Map<String, dynamic>? savedFollowBody;

    h.handlers['/ajax/illusts/bookmarks/add'] = (req) {
      expect((req['headers'] as Map)['x-csrf-token'], '0123456789abcdef0123456789abcdef');
      savedBookmarkBody = Map<String, dynamic>.from(req['data'] as Map);
      return {'status': 200, 'data': {'error': false, 'body': {'last_bookmark_id': '999'}}};
    };
    h.handlers['/ajax/illust/2001'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          ..._workSummary('2001'),
          'bookmarkData': {'id': '999', 'private': true},
          'tags': {'tags': [{'tag': 'original'}]},
        },
      },
    };
    h.handlers['/ajax/illusts/bookmarks/tags'] = (_) => {
      'status': 200,
      'data': {'error': false, 'body': {'tags': ['favTag']}},
    };
    h.handlers['/ajax/user/12345/illusts/bookmark/tags'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'public': [{'tag': 'landscape', 'cnt': 10}],
          'private': [{'tag': 'secretTag', 'cnt': 3}],
        },
      },
    };
    h.handlers['/bookmark_add.php'] = (req) {
      savedFollowBody = Map<String, dynamic>.from(req['data'] as Map);
      return {'status': 200, 'data': {'error': false}};
    };
    h.handlers['/ajax/user/77'] = (_) => {
      'status': 200,
      'data': {'error': false, 'body': {'userId': '77', 'name': 'Painter', 'isFollowed': true, 'isFollowedPrivate': true}},
    };
    h.handlers['/ajax/user/12345/following'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'total': 1,
          'users': [
            {
              'userId': '77',
              'userName': 'Painter',
              'profileImageUrl': 'https://i.pximg.net/user/77.jpg',
              'illusts': [_workSummary('2001')],
            },
          ],
        },
      },
    };
    h.handlers['/ajax/user/12345/recommends'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'recommendUsers': [{'userId': '99', 'illustIds': ['6001']}],
          'users': [{'userId': '99', 'name': 'RecArtist', 'imageBig': 'https://i.pximg.net/user/99.jpg'}],
          'thumbnails': {'illust': [_workSummary('6001', userId: '99', userName: 'RecArtist')]},
        },
      },
    };

    await runtime.execute(
      source: sourceFile.readAsStringSync(),
      request: {
        'operation': 'editFavorite',
        'parameters': {'id': '2001', 'restrict': 'private', 'tags': 'tagA, tagB'},
      },
      host: h.host,
    );
    expect(savedBookmarkBody?['restrict'], 1);
    expect(savedBookmarkBody?['tags'], ['tagA', 'tagB']);

    final bmInfo = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'bookmarkInfo', 'parameters': {'id': '2001'}},
        host: h.host,
      ) as Map,
    );
    expect(bmInfo['value'], isTrue);
    expect(bmInfo['restrict'], 'private');
    expect(bmInfo['tags'], 'favTag');
    expect(bmInfo['tagCandidates'], containsAll(['original', 'favTag']));

    final bmTags = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'bookmarkTags', 'parameters': {'restrict': 'private'}},
        host: h.host,
      ) as Map,
    );
    expect((bmTags['tags'] as List).first['name'], '未分類');
    expect((bmTags['tags'] as List)[1]['name'], 'secretTag');

    await runtime.execute(
      source: sourceFile.readAsStringSync(),
      request: {
        'operation': 'editFollow',
        'parameters': {'id': '77', 'value': true, 'restrict': 'private'},
      },
      host: h.host,
    );
    expect(savedFollowBody?['restrict'], '1');

    final fInfo = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'followInfo', 'parameters': {'id': '77'}},
        host: h.host,
      ) as Map,
    );
    expect(fInfo['value'], isTrue);
    expect(fInfo['restrict'], 'private');

    final fCreators = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'followingCreators', 'parameters': {'restrict': 'public'}},
        host: h.host,
      ) as Map,
    );
    expect((fCreators['creators'] as List).single['id'], '77');

    final rCreators = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'recommendedCreators'},
        host: h.host,
      ) as Map,
    );
    expect((rCreators['creators'] as List).single['id'], '99');
  });

  test('comments, commentReplies, sendComment, series, watchlist, watchSeries', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness()..login();
    Map<String, dynamic>? postedComment;

    h.handlers['/ajax/illusts/comments/roots'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'hasNext': false,
          'comments': [
            {
              'id': '8001',
              'userId': '77',
              'userName': 'Commenter',
              'comment': 'Nice!',
              'hasReplies': true,
              'img': 'https://i.pximg.net/user/77.jpg',
            },
          ],
        },
      },
    };
    h.handlers['/ajax/illusts/comments/replies'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'hasNext': false,
          'comments': [
            {'id': '8002', 'userId': '12345', 'userName': 'Me', 'comment': 'Thanks!'},
          ],
        },
      },
    };
    h.handlers['/ajax/illust/2001'] = (_) => {
      'status': 200,
      'data': {'error': false, 'body': _workSummary('2001', userId: '77')},
    };
    h.handlers['/rpc/post_comment.php'] = (req) {
      expect((req['headers'] as Map)['x-csrf-token'], isNotEmpty);
      postedComment = Map<String, dynamic>.from(req['data'] as Map);
      return {'status': 200, 'data': {'error': false}};
    };
    h.handlers['/ajax/series/901'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'illustSeries': [
            {'id': '901', 'title': 'Saga', 'total': 1, 'isWatched': true, 'userId': '77', 'userName': 'Painter'},
          ],
          'page': {'series': [{'workId': '2001'}], 'total': 1},
          'thumbnails': {'illust': [_workSummary('2001')]},
        },
      },
    };
    h.handlers['/ajax/watch_list/manga'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': {
          'page': {'total': 1},
          'thumbnails': {
            'illustSeries': [
              {'id': '901', 'title': 'Saga', 'total': 5, 'userId': '77', 'userName': 'Painter'},
            ],
          },
        },
      },
    };
    h.handlers['/ajax/series/901/watch'] = (_) => {
      'status': 200,
      'data': {'error': false},
    };

    final comments = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'comments', 'parameters': {'id': '2001'}},
        host: h.host,
      ) as Map,
    );
    final firstComment = (comments['comments'] as List).single as Map;
    expect(firstComment['id'], '8001');
    expect(firstComment['hasReplies'], isTrue);
    expect(
      ((firstComment['author'] as Map)['avatarResource'] as Map)['headers'],
      {'Referer': 'https://www.pixiv.net/'},
    );

    final replies = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'commentReplies', 'parameters': {'id': '8001'}},
        host: h.host,
      ) as Map,
    );
    expect((replies['comments'] as List).single['id'], '8002');

    final emptyComment = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'sendComment', 'parameters': {'id': '2001', 'text': '   '}},
        host: h.host,
      ) as Map,
    );
    expect(emptyComment['code'], 'input');

    final sent = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'sendComment',
          'parameters': {'id': '2001', 'text': 'Awesome', 'parentId': '8001'},
        },
        host: h.host,
      ) as Map,
    );
    expect(sent['ok'], isTrue);
    expect(postedComment?['author_user_id'], '77');
    expect(postedComment?['parent_id'], '8001');

    final series = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'series', 'parameters': {'id': '901'}},
        host: h.host,
      ) as Map,
    );
    expect((series['items'] as List).single['id'], '2001');
    expect((series['series'] as Map)['isWatched'], isTrue);

    final wl = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'watchlist'},
        host: h.host,
      ) as Map,
    );
    expect((wl['records'] as List).single['browseOperation'], 'series');

    final watch = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'watchSeries', 'parameters': {'id': '901', 'value': true}},
        host: h.host,
      ) as Map,
    );
    expect(watch['ok'], isTrue);
    expect(watch['isWatched'], isTrue);
  });

  test('public collections and Pixivision articles work cleanly without sending Cookie', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness()..login();

    h.handlers['www.pixiv.net/ajax/user/77/profile/all'] = (req) {
      expect((req['headers'] as Map).containsKey('Cookie'), isFalse);
      return {
        'status': 200,
        'data': {'error': false, 'body': {'collectionIds': ['555']}},
      };
    };
    h.handlers['www.pixiv.net/ajax/user/77/profile/collections'] = (req) {
      expect((req['headers'] as Map).containsKey('Cookie'), isFalse);
      return {
        'status': 200,
        'data': {
          'error': false,
          'body': {
            'works': [
              {'id': '555', 'title': 'Curated Set', 'userId': '77', 'userName': 'Curator'},
            ],
          },
        },
      };
    };
    h.handlers['www.pixiv.net/ajax/collection/555'] = (req) {
      expect((req['headers'] as Map).containsKey('Cookie'), isFalse);
      return {
        'status': 200,
        'data': {
          'error': false,
          'body': {
            'data': {
              'userCollections': {
                '555': {
                  'id': '555',
                  'title': 'Curated Set',
                  'status': 'public',
                  'xRestrict': 0,
                  'userId': '77',
                  'userName': 'Curator',
                },
              },
              'detail': {
                'tiles': [
                  {
                    'id': 't1',
                    'type': 'Work',
                    'workType': 'illust',
                    'workId': '2001',
                    'status': 'Active',
                    'xRestrict': 0,
                    'layout': {'position': {'x': 0, 'y': 0}},
                  },
                ],
              },
            },
            'thumbnails': {
              'illust': [_workSummary('2001')],
            },
          },
        },
      };
    };
    h.handlers['www.pixivision.net/zh/c/illustration'] = (req) {
      expect((req['headers'] as Map).containsKey('Cookie'), isFalse);
      return {
        'status': 200,
        'data': '''
          <ul>
            <li class="article-card-container">
              <div class="_thumbnail" style="background-image: url(https://i.pximg.net/c/1200x630/img-original/9999.png)"></div>
              <h2 class="arc__title"><a class="arc__title-link" href="/zh/a/9999">Winter Art</a></h2>
              <time datetime="2026-12-01">2026-12-01</time>
            </li>
          </ul>
        ''',
      };
    };
    h.handlers['www.pixivision.net/zh/a/9999'] = (req) {
      expect((req['headers'] as Map).containsKey('Cookie'), isFalse);
      return {
        'status': 200,
        'data': '''
          <article>
            <h1 class="am__title">Winter Art</h1>
            <time class="am__sub-info__date" datetime="2026-12-01"></time>
            <div class="am__body">
              <div class="_feature-article-body__paragraph"><div class="fab__paragraph"><p>Intro text</p></div></div>
              <div class="am__work">
                <div class="am__work__title"><a href="https://www.pixiv.net/artworks/2001">Snow</a></div>
                <img class="am__work__illust" src="https://i.pximg.net/img-master/2001.jpg" />
                <div class="am__work__user-name"><a href="https://www.pixiv.net/users/77">Painter</a></div>
                <img class="am__work__uesr-icon" src="https://i.pximg.net/user/77.jpg" />
              </div>
            </div>
          </article>
        ''',
      };
    };

    final cc = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'creatorCollections', 'parameters': {'id': '77'}},
        host: h.host,
      ) as Map,
    );
    expect((cc['records'] as List).single['id'], '555');

    // Search with collection URL routes directly to pixivCollection.
    final col = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'search',
          'parameters': {'query': 'https://www.pixiv.net/collections/555'},
        },
        host: h.host,
      ) as Map,
    );
    expect((col['records'] as List), hasLength(2));
    expect((col['records'] as List)[1]['contentType'], 'work');

    final articles = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {'operation': 'articles'},
        host: h.host,
      ) as Map,
    );
    final artRec = (articles['records'] as List).single as Map;
    expect(artRec['id'], '9999');
    expect(artRec['coverUrl'], 'https://i.pximg.net/c/1200x630/img-original/9999.png');
    expect(
      (artRec['coverResource'] as Map)['headers'],
      {'Referer': 'https://www.pixiv.net/'},
    );

    final article = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'article',
          'parameters': {'id': '9999', 'url': 'https://www.pixivision.net/zh/a/9999'},
        },
        host: h.host,
      ) as Map,
    );
    expect((article['article'] as Map)['title'], 'Winter Art');
    expect((article['items'] as List).single['id'], '2001');
  });

  test('completeAuth filters cookies, detects premium tier, and signOut clears session', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    h.handlers['/ajax/user/extra'] = (_) => {
      'status': 200,
      'data': {'error': false, 'body': {'is_premium': true}},
    };
    h.handlers['/'] = (_) => {
      'status': 200,
      'data': '<script id="__NEXT_DATA__">{"props":{"pageProps":{"serverSerializedPreloadedState":"{\\"api\\":{\\"token\\":\\"abcdef0123456789abcdef0123456789\\"}}"}}}</script>',
    };
    h.handlers['/ajax/user/88888'] = (_) => {
      'status': 200,
      'data': {'error': false, 'body': {'userId': '88888', 'name': 'RealPixivUser'}},
    };
    final res = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'completeAuth',
          'parameters': {
            'cookie': 'PHPSESSID=88888_demoSession; evil=drop; device_token=dev1',
          },
        },
        host: h.host,
      ) as Map,
    );
    expect(res['ok'], isTrue);
    expect(res['userId'], '88888');
    expect(res['premium'], isTrue);
    expect(h.secrets['accountTier'], 'premium');
    expect(h.secrets['accountName'], 'RealPixivUser');
    expect(h.secrets['csrfToken'], 'abcdef0123456789abcdef0123456789');
    final saved = jsonDecode(h.secrets['authToken']!) as Map<String, dynamic>;
    expect(saved.containsKey('evil'), isFalse);

    await runtime.execute(
      source: sourceFile.readAsStringSync(),
      request: {'operation': 'signOut'},
      host: h.host,
    );
    expect(h.secrets['authToken'], isEmpty);
    expect(h.secrets['accountTier'], isEmpty);
  });

  test('mediaMirrors domain slot rewrites i.pximg.net URLs cleanly', () async {
    const runtime = PluginRuntime();
    final h = _PixivWebHarness();
    h.handlers['/ajax/illust/2001'] = (_) => {
      'status': 200,
      'data': {'error': false, 'body': _workSummary('2001')},
    };
    h.handlers['/ajax/illust/2001/pages'] = (_) => {
      'status': 200,
      'data': {
        'error': false,
        'body': [
          {
            'urls': {
              'thumb_mini': 'https://i.pximg.net/c/128x128/2001_p0.jpg',
              'regular': 'https://i.pximg.net/img-master/2001_p0.jpg',
              'original': 'https://i.pximg.net/img-original/2001_p0.png',
            },
          },
        ],
      },
    };
    final media = Map<String, dynamic>.from(
      await runtime.execute(
        source: sourceFile.readAsStringSync(),
        request: {
          'operation': 'resolveMedia',
          'parameters': {'workId': '2001', 'assetId': '2001_p0', 'quality': 'original'},
          'domainSlots': {'mediaMirrors': ['mirror.example.org']},
        },
        host: h.host,
      ) as Map,
    );
    expect(media['locator'], 'https://mirror.example.org/img-original/2001_p0.png');
  });
}
