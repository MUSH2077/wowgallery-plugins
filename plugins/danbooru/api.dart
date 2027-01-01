// Danbooru owns request/query semantics. Native pages are declared, never injected.
class DbFailure implements Exception {
  DbFailure(this.message, this.code, {this.messageKey});
  final String message, code;
  final String? messageKey;
}
bool dbWriteStarted=false;

// `only` replaces the default fields; keep every field consumed by dbPost.
const dbPostAttributes = 'id,created_at,file_url,large_file_url,preview_file_url,'
    'image_width,image_height,file_ext,file_size,tag_string,tag_string_artist,'
    'tag_string_copyright,tag_string_character,tag_string_general,tag_string_meta,'
    'rating,score,fav_count,up_score,down_score,source,uploader_id,uploader_name,'
    'is_pending,is_flagged,is_deleted,is_banned,parent_id,has_children,'
    'media_asset[duration,has_sound]';
String dbPostSelection({bool detail = false}) =>
    '$dbPostAttributes,artist_commentary[${detail ? 'original_title,original_description,translated_title,translated_description' : 'original_title'}]';

bool dbPostEndpoint(String path) => path == '/posts.json' ||
    RegExp(r'^/posts/\d+\.json$').hasMatch(path) ||
    ['/explore/posts/popular.json', '/explore/posts/viewed.json'].contains(path);

Future<dynamic> dbHttp(
  String path, {
  String method = 'GET',
  Map query = const {},
  Map? data,
  bool auth = false,
}) async {
  final credentials = await hostCall('credentials', {});
  final authorized =
      '${credentials['username'] ?? ''}'.isNotEmpty &&
      '${credentials['apiKey'] ?? ''}'.isNotEmpty;
  if (auth && !authorized) throw DbFailure('请先保存用户名与 API Key', 'auth');
  if(method!='GET') dbWriteStarted=true;
  final response = await hostCall('http', {
    'method': method,
    'url': 'https://danbooru.donmai.us$path',
    'query': method == 'GET' && dbPostEndpoint(path)
        ? {...query, 'only': query['only'] ?? dbPostSelection()}
        : query,
    'data': data,
    'allowHttpErrors': true,
    'redirectPolicy': 'reject',
    'minimumIntervalMs': 1000,
    'headers': {
      'Accept': 'application/json',
      'User-Agent': 'WowGallery/1.0',
      if (authorized)
        'Authorization':
            'Basic ${base64Encode(utf8.encode('${credentials['username']}:${credentials['apiKey']}'))}',
    },
  });
  final status = response['status'];
  // A rejected mutation has not committed. A failed later GET stays unknown.
  if(method!='GET' && [400,401,403,404,409,422,429].contains(status)) dbWriteStarted=false;
  if (status == 401) throw DbFailure('登录失效或 API Key 无效', 'auth');
  if (status == 403) throw DbFailure('账号等级、API Key 操作或 IP 权限不足', 'permission');
  if (status == 404 || status == 410)
    throw DbFailure('内容不存在、已删除或不可见', 'content');
  if (status == 429) throw DbFailure('Danbooru 限流，请稍后重试', 'rate_limit');
  if (status == 422) throw DbFailure('查询或提交未被接受，请检查条件与账号限制', 'query');
  if (status is! num || status >= 500)
    throw DbFailure('Danbooru 服务暂不可用', 'source');
  if (status < 200 || status >= 300)
    throw DbFailure('Danbooru 请求未成功', 'protocol');
  final result = response['data'];
  if (result is Map &&
      (result['success'] == false || result['error'] != null)) {
    throw DbFailure('Danbooru 拒绝了此请求', 'query');
  }
  return result;
}

List<Map<String, dynamic>> dbRows(dynamic raw) {
  if (raw is! List || raw.any((v) => v is! Map))
    throw DbFailure('站点返回结构已变化', 'protocol');
  return raw.map((v) => Map<String, dynamic>.from(v)).toList();
}

Future<Map> dbProfile() async {
  final profile = await dbHttp('/profile.json', auth: true);
  if (profile is! Map || profile['id'] is! num)
    throw DbFailure('未能读取当前账号', 'protocol');
  return profile;
}

Map<String, dynamic> dbReadDescription() {
  final description = dbLegacyDescription();
  description['playback'] = {'containers': ['video/mp4', 'video/webm']};
  description['operations'] = [
    'browse',
    'search',
    'getWork',
    'resolveMedia',
    'creator',
    'creatorWorks',
    'resolveCreator',
    'discoverCreatorLinks',
    'searchSuggestions',
    'trendingTags',
    'relatedTags',
    'tagAliases',
    'tagImplicationsOut',
    'tagImplicationsIn',
    'pools',
    'poolWorks',
    'parentWork',
    'childWorks',
    'postPools',
    'wiki',
    'commentary',
    'notes',
    'accountInfo',
  ];
  description['search'] = {
    'defaultEntry': 'home',
    'targets': [
      {'id': 'works', 'label': '作品', 'labelKey':'rWork686'},
    ],
    'suggestions': true,
    'scope': 'Danbooru 远端标签查询；条件数量由账号等级决定', 'scopeKey':'rDanbooruRemoteTagQueryConditionCountDepends1422',
    'inputs': [
      {'type': 'work', 'kind': 'numeric'},
      {
        'type': 'work',
        'kind': 'url',
        'hosts': ['danbooru.donmai.us'],
        'pathMarker': 'posts',
      },
    ],
  };
  description['entries'] = [
    {'id': 'home', 'label': '最新作品', 'labelKey':'rLatestWorks1387', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'ranking', 'label': '当前热门', 'labelKey':'rTrendingNow852', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'popular', 'label': '历史热门', 'labelKey':'rHistoricallyPopular986', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'viewed', 'label': '浏览量榜单', 'labelKey':'rViewCountRanking995', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
    {'id': 'tags', 'label': '热门搜索标签', 'labelKey':'rPopularSearchTags1110'},
    {'id': 'pools', 'label': '图池', 'labelKey':'rPools1204'},
    {'id': 'favorites', 'label': '我的收藏', 'labelKey':'rMyFavorites1255', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2}},
  ];
  description['navigation'] = {
    'startDestination': 'home',
    'destinations': [
      {
        'id': 'home',
        'label': '作品', 'labelKey':'rWork686',
        'icon': 'home',
        'entries': ['home'],
      },
      {
        'id': 'ranking',
        'label': '发现', 'labelKey':'rDiscover889',
        'icon': 'discover',
        'entries': ['ranking', 'popular', 'viewed', 'tags', 'pools'],
      },
      {
        'id': 'favorites',
        'section': 'personal',
        'label': '收藏', 'labelKey':'rFavorite449',
        'icon': 'favorites',
        'entries': ['favorites'],
      },
      {'id': 'settings', 'label': '设置', 'labelKey':'rSettings433', 'icon': 'settings', 'kind': 'settings'},
    ],
  };
  final filters = [
    {'key':'mediaRange','label':'媒体范围（已加载结果）', 'labelKey':'rMediaScopeLoadedResults343','type':'select','scope':'loaded','dataKey':'mediaKinds','match':'contains','inactiveValue':'all','default':'all',
      'options':[{'value':'image','label':'图片', 'labelKey':'rImage500'},{'value':'video','label':'视频', 'labelKey':'rVideo447'},{'value':'all','label':'全部', 'labelKey':'rAll400'}]},
    {
      'key': 'rating',
      'type': 'select',
      'label': '内容分级', 'labelKey':'rContentRating1038',
      'options': [
        {'value': 'all', 'label': '不限', 'labelKey':'rNoLimit84'},
        {'value': 'g', 'label': 'General · 普通', 'labelKey':'rGeneralGeneral1428'},
        {'value': 's', 'label': 'Sensitive · 敏感', 'labelKey':'rSensitiveSensitive1468'},
        {'value': 'q', 'label': 'Questionable · 限制级', 'labelKey':'rQuestionableRestricted1463'},
        {'value': 'e', 'label': 'Explicit · 成人', 'labelKey':'rExplicitAdult1427'},
      ],
    },
    {'key': 'score', 'label': '评分条件', 'labelKey':'rRatingCondition1053', 'hint': '例如 >=10', 'hintKey':'rForExample988'},
    {'key': 'favcount', 'label': '收藏数条件', 'labelKey':'rBookmarkCountCondition1155', 'hint': '例如 >=20', 'hintKey':'rForExample989'},
    {'key': 'date', 'label': '收录日期范围', 'labelKey':'rCollectionDateRange1162', 'hint': '例如 2026-10-01..2026-10-10', 'hintKey':'rForExample990'},
    {'key': 'width', 'label': '宽度条件', 'labelKey':'rWidthCondition967'},
    {'key': 'height', 'label': '高度条件', 'labelKey':'rHeightCondition911'},
    {
      'key': 'filetype',
      'type': 'select',
      'label': '文件类型', 'labelKey':'rFileType1254',
      'options': [
        {'value': '', 'label': '不限', 'labelKey':'rNoLimit84'},
        {'value': 'jpg', 'label': 'JPEG'},
        {'value': 'png', 'label': 'PNG'},
        {'value': 'gif', 'label': 'GIF'},
        {'value': 'mp4', 'label': 'MP4 视频', 'labelKey':'rMpVideo1435'},
        {'value': 'webm', 'label': 'WebM 视频', 'labelKey':'rWebmVideo1473'},
      ],
    },
  ];
  final sorts = [
    {'value': 'id', 'label': '最新收录', 'labelKey':'rLatestCollected1386', 'reverse': 'id_asc'},
    {'value': 'score', 'label': '评分', 'labelKey':'rRating362', 'reverse': 'score_asc'},
    {'value': 'favcount', 'label': '收藏数量', 'labelKey':'rBookmarkCount1154', 'reverse': 'favcount_asc'},
    {'value': 'rank', 'label': '当前热门', 'labelKey':'rTrendingNow852'},
    {'value': 'random', 'label': '随机', 'labelKey':'rRandom1179'},
  ];
  description['browseSpecs'] = [
    for (final operation in ['browse', 'search', 'creatorWorks'])
      {
        'operation': operation,
        'emptyPageLimit': 3,
        'filters': filters,
        'sorts': sorts,
      },
    {
      'operation': 'browse',
      'entry': 'popular',
      'emptyPageLimit': 3,
      'filters': [
        {'key': 'date', 'type': 'date', 'label': '热门日期', 'labelKey':'rPopularDate1109'},
        {
          'key': 'scale',
          'type': 'select',
          'label': '统计范围', 'labelKey':'rStatisticsScope1197',
          'default': 'day',
          'options': [
            {'value': 'day', 'label': '日', 'labelKey':'rDay1115'},
            {'value': 'week', 'label': '周', 'labelKey':'rWeek1378'},
            {'value': 'month', 'label': '月', 'labelKey':'rMonth1336'},
          ],
        },
      ],
    },
    {
      'operation': 'browse',
      'entry': 'viewed',
      'emptyPageLimit': 3,
      'filters': [
        {'key': 'date', 'type': 'date', 'label': '浏览日期', 'labelKey':'rBrowseDate996'},
      ],
    },
    {
      'operation': 'browse',
      'entry': 'pools',
      'filters': [
        {'key': 'name', 'label': '图池名称', 'labelKey':'rPoolName1205'},
      ],
    },
    {'operation': 'poolWorks', 'emptyPageLimit': 3, 'filters': [], 'sorts': []},
  ];
  description['auth'] = {
    'kind': 'form',
    'label': '用户名 / API Key', 'labelKey':'rUsernameApiKey1324',
    'credentialKeys': ['username', 'apiKey'],
    'statusOperation': 'accountInfo',
  };
  description['settings'] = [
    {'key': 'username', 'group': 'account', 'label': '用户名', 'labelKey':'rUsername1323', 'secret': true},
    {
      'key': 'apiKey',
      'group': 'account',
      'label': 'API Key',
      'secret': true,
      'hint': '操作权限和 IP 限制由 Danbooru API Key 决定', 'hintKey':'rActionPermissionsAndIpRestrictionsDependOn774',
    },
    {
      'key': 'defaultTags',
      'group': 'search',
      'label': '默认标签', 'labelKey':'rDefaultTags1023',
      'hint': '明确输入的评分和排序优先', 'hintKey':'rExplicitRatingAndSortingTakePriority1021',
    },
    {
      'key': 'defaultSort',
      'group': 'search',
      'type': 'select',
      'default': 'id',
      'label': '默认排序方式',
      'labelKey': 'settingDefaultSort',
      'options': [
        {'value': 'id', 'label': '最新收录', 'labelKey': 'rLatestCollected1386'},
        {'value': 'score', 'label': '评分', 'labelKey': 'rRating362'},
        {'value': 'favcount', 'label': '收藏数量', 'labelKey': 'rBookmarkCount1154'},
        {'value': 'rank', 'label': '当前热门', 'labelKey': 'rTrendingNow852'},
        {'value': 'random', 'label': '随机', 'labelKey': 'rRandom1179'},
      ],
    },
    {
      'key': 'minScore',
      'group': 'search',
      'type': 'slider',
      'integer': true,
      'min': 0,
      'max': 200,
      'step': 5,
      'default': 0,
      'label': '默认最低评分',
      'labelKey': 'settingMinScore',
      'hint': '仅显示评分不低于此值的作品（0 表示不限；显式输入 score 条件时优先）',
      'hintKey': 'settingMinScoreHint',
    },
    {
      'key': 'defaultRatings',
      'group': 'content',
      'type': 'multiselect',
      'default': ['g'],
      'label': '默认允许的内容分级',
      'labelKey': 'settingDefaultRatings',
      'hint': '可多选；全部选中时不附加 rating 限制，节省标签查询配额',
      'hintKey': 'settingDefaultRatingsHint',
      'options': [
        {'value': 'g', 'label': 'General · 普通', 'labelKey':'rGeneralGeneral1428'},
        {'value': 's', 'label': 'Sensitive · 敏感', 'labelKey':'rSensitiveSensitive1468'},
        {'value': 'q', 'label': 'Questionable · 限制级', 'labelKey':'rQuestionableRestricted1463'},
        {'value': 'e', 'label': 'Explicit · 成人', 'labelKey':'rExplicitAdult1427'},
      ],
    },
    {
      'key': 'hideBannedPosts',
      'group': 'content',
      'type': 'boolean',
      'default': false,
      'label': '隐藏已封禁 / 已删除作品',
      'labelKey': 'settingHideBannedPosts',
      'hint': '在作品流与搜索结果中过滤已封禁或已删除条目',
      'hintKey': 'settingHideBannedPostsHint',
    },
    {
      'key': 'downloadAfterBookmark',
      'group': 'download',
      'type': 'boolean',
      'default': false,
      'label': '收藏后自动下载',
      'labelKey': 'settingDownloadAfterBookmark',
    },
    {
      'key': 'bookmarkAfterDownload',
      'group': 'download',
      'type': 'boolean',
      'default': false,
      'label': '下载时自动收藏',
      'labelKey': 'settingBookmarkAfterDownload',
    },
  ];
  description['actions'] = [];
  description['presentation'] = {
    'browse': {
      'layoutPreset': 'editorial_masonry',
      'layoutConfig': {
        'layout': 'image', 'columns': 2, 'columnsLandscape': 4,
        'cardStyle': 'standard', 'spacingDp': 4, 'tileRadius': 6,
        'showTitle': false, 'showCreator': false,
        'showSourceBadge': false, 'showTime': false,
      },
    },
    'chrome': {
      'headerStyle': 'compact',
      'floatingNav': false,
      'searchBarStyle': 'pill',
      'browseTabsStyle': 'swipeableTabs',
    },
    'workDetail': {'preset': 'standard'},
    'actionPolicy': {
      'primaryOrder': [
        'interaction:favorite',
        'interaction:vote',
        'download',
        'host-import',
      ],
    },
    'viewer': {
      'blocks': [
        {
          'id': 'annotations',
          'type': 'media',
          'role': 'annotations',
          'operation': 'notes',
        },
      ],
    },
    'work.information': {
      'order': ['activity', 'origin', 'title', 'statistics', 'interactions',
        'creator', 'library', 'actions', 'tags', 'body', 'translation',
        'comments', 'series', 'contributors'],
      'blocks': [
        {'id': 'body', 'type': 'body', 'dataKey': 'commentary.original',
          'label': '原文', 'labelKey': 'originalText'},
        {'id': 'translation', 'type': 'body', 'dataKey': 'commentary.translated',
          'label': '译文', 'labelKey': 'translatedText'},
        {'id': 'contributors', 'type': 'profile', 'dataKey': 'contributors'},
        {'id': 'relationshipNotice', 'type': 'body', 'dataKey': 'relationshipNotice.notice',
          'label': '作品关系', 'labelKey': 'relationshipLabel'},
        {'id': 'relationships', 'type': 'actions', 'dataKey': 'relationshipActions'},
      ],
    },
  };
  return description;
}

Map<String, dynamic> dbTagCategoryUi(dynamic category) {
  final key = {
    '0': 'rGeneral1297', 'general': 'rGeneral1297',
    '1': 'rCreator695', 'artist': 'rCreator695',
    '3': 'rWork686', 'copyright': 'rWork686',
    '4': 'rCharacter953', 'character': 'rCharacter953',
    '5': 'rMetadata1327', 'meta': 'rMetadata1327',
  }['$category'];
  return {
    // Preserve the legacy data field; only the explicit UI label is localized.
    'category': key == null
        ? (category == null ? null : '$category')
        : pluginTextFallback(key),
    if (key != null) 'typeLabel': pluginTextFallback(key),
    if (key != null) 'typeLabelKey': key,
  };
}

Map<String, dynamic> dbPost(Map raw) {
  final output = workJson(
    DanbooruRemoteAdapter()._postToRemoteWork(Map<String, dynamic>.from(raw)),
  );
  final video = ['mp4','webm'].contains(raw['file_ext']);
  final commentary = raw['artist_commentary'] is Map
      ? raw['artist_commentary'] as Map
      : {};
  final originalBody = dbCommentaryText(commentary['original_description']);
  final translatedBody = dbCommentaryText([
    commentary['translated_title'], commentary['translated_description'],
  ].where((value) => value is String && value.trim().isNotEmpty).join('\n\n'));
  if (originalBody.isNotEmpty || translatedBody.isNotEmpty) {
    output['commentary'] = {
      if (originalBody.isNotEmpty) 'original': originalBody,
      if (translatedBody.isNotEmpty) 'translated': translatedBody,
    };
  }
  output['mediaKinds'] = [video ? 'video' : 'image'];
  if(video) {
    final mime = raw['file_ext']=='mp4' ? 'video/mp4' : 'video/webm';
    final metadata = raw['media_asset'] is Map ? raw['media_asset'] : {};
    final duration = metadata['duration'];
    final sound = metadata['has_sound'] ?? raw['has_sound'];
    final original = raw['file_url'];
    final poster = raw['preview_file_url'];
    output['assets'] = [{
      'id':'${raw['id']}', 'mediaKind':'video', 'kind':'video','mimeType':mime,
      'width':raw['image_width'],'height':raw['image_height'],
      if(duration is num && duration>=0) 'durationMs':(duration*1000).round(),
      if(sound is bool) 'hasAudio':sound,
      'loop':false,
      if(poster is String && poster.isNotEmpty) 'thumbnailResource':{'kind':'http','locator':poster,'quality':'thumbnail','mimeType':'image/jpeg'},
      if(poster is String && poster.isNotEmpty) 'thumbnailUrl':poster,
      if(poster is String && poster.isNotEmpty) 'previewUrl':poster,
      if(original is String && original.isNotEmpty) 'originalUrl':original,
      'variants':[
        if(original is String && original.isNotEmpty) {'id':'original','label':'原文件', 'labelKey':'rOriginalFile1330','mimeType':mime,'purposes':['playback','download'],
          'width':raw['image_width'],'height':raw['image_height'],'fileSize':raw['file_size']}
      ],
      if(original is! String || original.isEmpty) 'playbackUnavailableReason':'原文件不可见或没有访问权限', if (original is! String || original.isEmpty) 'playbackUnavailableReasonKey':'rOriginalFileIsUnavailableOrUnauthorized1331',
    }];
    output['pageCount']=1;
  }
  output.remove('isFavorite'); // Post JSON has no reliable favorite field.
  output['stats'] = {
    'score': raw['score'],
    'bookmarks': raw['fav_count'],
    'upvotes': raw['up_score'],
    'downvotes': raw['down_score'] is num ? raw['down_score'].abs() : null,
  };
  output['extensions'] = {
    'uploaderId': raw['uploader_id'],
    'status': [
      if (raw['is_pending'] == true) 'pending',
      if (raw['is_flagged'] == true) 'flagged',
      if (raw['is_deleted'] == true) 'deleted',
      if (raw['is_banned'] == true) 'banned',
    ],
    'parentId': raw['parent_id'],
    'hasChildren': raw['has_children'] == true,
  };
  final artists = '${raw['tag_string_artist'] ?? ''}'
      .split(RegExp(r'\s+'))
      .where((v) => v.isNotEmpty)
      .toList();
  output['contributors'] = [
    for (final name in artists.length > 1 ? artists : [])
      {
        'label': '作者标签', 'labelKey':'rCreatorTags1401',
        'value': name,
        'url': 'https://danbooru.donmai.us/artists?search[name]=$name',
      },
    if (raw['uploader_id'] != null)
      {
        'label': '投稿者', 'labelKey':'rUploader1200',
        'value': '${raw['uploader_name'] ?? raw['uploader_id']}',
        'url': 'https://danbooru.donmai.us/users/${raw['uploader_id']}',
      },
    if ('${raw['source'] ?? ''}'.isNotEmpty)
      {'label': '原始来源', 'labelKey':'rOriginalSource1329', 'value': raw['source'], 'url': raw['source']},
    {
      'label': '作品状态', 'labelKey':'rWorkState1398',
      'value': raw['is_deleted'] == true
          ? '已删除'
          : raw['is_banned'] == true
          ? '已封禁'
          : raw['is_pending'] == true
          ? '待审核'
          : raw['is_flagged'] == true
          ? '已标记'
          : '正常',
    },
  ];
  output['tags'] = [
    for (final category in [
      'artist',
      'copyright',
      'character',
      'general',
      'meta',
    ])
      for (final name in '${raw['tag_string_$category'] ?? ''}'.split(
        RegExp(r'\s+'),
      ))
        if (name.isNotEmpty) {'name': name, ...dbTagCategoryUi(category)},
  ];
  return output;
}

// Commentary is DText/plain author content, not trusted HTML. Preserve its text.
String dbCommentaryText(dynamic value) => value is! String ? '' : value.trim()
    .replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
    .replaceAll('\r\n', '\n').replaceAll('\n', '<br>');

Future<void> dbValidateQuery(String query, bool signedIn) async {
  // Complex native grammar remains authoritative on the server; never flatten it.
  if(RegExp(r'["()]|\b(and|or|not)\b',caseSensitive:false).hasMatch(query)) return;
  final free = [
    'rating',
    'id',
    'date',
    'age',
    'score',
    'favcount',
    'width',
    'height',
    'mpixels',
    'ratio',
    'filesize',
    'filetype',
    'parent',
    'child',
    'status',
    'limit','is','md5','duration','upvote','downvotes','embedded','tagcount','pixiv_id','pixiv',
  ];
  var counted = 0;
  for (final token in query.split(RegExp(r'\s+')).toSet()) {
    if (token.isEmpty) continue;
    final name = token.replaceFirst(RegExp(r'^[-~]'), '').split(':').first;
    if (!token.contains(':') || !free.contains(name)) counted++;
  }
  // Anonymous and signed-in limits both allow at least two counted tags.
  // A profile lookup would occupy a second rate-limited slot on every page.
  if (counted <= 2) return;
  final profile = signedIn ? await dbProfile() : null;
  // Prefer the explicit cap. Account-level rules can change independently
  // of the plugin, so leave an omitted cap to the posts endpoint.
  final limit = profile == null ? 2 : profile['tag_query_limit'];
  if (limit is num && limit > 0 && counted > limit)
    throw DbFailure('此账号最多查询 $limit 个计数标签；当前为 $counted 个，请减少条件', 'query');
}

String dbEffectiveQuery(Map parameters, Map config) {
  final values = {...parameters};
  var query = dbQuery(values, config);
  for (final key in [
    'score',
    'favcount',
    'date',
    'width',
    'height',
    'filetype',
  ]) {
    if ('${values[key] ?? ''}'.isNotEmpty &&
        !RegExp('(^|\\s)-?$key:').hasMatch(query))
      query = '$query $key:${values[key]}'.trim();
  }
  final minScore = config['minScore'] is num
      ? (config['minScore'] as num).toInt()
      : int.tryParse('${config['minScore'] ?? 0}') ?? 0;
  if (minScore > 0 &&
      '${values['score'] ?? ''}'.isEmpty &&
      !RegExp(r'(^|\s)-?score:').hasMatch(query)) {
    query = '$query score:>=$minScore'.trim();
  }
  return query;
}

int dbPage(Map parameters) => parameters['cursor'] is Map
    ? parameters['cursor']['nextPage'] ?? parameters['cursor']['page'] ?? 1
    : 1;
Future<Map<String, dynamic>> dbPostPage(
  String query,
  Map parameters, {
  String path = '/posts.json',
  Map extra = const {},
  bool requireAuth = false,
  bool hideBanned = false,
}) async {
  final rows = dbRows(
    await dbHttp(
      path,
      auth: requireAuth,
      query: {
        if (query.isNotEmpty) 'tags': query,
        'limit': 30,
        'page': dbPage(parameters),
        ...extra,
      },
    ),
  );
  return {
    'items': [
      for (final row in rows)
        if (row['id'] != null &&
            (!hideBanned ||
                (row['is_banned'] != true && row['is_deleted'] != true)) &&
            (row['file_url'] != null ||
                row['large_file_url'] != null ||
                row['preview_file_url'] != null))
          dbPost(row),
    ],
    'cursor': rows.length < 30 ? null : {'nextPage': dbPage(parameters) + 1},
  };
}

Future<Map> dbPoolWorks(String id, Map parameters) async {
  final pool = await dbHttp('/pools/$id.json');
  if (pool is! Map || pool['post_ids'] is! List)
    throw DbFailure('图池顺序不可用', 'protocol');
  final ids = pool['post_ids'] as List;
  final offset = (dbPage(parameters) - 1) * 30;
  final batch = ids.skip(offset).take(30).toList();
  final rows = batch.isEmpty
      ? <Map<String, dynamic>>[]
      : dbRows(
          await dbHttp(
            '/posts.json',
            query: {'tags': 'id:${batch.join(',')}', 'limit': 30},
          ),
        );
  return {
    'series': {'id': id, 'title': pool['name']},
    'items': [
      for (final postId in batch)
        for (final row in rows)
          if (row['id'] == postId) dbPost(row),
    ],
    'cursor': offset + batch.length < ids.length
        ? {'nextPage': dbPage(parameters) + 1}
        : null,
    'warning': pool['description'],
  };
}

Future<dynamic> dbReadExtra(Map request) async {
  final operation = '${request['operation']}';
  final parameters = request['parameters'] ?? {};
  final config = request['config'] ?? {};
  final id = '${parameters['id'] ?? ''}';
  if (operation == 'describe') return pluginDescription();
  if (operation == 'parentWork') return await dbParentWork(id);
  if (operation == 'childWorks') return await dbChildWorks(id, parameters);
  if (operation == 'postPools') return await dbPostPools(id, parameters);
  if (['tagAliases', 'tagImplicationsOut', 'tagImplicationsIn'].contains(operation)) {
    return await dbTagRelations(operation, parameters);
  }
  if(operation=='resolveMedia') {
    final raw=await dbHttp('/posts/${parameters['workId']}.json');
    if(raw is! Map || raw['id']==null) throw DbFailure('作品数据无效','protocol');
    if(['mp4','webm'].contains(raw['file_ext'])) {
      if('${raw['id']}'!='${parameters['assetId'] ?? parameters['id']}') throw DbFailure('作品中没有所选媒体','content');
      if(parameters['quality']=='thumbnail') {
        final poster=raw['preview_file_url'];
        if(poster is! String || poster.isEmpty) throw DbFailure('此视频没有可用封面','content');
        return {'kind':'http','locator':poster,'quality':'thumbnail','mimeType':'image/jpeg'};
      }
      if(!['playback','download'].contains(parameters['purpose'])) throw DbFailure('请选择播放或保存视频','unsupported');
      if(parameters['variantId']!=null && parameters['variantId']!='original') throw DbFailure('所选版本不可用','content');
      final url=raw['file_url'];
      if(url is! String || url.isEmpty) throw DbFailure('原文件不可见或没有访问权限','permission');
      return {'kind':'http','locator':url,'quality':'original','mimeType':raw['file_ext']=='mp4' ? 'video/mp4' : 'video/webm'};
    }
    if('${raw['id']}'!='${parameters['assetId'] ?? parameters['id']}') throw DbFailure('作品中没有所选媒体','content');
    final original = {'url': raw['file_url'], 'quality': 'original'};
    final preview = {'url': raw['large_file_url'], 'quality': 'preview'};
    final thumbnail = {'url': raw['preview_file_url'], 'quality': 'thumbnail'};
    final requested = parameters['quality'] ?? 'original';
    final candidates = requested == 'thumbnail'
        ? [thumbnail, preview, original]
        : requested == 'original'
        ? [original, preview, thumbnail]
        : [preview, thumbnail, original];
    final selected = candidates.firstWhere(
      (candidate) => candidate['url'] is String && (candidate['url'] as String).isNotEmpty,
      orElse: () => <String, dynamic>{},
    );
    final url = selected['url'];
    if (url is! String || url.isEmpty) throw DbFailure('此媒体资源不可见', 'permission');
    final quality = selected['quality'];
    final mime = quality == 'thumbnail' ? 'image/jpeg' :
      {'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','gif':'image/gif','webp':'image/webp','avif':'image/avif','zip':'application/zip'}[raw['file_ext']] ?? 'application/octet-stream';
    return {'kind':'http','locator':url,'quality':quality,'mimeType':mime,'headers':mediaHeaders()};
  }
  if (operation == 'accountInfo') {
    final profile = await dbProfile();
    return {
      'id': '${profile['id']}',
      'name': profile['name'],
      'level': profile['level_string'],
      'tagQueryLimit': profile['tag_query_limit'],
      'notice': '账号等级与 API Key 操作权限分别生效', 'noticeKey':'rAccountLevelAndApiKeyPermissionsApply1351',
    };
  }
  if (operation == 'creatorWorks') {
    final query = dbEffectiveQuery({...parameters, 'query': id}, config);
    return await dbPostPage(
      query,
      parameters,
      hideBanned: config['hideBannedPosts'] == true,
    );
  }
  if (operation == 'search' || operation == 'browse') {
    final entry = '${parameters['entry'] ?? 'home'}';
    if (operation == 'browse' && entry == 'pools')
      return await dbReadExtra({...request, 'operation': 'pools'});
    if (operation == 'browse' && entry == 'tags')
      return await dbReadExtra({...request, 'operation': 'trendingTags'});
    if (operation == 'browse' && entry == 'favorites')
      throw DbFailure('请先登录此来源以读取收藏', 'auth');
    var query = dbEffectiveQuery(parameters, config);
    if (operation == 'browse' &&
        entry == 'ranking' &&
        !RegExp(r'(^|\s)(order|ordpool|ordfavgroup):').hasMatch(query))
      query = '$query order:rank'.trim();
    if (operation == 'browse' && ['popular', 'viewed'].contains(entry)) {
      query=dbEffectiveQuery({...parameters}..remove('date'),config);
      if (entry == 'viewed') {
        final rows = dbRows(
          await dbHttp(
            '/explore/posts/viewed.json',
            query: {if (parameters['date'] != null) 'date': parameters['date']},
          ),
        );
        return {
          'items': await dbRankedItems(rows, query),
          'cursor': null,
          'warning': '按站点榜单顺序；默认条件仅匹配这批榜单作品', 'warningKey':'rUseSiteRankingOrderDefaultConditionsMatch743',
        };
      }
      final result = await dbPostPage(
        '',
        parameters,
        path: '/explore/posts/$entry.json',
        extra: {
          if (parameters['date'] != null) 'date': parameters['date'],
          if (entry == 'popular') 'scale': parameters['scale'] ?? 'day',
        },
      );
      final ids = result['items'].map((v) => '${v['id']}').toList();
      if (query.isNotEmpty && ids.isNotEmpty) {
        final filtered = dbRows(
          await dbHttp(
            '/posts.json',
            query: {'tags': 'id:${ids.join(',')} $query', 'limit': 200},
          ),
        );
        result['items'] = [
          for (final postId in ids)
            for (final row in filtered)
              if ('${row['id']}' == postId) dbPost(row),
        ];
      }
      result['warning'] = '按站点榜单顺序；默认条件仅匹配本页榜单作品';
      return result;
    }
    final credentials = await hostCall('credentials', {});
    final signedIn = '${credentials['apiKey'] ?? ''}'.isNotEmpty;
    await dbValidateQuery(query, signedIn);
    return await dbPostPage(
      query,
      parameters,
      requireAuth: signedIn,
      hideBanned: config['hideBannedPosts'] == true,
    );
  }
  if (operation == 'searchSuggestions') {
    final input = '${parameters['query'] ?? ''}';
    final prefix = input.startsWith('-')
        ? '-'
        : input.startsWith('~')
        ? '~'
        : '';
    final rows = dbRows(
      await dbHttp(
        '/autocomplete.json',
        query: {
          'search[type]': 'tag_query',
          'search[query]': prefix.isEmpty ? input : input.substring(1),
          'limit': 20,
        },
      ),
    );
    return {
      'tags': [
        for (final row in rows)
          if (row['value'] is String)
            {
              'name': row['label'] ?? row['value'],
              'value': '$prefix${row['value']}',
              ...dbTagCategoryUi(row['category']),
              'count': row['post_count'],
              'alias': row['antecedent'],
            },
      ],
    };
  }
  if (operation == 'trendingTags') {
    final raw = await dbHttp(
      '/explore/posts/searches.json',
      query: {if (parameters['date'] != null) 'date': parameters['date']},
    );
    if (raw is! List) throw DbFailure('热门标签返回结构已变化', 'protocol');
    return {
      'tags': [
        for (final row in raw)
          if (row is List && row.length >= 2)
            {
              'name': '${row[0]}', 'nameKey':'r0', 'nameArgs':{'p0':row[0]},
              'count': row[1] is num ? row[1].toInt() : row[1],
              'countLabel': '次搜索', 'countLabelKey':'rSearches842',
            }
          else if (row is Map && row['query'] is String)
            {
              'name': row['query'],
              'count': row['count'] is num ? row['count'].toInt() : row['count'],
              'countLabel': '次搜索', 'countLabelKey':'rSearches842',
            },
      ],
    };
  }
  if (operation == 'relatedTags') {
    final raw = await dbHttp(
      '/related_tag.json',
      query: {'query': parameters['query']},
    );
    if (raw is! Map || raw['related_tags'] is! List)
      throw DbFailure('相关标签数据无效', 'protocol');
    return {
      'tags': [
        for (final row in raw['related_tags'])
          if (row is Map && row['tag'] is Map)
            {
              'name': row['tag']['name'],
              'count': row['tag']['post_count'],
              ...dbTagCategoryUi(row['tag']['category']),
            },
      ],
    };
  }
  if (operation == 'pools') {
    final rows = dbRows(
      await dbHttp(
        '/pools.json',
        query: {
          'limit': 30,
          'page': dbPage(parameters),
          if ('${parameters['name'] ?? parameters['query'] ?? ''}'.isNotEmpty)
            'search[name_matches]':
                '*${parameters['name'] ?? parameters['query']}*',
        },
      ),
    );
    return {
      'records': [
        for (final row in rows)
          {
            'id': '${row['id']}',
            'title': row['name'],
            'subtitle':
                '${row['post_count'] ?? (row['post_ids'] as List? ?? []).length} 个作品 · ${row['description'] ?? ''}', 'subtitleKey':'rWorks715', 'subtitleArgs':{'p0':row['post_count'] ?? (row['post_ids'] as List? ?? []).length,'p1':row['description'] ?? ''},
            'browseOperation': 'poolWorks',
          },
      ],
      'cursor': rows.length < 30 ? null : {'nextPage': dbPage(parameters) + 1},
    };
  }
  if (operation == 'poolWorks') return parameters['focusId'] != null
    ? await dbFocusedPoolWorks(id, parameters) : await dbPoolWorks(id, parameters);
  if (operation == 'wiki') {
    final rows = dbRows(
      await dbHttp(
        '/wiki_pages.json',
        query: {'search[title]': parameters['query'] ?? id, 'limit': 1},
      ),
    );
    return {
      'records': [
        for (final row in rows)
          {
            'kind': 'article',
            'id': '${row['id']}',
            'title': row['title'],
            'description': row['body'],
            'pageUrl': 'https://danbooru.donmai.us/wiki_pages/${row['id']}',
          },
      ],
    };
  }
  if (operation == 'commentary') {
    final rows = dbRows(
      await dbHttp('/artist_commentaries.json', query: {'search[post_id]': id}),
    );
    return {
      'records': [
        for (final row in rows)
          {
            'kind': 'article',
            'id': '${row['id']}',
            'title': row['original_title'] ?? '作者原文',
            'description':
                '${row['original_description'] ?? ''}\n\n${row['translated_title'] ?? ''}\n${row['translated_description'] ?? ''}',
            'pageUrl': 'https://danbooru.donmai.us/posts/$id',
          },
      ],
    };
  }
  if (operation == 'notes') {
    final rows = dbRows(
      await dbHttp(
        '/notes.json',
        query: {
          'search[post_id]': id,
          'search[is_active]': true,
          'limit': 1000,
        },
      ),
    );
    return {
      'annotations': [
        for (final row in rows)
          {
            'id': '${row['id']}',
            'assetId': id,
            'x': row['x'],
            'y': row['y'],
            'width': row['width'],
            'height': row['height'],
            'body': row['body'],
          },
      ],
      'records': [
        for (final row in rows)
          {
            'kind': 'article',
            'id': '${row['id']}',
            'title': '图片注释 #${row['id']}', 'titleKey':'rImageAnnotation1213', 'titleArgs':{'p0':row['id']},
            'description': row['body'],
            'htmlContent': true,
            'pageUrl': 'https://danbooru.donmai.us/posts/$id',
          },
      ],
    };
  }
  return null;
}

Future<List> dbRankedItems(
  List<Map<String, dynamic>> rows,
  String query,
) async {
  if (query.isEmpty || rows.isEmpty) return rows.map(dbPost).toList();
  final ids = rows.map((v) => '${v['id']}').toList();
  final matches = dbRows(
    await dbHttp(
      '/posts.json',
      query: {'tags': 'id:${ids.join(',')} $query', 'limit': 200},
    ),
  );
  return [
    for (final id in ids)
      for (final row in matches)
        if ('${row['id']}' == id) dbPost(row),
  ];
}

Future<dynamic> pluginExtra(Map request) async {
  try {
    final social = await dbSocial(request);
    if(social != null) return social;
    final result = await dbReadExtra(request);
    return result ?? await dbCreatorIntegration(request);
  } on DbFailure catch (error) {
    final writing=['favorite','vote','sendComment','saveFavoriteGroup','deleteFavoriteGroup','setFavoriteGroupMembership','saveBlacklist'].contains(request['operation']);
    return {'_error': error.message, if(error.messageKey != null) 'messageKey': error.messageKey, 'code':writing && !dbWriteStarted?'write_rejected':error.code};
  }
}
