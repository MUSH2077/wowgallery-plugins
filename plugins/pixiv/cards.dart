// Emit wire values directly in the interpreter. Detail, animation and save
// resolution still use the full adapter. A creator tile only shows one image.
Future<Map<String,dynamic>> pixivWorkPage(PixivRemoteAdapter adapter,
    RemoteCredentials credentials, String path, Map<String,dynamic> query,
    RemotePageCursor? cursor) async {
  final response = await adapter._get(credentials:credentials,path:path,
      queryParameters:query,cursor:cursor);
  final json = response.data ?? {};
  final next = adapter._cursor(json,cursor);
  final items = <Map<String,dynamic>>[];
  final rows = json['illusts'];
  if (rows is List) {
    for (final row in rows) {
      if (row is! Map) continue;
      final item = pixivCard(row,false);
      if (item['assets'].isNotEmpty) items.add(item);
    }
  }
  return {'items':items,'cursor':next.hasMore ? cursorJson(next) : null};
}

Map<String,dynamic> pixivCard(Map row, bool preview) {
  final id = '${row['id'] ?? ''}';
  final user = row['user'];
  final series = row['series'];
  final pages = row['meta_pages'];
  final multi = pages is List && pages.isNotEmpty;
  final count = multi ? pages.length : 1;
  final width = jsInt(row['width']);
  final height = jsInt(row['height']);
  final assets = <Map<String,dynamic>>[];
  final headers = mediaHeaders();
  for (var i = 0; i < count; i++) {
    final page = multi ? pages[i] : row;
    if (page is! Map) continue;
    final urls = jsMap(page['image_urls']);
    final medium = pixivMirrorUrl(jsString(urls['medium']));
    final large = pixivMirrorUrl(jsString(urls['large']));
    final cover = medium ?? large ?? pixivMirrorUrl(jsString(urls['square_medium']));
    if (cover == null) continue;
    final single = multi ? null : jsMap(row['meta_single_page'])['original_image_url'];
    final original = jsString(single ?? urls['original']) ?? jsString(urls['original_image_url']);
    assets.add({
      'id':multi ? '$id-$i' : id, 'kind':row['type'] == 'ugoira' ? 'ugoira' : 'image',
      'previewUrl':cover, 'mediumUrl':medium, 'largeUrl':large,
      'originalUrl':pixivMirrorUrl(original), 'width':width, 'height':height,
      'mimeType':'image/jpeg',
      'thumbnailResource':{'kind':'http','locator':cover,'headers':headers,'mimeType':'image/jpeg'},
    });
    if (preview) break;
  }
  final tags = <Map<String,dynamic>>[];
  final rawTags = row['tags'];
  if (rawTags is List) {
    for (final tag in rawTags) {
      if (tag is! Map) continue;
      final name = jsString(tag['name']);
      if (name == null) continue;
      final translated = jsString(tag['translated_name']);
      tags.add({'name':name,'category':translated,'translatedName':translated});
    }
  }
  final rating = jsInt(row['x_restrict']);
  return {
    'id':id, 'title':jsString(row['title']) ?? 'Pixiv #$id',
    'pageUrl':'https://www.pixiv.net/artworks/$id', 'type':row['type'] ?? 'image',
    'pageCount':row['page_count'] ?? (multi ? count : assets.length),
    if (preview) 'mediaComplete':false,
    'assets':assets,'tags':tags,'isFavorite':row['is_bookmarked'] == true,
    'isAiGenerated':jsInt(row['illust_ai_type']) == 2,
    'rating':rating == 1 ? 'r18' : rating == 2 ? 'r18g' : null,
    'creator':user is Map ? pixivCardCreator(user) : null,
    'postedAt':jsString(row['create_date']),
    if (!preview) 'description':jsString(row['caption']),
    if (!preview) 'totalComments':jsInt(row['total_comments']),
    if (!preview) 'stats':{'bookmarks':jsInt(row['total_bookmarks']),'views':jsInt(row['total_view'])},
    if (!preview && series is Map) 'series':{'id':'${series['id'] ?? ''}','title':jsString(series['title']) ?? 'Pixiv 系列'},
  };
}

Map<String,dynamic> pixivCardCreator(Map user) {
  final id = '${user['id'] ?? ''}';
  final name = jsString(user['name']) ?? jsString(user['account']) ?? id;
  final url = 'https://www.pixiv.net/users/$id';
  final images = jsMap(user['profile_image_urls']);
  final avatar = pixivMirrorUrl(jsImageUrl(images,'medium','px_170x170','px_50x50'));
  return {
    'id':id,'name':name,'displayName':name,'lookupKey':id,'profileUrl':url,
    'identity':{'namespace':'pixiv','id':id,'verified':user.isNotEmpty && user['fallback'] != true},
    'canonicalKey':'pixiv:$id','description':jsString(user['comment']),
    'isFollowed':user['is_followed'] == true,'avatarUrl':avatar,
    if (avatar != null) 'avatarResource':{'kind':'http','locator':avatar,'headers':mediaHeaders()},
    'accounts':[{'sourceId':'pixiv','id':id,'name':name,'lookupKey':id,'url':url}],
  };
}
