class PixivRemoteAdapter extends RemoteSourceAdapter {
  PixivRemoteAdapter({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: _baseUrl,
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json',
                  'User-Agent':
                      'PixivAndroidApp/5.0.166 (Android 12; WowGallery)',
                  'App-OS': 'Android',
                  'App-OS-Version': '12',
                  'App-Version': '5.0.166',
                  'Accept-Language': 'zh-CN',
                },
              ),
            );

  static const _baseUrl = 'https://app-api.pixiv.net';

  final Dio _dio;

  @override
  RemoteSourceKind get source => RemoteSourceKind.pixiv;

  @override
  RemoteSourceCapabilities get capabilities => const RemoteSourceCapabilities(
        anonymousBrowse: false,
        accountBrowse: true,
        remoteFavoriteRead: true,
        remoteFavoriteWrite: true,
        localImport: true,
        creatorMapping: true,
        homeFeed: true,
        followingFeed: true,
        ranking: true,
        relatedWorks: true,
        followingCreators: true,
        trendingTags: true,
        creatorBookmarks: true,
        followCreatorWrite: true,
        creatorWorkTypes: true,
        illustrationSeries: true,
        comments: true,
      );

  @override
  Future<RemoteSearchPage> search({
    required String query,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
    RemoteSearchTarget target = RemoteSearchTarget.partialTags,
  }) async {
    final workId = pixivWorkIdFrom(query);
    if (workId != null) {
      final work = await getWork(id: workId, credentials: credentials);
      return RemoteSearchPage(
        items: [work],
        cursor: const RemotePageCursor(page: 1),
        warning: credentials.hasPixivOAuth ? null : 'Pixiv 未登录，仅提供作品链接直达信息。',
      );
    }
    _assertReady(credentials, 'Pixiv 搜索需要先登录');
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/search/illust',
      queryParameters: {
        'word': query.trim(),
        'search_target': target.apiValue,
        'sort': 'date_desc',
        'filter': 'for_android',
        'merge_plain_keyword_results': true,
      },
    );
  }

  @override
  Future<RemoteSearchPage> homeFeed({
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
  }) {
    _assertReady(credentials, 'Pixiv 推荐流需要先登录');
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/illust/recommended',
      queryParameters: const {
        'filter': 'for_android',
        'include_ranking_label': true,
      },
    );
  }

  @override
  Future<RemoteSearchPage> followingFeed({
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
  }) {
    _assertReady(credentials, 'Pixiv 关注新作需要先登录');
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v2/illust/follow',
      queryParameters: const {'restrict': 'public'},
    );
  }

  @override
  Future<RemoteSearchPage> ranking({
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
    RemoteRankingMode mode = RemoteRankingMode.daily,
    DateTime? date,
  }) {
    _assertReady(credentials, 'Pixiv 排行榜需要先登录');
    final selected =
        !includeNsfw && mode.restricted ? RemoteRankingMode.daily : mode;
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/illust/ranking',
      queryParameters: {
        'filter': 'for_android',
        'mode': selected.apiValue,
        if (date != null) 'date': _date(date),
      },
    );
  }

  @override
  Future<RemoteSearchPage> bookmarks({
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool private = false,
  }) {
    _assertReady(credentials, 'Pixiv 收藏需要先登录');
    final userId = credentials.pixivUserId?.trim();
    if (userId == null || userId.isEmpty) {
      throw const RemoteSourceException(
        RemoteSourceKind.pixiv,
        'Pixiv 登录信息缺少用户 ID，请重新登录',
      messageKey:'rPixivSignInDataHasNoUser1437');
    }
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/user/bookmarks/illust',
      queryParameters: {
        'user_id': userId,
        'restrict': private ? 'private' : 'public',
      },
    );
  }

  @override
  Future<RemoteCreatorPage> followingCreators({
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool private = false,
  }) async {
    _assertReady(credentials, 'Pixiv 关注用户需要先登录');
    final userId = credentials.pixivUserId?.trim();
    if (userId == null || userId.isEmpty) {
      throw const RemoteSourceException(
        RemoteSourceKind.pixiv,
        'Pixiv 登录信息缺少用户 ID，请重新登录',
      messageKey:'rPixivSignInDataHasNoUser1437');
    }
    final response = await _get(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/user/following',
      queryParameters: {
        'user_id': userId,
        'restrict': private ? 'private' : 'public',
        'filter': 'for_android',
      },
    );
    final json = response.data ?? const <String, dynamic>{};
    final previews = json['user_previews'];
    final items = previews is List
        ? previews
            .whereType<Map<String, dynamic>>()
            .map((item) => item['user'])
            .whereType<Map<String, dynamic>>()
            .map(_creatorFromUser)
            .toList()
        : <RemoteCreator>[];
    return RemoteCreatorPage(
      items: items,
      cursor: _cursor(json, cursor),
    );
  }

  @override
  Future<List<RemoteTag>> trendingTags({
    required RemoteCredentials credentials,
  }) async {
    _assertReady(credentials, 'Pixiv 趋势标签需要先登录');
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/v1/trending-tags/illust',
        queryParameters: const {'filter': 'for_android'},
        options: Options(headers: _headers(credentials)),
      );
      final values = response.data?['trend_tags'];
      if (values is! List) return const [];
      return values
          .whereType<Map<String, dynamic>>()
          .map((item) {
            return RemoteTag(
              name: jsString(item['tag']) ?? '',
              category: jsString(item['translated_name']),
              translatedName: jsString(item['translated_name']),
            );
          })
          .where((tag) => tag.name.isNotEmpty)
          .toList();
    } on DioException catch (error) {
      throw _exception(error);
    }
  }

  @override
  Future<void> setFavorite({
    required String workId,
    required bool favorite,
    required RemoteCredentials credentials,
    bool private = false,
  }) async {
    _assertReady(credentials, 'Pixiv 收藏需要先登录');
    try {
      await _dio.post<void>(
        favorite ? '/v2/illust/bookmark/add' : '/v1/illust/bookmark/delete',
        data: {
          'illust_id': workId,
          if (favorite) 'restrict': private ? 'private' : 'public',
        },
        options: Options(
          headers: _headers(credentials),
          contentType: Headers.formUrlEncodedContentType,
        ),
      );
    } on DioException catch (error) {
      throw _exception(error);
    }
  }

  @override
  Future<RemoteWork> getWork({
    required String id,
    required RemoteCredentials credentials,
    bool includeAnimation = true,
    String? requestedAssetId,
  }) async {
    if (!credentials.hasPixivOAuth) return _fallbackWorkFromId(id);
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/v1/illust/detail',
        queryParameters: {'illust_id': id, 'filter': 'for_android'},
        options: Options(headers: _headers(credentials)),
      );
      final illust = response.data?['illust'];
      if (illust is! Map<String, dynamic>) return _fallbackWorkFromId(id);
      final work = _illustToRemoteWork(illust);
      // The poster and tags are already in the detail response. Only a full
      // work or its animation needs the extra frame list and archive URL.
      if (!includeAnimation || jsString(illust['type']) != 'ugoira') return work;
      if (requestedAssetId != null &&
          requestedAssetId != 'animation' &&
          requestedAssetId != '${work.id}-ugoira') return work;
      try {
        final animation = await _ugoiraMetadata(
          id: id,
          credentials: credentials,
        );
        return animation == null ? work : work.copyWith(animation: animation);
      } on DioException {
        return work;
      }
    } on DioException catch (error) {
      if (error.response?.statusCode == 400 ||
          error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        throw _exception(error);
      }
      return _fallbackWorkFromId(id);
    }
  }

  Future<RemoteAnimation?> _ugoiraMetadata({
    required String id,
    required RemoteCredentials credentials,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/ugoira/metadata',
      queryParameters: {'illust_id': id},
      options: Options(headers: _headers(credentials)),
    );
    final metadata = response.data?['ugoira_metadata'];
    if (metadata is! Map<String, dynamic>) return null;
    final zipUrls = jsMap(metadata['zip_urls']);
    final archiveUrl = pixivMirrorUrl(jsString(zipUrls['medium']));
    final values = metadata['frames'];
    if (archiveUrl == null || values is! List) return null;
    final frames = values
        .whereType<Map<String, dynamic>>()
        .map(
          (frame) => RemoteAnimationFrame(
            file: jsString(frame['file']) ?? '',
            delayMs: (jsInt(frame['delay']) ?? 100).clamp(16, 10000),
          ),
        )
        .where((frame) => frame.file.isNotEmpty)
        .toList(growable: false);
    if (frames.isEmpty) return null;
    return RemoteAnimation(archiveUrl: archiveUrl, frames: frames);
  }

  @override
  Future<RemoteCreator> creatorDetail({
    required String id,
    required RemoteCredentials credentials,
  }) async {
    final clean = pixivUserIdFrom(id) ?? id.trim();
    if (!credentials.hasPixivOAuth) return _fallbackCreator(clean);
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/v1/user/detail',
        queryParameters: {'user_id': clean, 'filter': 'for_android'},
        options: Options(headers: _headers(credentials)),
      );
      final user = response.data?['user'];
      final profile = response.data?['profile'];
      return user is Map<String, dynamic>
          ? _creatorFromUser(
              user,
              profile: profile is Map<String, dynamic> ? profile : null,
            )
          : _fallbackCreator(clean);
    } on DioException catch (error) {
      throw _exception(error);
    }
  }

  @override
  Future<RemoteSearchPage> creatorWorks({
    required String creatorId,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
    RemoteWorkTypeFilter type = RemoteWorkTypeFilter.illustration,
  }) {
    _assertReady(credentials, 'Pixiv 画师作品需要先登录');
    final clean = pixivUserIdFrom(creatorId) ?? creatorId.trim();
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/user/illusts',
      queryParameters: {
        'user_id': clean,
        'type': type.apiValue,
        'filter': 'for_android',
      },
    );
  }

  @override
  Future<RemoteSearchPage> creatorBookmarks({
    required String creatorId,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool private = false,
  }) {
    _assertReady(credentials, 'Pixiv 画师收藏需要先登录');
    final clean = pixivUserIdFrom(creatorId) ?? creatorId.trim();
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/user/bookmarks/illust',
      queryParameters: {
        'user_id': clean,
        'restrict': private ? 'private' : 'public',
        'filter': 'for_android',
      },
    );
  }

  @override
  Future<void> setCreatorFollow({
    required String creatorId,
    required bool follow,
    required RemoteCredentials credentials,
    bool private = false,
  }) async {
    _assertReady(credentials, 'Pixiv 关注画师需要先登录');
    final clean = pixivUserIdFrom(creatorId) ?? creatorId.trim();
    try {
      await _dio.post<void>(
        follow ? '/v1/user/follow/add' : '/v1/user/follow/delete',
        data: {
          'user_id': clean,
          if (follow) 'restrict': private ? 'private' : 'public',
        },
        options: Options(
          headers: _headers(credentials),
          contentType: Headers.formUrlEncodedContentType,
        ),
      );
    } on DioException catch (error) {
      throw _exception(error);
    }
  }

  @override
  Future<RemoteSearchPage> relatedWorks({
    required String workId,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
    bool includeNsfw = false,
  }) {
    _assertReady(credentials, 'Pixiv 相关作品需要先登录');
    return _getIllustPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v2/illust/related',
      queryParameters: {'illust_id': workId, 'filter': 'for_android'},
    );
  }

  @override
  Future<RemoteSeriesPage> seriesWorks({
    required String seriesId,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
  }) async {
    _assertReady(credentials, 'Pixiv 插画系列需要先登录');
    final response = await _get(
      credentials: credentials,
      cursor: cursor,
      path: '/v1/illust/series',
      queryParameters: {
        'illust_series_id': seriesId,
        'filter': 'for_android',
      },
    );
    final json = response.data ?? const <String, dynamic>{};
    final works = <String, RemoteWork>{};
    final first = json['illust_series_first_illust'];
    if (first is Map<String, dynamic>) {
      final work = _illustToRemoteWork(first);
      if (work.assets.isNotEmpty) works[work.id] = work;
    }
    final values = json['illusts'];
    if (values is List) {
      for (final value in values.whereType<Map<String, dynamic>>()) {
        final work = _illustToRemoteWork(value);
        if (work.assets.isNotEmpty) works[work.id] = work;
      }
    }
    final detail = json['illust_series_detail'];
    RemoteSeriesSummary? series;
    if (detail is Map<String, dynamic>) {
      final user = detail['user'];
      series = RemoteSeriesSummary(
        id: '${detail['id'] ?? seriesId}',
        title: jsString(detail['title']) ?? 'Pixiv 系列 #$seriesId',
        caption: jsString(detail['caption']),
        coverUrl: pixivMirrorUrl(jsImageUrl(
          jsMap(detail['cover_image_urls']),
          'medium',
          'large',
          'square_medium',
        )),
        workCount: jsInt(detail['series_work_count']),
        creator: user is Map<String, dynamic> ? _creatorFromUser(user) : null,
      );
    }
    return RemoteSeriesPage(
      items: works.values.toList(growable: false),
      cursor: _cursor(json, cursor),
      series: series,
    );
  }

  @override
  Future<RemoteCommentPage> comments({
    required String workId,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
  }) {
    _assertReady(credentials, 'Pixiv 评论需要先登录');
    return _commentsPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v3/illust/comments',
      queryParameters: {'illust_id': workId},
    );
  }

  @override
  Future<RemoteCommentPage> commentReplies({
    required String commentId,
    required RemoteCredentials credentials,
    RemotePageCursor? cursor,
  }) {
    _assertReady(credentials, 'Pixiv 评论回复需要先登录');
    return _commentsPage(
      credentials: credentials,
      cursor: cursor,
      path: '/v2/illust/comment/replies',
      queryParameters: {'comment_id': commentId},
    );
  }

  @override
  Future<RemoteCreator?> resolveCreatorFromUrl({
    required String url,
    required RemoteCredentials credentials,
  }) async {
    final id = pixivUserIdFrom(url);
    return id == null ? null : creatorDetail(id: id, credentials: credentials);
  }

  Future<RemoteSearchPage> _getIllustPage({
    required RemoteCredentials credentials,
    required String path,
    required Map<String, dynamic> queryParameters,
    RemotePageCursor? cursor,
  }) async {
    final response = await _get(
      credentials: credentials,
      cursor: cursor,
      path: path,
      queryParameters: queryParameters,
    );
    final json = response.data ?? const <String, dynamic>{};
    final values = json['illusts'];
    final items = values is List
        ? values
            .whereType<Map<String, dynamic>>()
            .map(_illustToRemoteWork)
            .where((work) => work.assets.isNotEmpty)
            .toList()
        : <RemoteWork>[];
    return RemoteSearchPage(items: items, cursor: _cursor(json, cursor));
  }

  Future<RemoteCommentPage> _commentsPage({
    required RemoteCredentials credentials,
    required String path,
    required Map<String, dynamic> queryParameters,
    RemotePageCursor? cursor,
  }) async {
    final response = await _get(
      credentials: credentials,
      cursor: cursor,
      path: path,
      queryParameters: queryParameters,
    );
    final json = response.data ?? const <String, dynamic>{};
    final values = json['comments'];
    return RemoteCommentPage(
      items: values is List
          ? values
              .whereType<Map<String, dynamic>>()
              .map(_comment)
              .toList(growable: false)
          : const [],
      cursor: _cursor(json, cursor),
      total: jsInt(json['total_comments']),
    );
  }

  RemoteComment _comment(Map<String, dynamic> json) {
    final user = json['user'];
    final parent = json['parent_comment'];
    final stamp = jsMap(json['stamp']);
    RemoteCommentAuthor? author;
    if (user is Map<String, dynamic>) {
      final images = jsMap(user['profile_image_urls']);
      author = RemoteCommentAuthor(
        id: '${user['id'] ?? ''}',
        name: jsString(user['name']) ?? 'Pixiv 用户',
        account: jsString(user['account']),
        avatarUrl: pixivMirrorUrl(jsImageUrl(images, 'medium', 'px_170x170', 'px_50x50')),
      );
    }
    return RemoteComment(
      id: '${json['id'] ?? ''}',
      text: jsString(json['comment']) ?? '',
      postedAt: jsString(json['date']),
      author: author,
      parent: parent is Map<String, dynamic> ? _comment(parent) : null,
      hasReplies: json['has_replies'] == true,
      stampUrl: jsString(stamp['stamp_url']),
    );
  }

  Future<Response<Map<String, dynamic>>> _get({
    required RemoteCredentials credentials,
    required String path,
    required Map<String, dynamic> queryParameters,
    RemotePageCursor? cursor,
  }) async {
    try {
      final next = cursor?.raw?.trim();
      if (next != null && next.isNotEmpty) {
        final uri = Uri.tryParse(next);
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host != 'app-api.pixiv.net') {
          throw const RemoteSourceException(
            RemoteSourceKind.pixiv,
            'Pixiv 分页地址无效',
          messageKey:'rInvalidPixivPagingUrl1440');
        }
        final response = await _dio.getUri<Map<String, dynamic>>(
          uri,
          options: Options(headers: _headers(credentials)),
        );
        return response;
      }
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: queryParameters,
        options: Options(headers: _headers(credentials)),
      );
      return response;
    } on DioException catch (error) {
      throw _exception(error);
    }
  }

  RemotePageCursor _cursor(
    Map<String, dynamic> json,
    RemotePageCursor? previous,
  ) {
    return RemotePageCursor(
      page: (previous?.page ?? 0) + 1,
      raw: jsString(json['next_url']),
    );
  }

  RemoteWork _illustToRemoteWork(Map<String, dynamic> json) {
    final id = '${json['id'] ?? ''}';
    final imageUrls = jsMap(json['image_urls']);
    final metaPages = json['meta_pages'];
    final assets = <RemoteAsset>[];
    if (metaPages is List && metaPages.isNotEmpty) {
      for (var index = 0; index < metaPages.length; index++) {
        final page = metaPages[index];
        if (page is! Map<String, dynamic>) continue;
        final urls = jsMap(page['image_urls']);
        final preview = jsImageUrl(urls, 'medium', 'large', 'square_medium');
        if (preview == null) continue;
        assets.add(_asset('$id-$index', urls, json, preview));
      }
    } else {
      final single = jsMap(json['meta_single_page']);
      final preview = jsImageUrl(imageUrls, 'medium', 'large', 'square_medium');
      if (preview != null) {
        assets.add(
          _asset(
            id,
            {
              ...imageUrls,
              if (single['original_image_url'] != null)
                'original': single['original_image_url'],
            },
            json,
            preview,
          ),
        );
      }
    }
    final tags = json['tags'];
    final user = json['user'];
    final seriesJson = json['series'];
    final xRestrict = jsInt(json['x_restrict']) ?? 0;
    return RemoteWork(
      source: source,
      id: id,
      sourceWorkId: id,
      title: jsString(json['title']) ?? 'Pixiv #$id',
      pageUrl: 'https://www.pixiv.net/artworks/$id',
      assets: assets,
      tags: tags is List
          ? tags
              .whereType<Map<String, dynamic>>()
              .map((tag) {
                return RemoteTag(
                  name: jsString(tag['name']) ?? '',
                  category: jsString(tag['translated_name']),
                  translatedName: jsString(tag['translated_name']),
                );
              })
              .where((tag) => tag.name.isNotEmpty)
              .toList()
          : const [],
      creator: user is Map<String, dynamic> ? _creatorFromUser(user) : null,
      canonicalCreatorKey:
          user is Map<String, dynamic> ? 'pixiv:${user['id'] ?? ''}' : null,
      rating: switch (xRestrict) { 1 => 'r18', 2 => 'r18g', _ => null },
      postedAt: jsString(json['create_date']),
      description: jsString(json['caption']),
      stats: RemoteWorkStats(
        bookmarks: jsInt(json['total_bookmarks']),
        views: jsInt(json['total_view']),
      ),
      importState: RemoteImportState.importable,
      isFavorite: json['is_bookmarked'] == true,
      series: seriesJson is Map<String, dynamic>
          ? RemoteSeriesSummary(
              id: '${seriesJson['id'] ?? ''}',
              title: jsString(seriesJson['title']) ?? 'Pixiv 系列',
            )
          : null,
      totalComments: jsInt(json['total_comments']),
      isAiGenerated: jsInt(json['illust_ai_type']) == 2,
      raw: json,
    );
  }

  RemoteAsset _asset(
    String id,
    Map<String, dynamic> urls,
    Map<String, dynamic> illust,
    String preview,
  ) {
    return RemoteAsset(
      id: id,
      previewUrl: pixivMirrorUrl(preview) ?? preview,
      squareMediumUrl: pixivMirrorUrl(jsString(urls['square_medium'])),
      mediumUrl: pixivMirrorUrl(jsString(urls['medium'])),
      largeUrl: pixivMirrorUrl(jsString(urls['large'])),
      originalUrl: pixivMirrorUrl(
          jsString(urls['original']) ?? jsString(urls['original_image_url'])),
      width: jsInt(illust['width']),
      height: jsInt(illust['height']),
      kind: jsString(illust['type']) == 'ugoira' ? 'ugoira' : 'image',
    );
  }

  RemoteCreator _creatorFromUser(
    Map<String, dynamic> user, {
    Map<String, dynamic>? profile,
  }) {
    final id = '${user['id'] ?? ''}';
    final name = jsString(user['name']) ?? jsString(user['account']) ?? id;
    final images = jsMap(user['profile_image_urls']);
    return RemoteCreator(
      source: source,
      id: id,
      name: name,
      displayName: name,
      siteUsername: jsString(user['account']),
      sourceUrl: 'https://www.pixiv.net/users/$id',
      profileUrl: 'https://www.pixiv.net/users/$id',
      avatarUrl: pixivMirrorUrl(jsImageUrl(images, 'medium', 'px_170x170', 'px_50x50')),
      backgroundUrl: pixivMirrorUrl(jsString(profile?['background_image_url'])),
      description: jsString(user['comment']) ?? jsString(profile?['comment']),
      totalWorks: jsInt(profile?['total_illusts']),
      totalManga: jsInt(profile?['total_manga']),
      totalBookmarks: jsInt(profile?['total_illust_bookmarks_public']),
      totalFollowing: jsInt(profile?['total_follow_users']),
      canonicalCreatorKey: 'pixiv:$id',
      isFollowed: user['is_followed'] == true,
      sourceAccounts: [
        RemoteSourceAccount(
          source: source,
          id: id,
          label: name,
          username: jsString(user['account']),
          worksLookupKey: id,
          url: 'https://www.pixiv.net/users/$id',
        ),
      ],
      raw: user,
    );
  }

  RemoteWork _fallbackWorkFromId(String id) {
    return RemoteWork(
      source: source,
      id: id,
      sourceWorkId: id,
      title: 'Pixiv #$id',
      pageUrl: 'https://www.pixiv.net/artworks/$id',
      assets: const [],
      tags: const [],
      importState: RemoteImportState.importable,
      raw: const {'fallback': true},
    );
  }

  RemoteCreator _fallbackCreator(String id) {
    return RemoteCreator(
      source: source,
      id: id,
      name: 'Pixiv $id',
      displayName: 'Pixiv $id',
      sourceUrl: 'https://www.pixiv.net/users/$id',
      profileUrl: 'https://www.pixiv.net/users/$id',
      canonicalCreatorKey: 'pixiv:$id',
    );
  }

  Map<String, String> _headers(RemoteCredentials credentials) {
    final token = credentials.pixivAccessToken?.trim();
    return <String, String>{
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token'
    };
  }

  void _assertReady(RemoteCredentials credentials, String message) {
    if (!credentials.hasPixivOAuth) {
      throw RemoteSourceException(source, message);
    }
  }

  RemoteSourceException _exception(DioException error) {
    final status = error.response?.statusCode;
    final message = switch (status) {
      400 => 'Pixiv 请求参数无效，请刷新后重试',
      401 || 403 => 'Pixiv 登录已失效或权限不足',
      429 => 'Pixiv 请求过于频繁，请稍后再试',
      _ => sanitizeRemoteError(
          error.response?.data ?? error.message ?? 'Pixiv 网络请求失败',
        ),
    };
    return RemoteSourceException(source, message, statusCode: status);
  }

  static String? pixivWorkIdFrom(String value) {
    return RegExp(r'(?:artworks/|illust_id=|^)(\d{5,})')
        .firstMatch(value.trim())
        ?.group(1);
  }

  static String? pixivUserIdFrom(String value) {
    return RegExp(r'(?:users/|member\.php\?id=|^)(\d{3,})')
        .firstMatch(value.trim())
        ?.group(1);
  }

  String _date(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)}';
  }
}
