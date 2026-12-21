class DanbooruRemoteAdapter extends RemoteSourceAdapter {
  DanbooruRemoteAdapter({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: 'https://danbooru.donmai.us',
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json',
                  'User-Agent': 'WowGallery/0.1 mobile remote browser',
                },
              ),
            );

  final Dio _dio;

  @override
  RemoteSourceKind get source => RemoteSourceKind.danbooru;

  @override
  RemoteSourceCapabilities get capabilities => const RemoteSourceCapabilities(
        anonymousBrowse: true,
        accountBrowse: true,
        remoteFavoriteRead: false,
        localImport: true,
        creatorMapping: true,
        homeFeed: true,
        ranking: true,
      );

  @override
  Future<RemoteSearchPage> search({
    required String query,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
    RemoteSearchTarget target = RemoteSearchTarget.partialTags,
  }) async {
    final page = cursor?.nextPage ?? cursor?.page ?? 1;
    final tags = _buildTags(query, includeNsfw);
    try {
      final response = await _dio.get<List<dynamic>>(
        '/posts.json',
        queryParameters: {
          'limit': 30,
          'page': page,
          if (tags.isNotEmpty) 'tags': tags,
          if (credentials.hasDanbooruAuth) ...{
            'login': credentials.danbooruUsername,
            'api_key': credentials.danbooruApiKey,
          },
        },
      );
      final items = <RemoteWork>[];
      for (final post in response.data ?? []) {
        final work = _postToRemoteWork(post);
        if (work.assets.isNotEmpty) items.add(work);
      }
      return RemoteSearchPage(
        items: items,
        cursor: RemotePageCursor(
          page: page,
          nextPage: (response.data ?? []).length < 30 ? null : page + 1,
        ),
      );
    } on DioException catch (error) {
      throw RemoteSourceException(
        source,
        _safeDioMessage(error),
        statusCode: error.response?.statusCode,
      );
    }
  }

  @override
  Future<RemoteWork> getWork({
    required String id,
    required RemoteCredentials credentials,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/posts/$id.json',
        queryParameters: <String, dynamic>{
          if (credentials.hasDanbooruAuth) ...{
            'login': credentials.danbooruUsername,
            'api_key': credentials.danbooruApiKey,
          },
        },
      );
      return _postToRemoteWork(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw RemoteSourceException(
        source,
        _safeDioMessage(error),
        statusCode: error.response?.statusCode,
      );
    }
  }

  @override
  Future<RemoteSearchPage> homeFeed({
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
  }) async {
    return await search(
      query: '',
      credentials: credentials,
      cursor: cursor,
      includeNsfw: includeNsfw,
    );
  }

  @override
  Future<RemoteSearchPage> ranking({
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
    RemoteRankingMode mode = RemoteRankingMode.daily,
    DateTime? date,
  }) async {
    return await search(
      query: 'order:score',
      credentials: credentials,
      cursor: cursor,
      includeNsfw: includeNsfw,
    );
  }

  @override
  Future<RemoteCreator> creatorDetail({
    required String id,
    required RemoteCredentials credentials,
  }) async {
    final clean = id.trim();
    final response = await search(
      query: clean,
      credentials: credentials,
      includeNsfw: true,
    );
    final matches = response.items.where((work) => work.creator?.id == clean || work.creator?.name == clean).toList();
    final sample = matches.isEmpty ? null : matches.first;
    return sample?.creator ??
        RemoteCreator(
          source: source,
          id: clean,
          name: clean,
          displayName: clean,
          siteUsername: clean,
          danbooruArtistName: clean,
          canonicalCreatorKey: 'danbooru:$clean',
          profileUrl: 'https://danbooru.donmai.us/artists?search[name]=$clean',
          sourceAccounts: [
            RemoteSourceAccount(
              source: source,
              id: clean,
              label: clean,
              username: clean,
              worksLookupKey: clean,
              url: 'https://danbooru.donmai.us/artists?search[name]=$clean',
            ),
          ],
        );
  }

  @override
  Future<RemoteSearchPage> creatorWorks({
    required String creatorId,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
    RemoteWorkTypeFilter type = RemoteWorkTypeFilter.illustration,
  }) {
    return search(
      query: creatorId,
      credentials: credentials,
      cursor: cursor,
      includeNsfw: includeNsfw,
    );
  }

  String _buildTags(String query, bool includeNsfw) {
    final clean = query.trim();
    final parts = <String>[
      if (clean.isNotEmpty) clean,
      if (!includeNsfw && !RegExp(r'(^|\s)-?rating:').hasMatch(clean)) 'rating:g',
    ];
    return parts.join(' ');
  }

  RemoteWork _postToRemoteWork(Map<String, dynamic> json) {
    final id = '${json['id'] ?? ''}';
    final video = const ['mp4','webm'].contains(jsString(json['file_ext']));
    final preview = video ? jsString(json['preview_file_url']) :
        jsString(json['large_file_url']) ??
        jsString(json['preview_file_url']) ??
        jsString(json['file_url']);
    final original = jsString(json['file_url']) ?? preview;
    final tagString = [
      jsString(json['tag_string_artist']),
      jsString(json['tag_string_copyright']),
      jsString(json['tag_string_character']),
      jsString(json['tag_string_general']),
      jsString(json['tag_string_meta']),
    ].whereType<String>().join(' ');
    final tags = tagString
        .split(RegExp(r'\s+'))
        .where((tag) => tag.trim().isNotEmpty)
        .map((tag) => RemoteTag(name: tag.trim()))
        .toList();
    final artists = (jsString(json['tag_string_artist']) ?? '').split(RegExp(r'\s+')).where((tag) => tag.trim().isNotEmpty).toList();
    final artistTag = artists.isEmpty ? null : artists.first;
    final commentary = json['artist_commentary'];
    final originalTitle = commentary is Map
        ? jsString(commentary['original_title'])?.trim()
        : null;
    return RemoteWork(
      source: source,
      id: id,
      title: originalTitle ?? '',
      pageUrl: 'https://danbooru.donmai.us/posts/$id',
      sourceWorkId: id,
      canonicalCreatorKey: artistTag == null ? null : 'danbooru:$artistTag',
      assets: [
        if (preview != null)
          RemoteAsset(
            id: id,
            previewUrl: preview,
            originalUrl: original,
            width: jsInt(json['image_width']),
            height: jsInt(json['image_height']),
            mimeType: const {
              'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png',
              'gif':'image/gif','webp':'image/webp','avif':'image/avif',
              'mp4':'video/mp4','webm':'video/webm','zip':'application/zip'
            }[jsString(json['file_ext'])] ?? 'application/octet-stream',
            kind: video ? 'video' : 'image',
            thumbnailMimeType: video ? 'image/jpeg' : null,
          ),
      ],
      tags: tags,
      creator: artistTag == null
          ? null
          : RemoteCreator(
              source: source,
              id: artistTag,
              name: artistTag,
              displayName: artistTag,
              siteUsername: artistTag,
              danbooruArtistName: artistTag,
              canonicalCreatorKey: 'danbooru:$artistTag',
              sourceUrl:
                  'https://danbooru.donmai.us/artists?search[name]=$artistTag',
              profileUrl:
                  'https://danbooru.donmai.us/artists?search[name]=$artistTag',
              sourceAccounts: [
                RemoteSourceAccount(
                  source: source,
                  id: artistTag,
                  label: artistTag,
                  username: artistTag,
                  worksLookupKey: artistTag,
                  url:
                      'https://danbooru.donmai.us/artists?search[name]=$artistTag',
                ),
              ],
            ),
      rating: jsString(json['rating']),
      postedAt: jsString(json['created_at']),
      stats: RemoteWorkStats(
        likes: jsInt(json['score']),
        bookmarks: jsInt(json['fav_count']),
      ),
      importState: RemoteImportState.importable,
      raw: {...json,'timestampKind':'indexed',
        'type':video ? 'video' : json['file_ext']=='gif' ? 'gif' : 'image'},
    );
  }

  String _safeDioMessage(DioException error) {
    final status = error.response?.statusCode;
    if (status == 401 || status == 403) {
      return '凭据无效或权限不足';
    }
    if (status == 429) {
      return '站点限流，请稍后再试';
    }
    return sanitizeRemoteError(error);
  }
}
