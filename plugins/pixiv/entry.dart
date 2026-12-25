RemoteSourceAdapter createAdapter() => PixivRemoteAdapter();
Map<String, dynamic> mediaHeaders() => {'Referer':'https://app-api.pixiv.net/'};

List<String> _pixivActiveMediaMirrors = const [];

String? _pixivPreferredMirror() {
  for (final pattern in _pixivActiveMediaMirrors) {
    if (!pattern.startsWith('*.') && pattern.isNotEmpty) return pattern;
  }
  return null;
}

String? pixivMirrorUrl(String? raw) {
  if (raw == null || raw.isEmpty) return raw;
  final mirror = _pixivPreferredMirror();
  if (mirror == null) return raw;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme != 'https' || uri.host != 'i.pximg.net') {
    return raw;
  }
  return uri.replace(host: mirror).toString();
}

Map<String, String> _pixivParseOAuthConfig(Map values, [Map? params]) {
  String pick(Map? source, List<String> keys) {
    if (source == null) return '';
    for (final k in keys) {
      final v = '${source[k] ?? ''}'.trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  Map<String, dynamic> fromJson(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const {};
    final decoded = jsonDecode(trimmed);
    if (decoded is! Map) throw const FormatException('OAuth config must be a JSON object');
    return Map<String, dynamic>.from(decoded);
  }

  final rawParamJson = pick(params, ['oauthConfigJson']);
  final rawSavedJson = pick(values, ['oauthConfigJson']);
  final parsedParam = rawParamJson.isEmpty ? const <String, dynamic>{} : fromJson(rawParamJson);
  final parsedSaved = rawSavedJson.isEmpty ? const <String, dynamic>{} : fromJson(rawSavedJson);

  String resolve(List<String> directKeys, List<String> jsonKeys) {
    for (final candidate in [
      pick(params, directKeys),
      pick(parsedParam, jsonKeys),
      pick(values, directKeys),
      pick(parsedSaved, jsonKeys),
    ]) {
      if (candidate.isNotEmpty) return candidate;
    }
    return '';
  }

  return {
    'clientId': resolve(['oauthClientId', 'clientId', 'client_id'], ['client_id', 'clientId', 'oauthClientId']),
    'clientSecret': resolve(['oauthClientSecret', 'clientSecret', 'client_secret'], ['client_secret', 'clientSecret', 'oauthClientSecret']),
    'hashSecret': resolve(['oauthHashSecret', 'hashSecret', 'hash_secret'], ['hash_secret', 'hashSecret', 'oauthHashSecret']),
    'refreshToken': resolve(['refreshToken', 'refresh_token'], ['refresh_token', 'refreshToken']),
  };
}
Map<String, dynamic> pluginDescription() => {
  'creatorIntegration':{'inputs':[
    {'type':'creator','kind':'numeric'},
    {'type':'creator','kind':'url','hosts':['pixiv.net','www.pixiv.net'],'pathMarker':'users'},
    {'type':'creator','kind':'url','hosts':['pixiv.net','www.pixiv.net'],'pathMarker':'u'},
    {'type':'creator','kind':'url','hosts':['pixiv.net','www.pixiv.net'],'queryKey':'id','paths':['/member.php']}],
    'streams':[{'id':'illust','label':'插画', 'labelKey':'rIllustrations778','operation':'creatorWorks','backgroundCheck':true,'timestampKind':'published','parameters':{'type':'illust'}},
      {'id':'manga','label':'漫画', 'labelKey':'rManga998','operation':'creatorWorks','backgroundCheck':true,'timestampKind':'published','parameters':{'type':'manga'}}]},
  'search':{'scope':'Pixiv 远端作品与作者', 'scopeKey':'rPixivRemoteWorksAndCreators1462','suggestions':true,
    'urlQueries':[for (final locale in ['', 'en', 'ja', 'zh', 'zh-cn', 'zh-tw', 'ko', 'de', 'fr', 'es', 'it', 'pt', 'ru', 'th'])
      {'object':'works','hosts':['www.pixiv.net','pixiv.net'],'pathPrefix':'/${locale.isEmpty ? '' : '$locale/'}collections/'}],
    'targets':[{'id':'works','label':'作品', 'labelKey':'rWork686','parameters':{'resultType':'works'}},{'id':'creators','label':'作者', 'labelKey':'rCreator695','parameters':{'resultType':'creators'}}],
    'inputs':[{'type':'work','kind':'numeric'}, {'type':'creator','kind':'numeric'},
      {'type':'work','kind':'url','hosts':['pixiv.net','www.pixiv.net'],'pathMarker':'artworks'},
      {'type':'creator','kind':'url','hosts':['pixiv.net','www.pixiv.net'],'pathMarker':'users'}]},
  'operations': ['browse','search','getWork','resolveMedia','creator','creatorWorks',
    'creatorBookmarks','favorite','follow','related','series','comments','commentReplies',
    'bookmarkInfo','bookmarkTags','editFavorite','followInfo','editFollow','sendComment','watchlist','watchSeries','recommendedCreators',
    'followingCreators','trendingTags','articles','article','creatorCollections','collection','searchSuggestions','resolveCreator','beginAuth','completeAuth','refreshAuth'],
  'entries': [{'id':'articles','label':'特辑', 'labelKey':'rFeatures1186','operation':'articles'},{'id':'home','label':'插画推荐', 'labelKey':'rRecommendedIllustrations779','layoutPreset':'editorial_masonry'},{'id':'manga','label':'漫画推荐', 'labelKey':'rRecommendedManga999','layoutPreset':'editorial_masonry'},
    {'id':'recommendedCreators','label':'推荐作者', 'labelKey':'rRecommendedCreators1215','operation':'recommendedCreators'},
    {'id':'watchlist','label':'系列追更', 'labelKey':'rFollowSeriesUpdates1264','operation':'watchlist'},
    {'id':'bookmarkTags','label':'收藏标签', 'labelKey':'rFavoriteTags1145','operation':'bookmarkTags'},{'id':'following','label':'关注新作', 'labelKey':'rFollowingFeed926','layoutPreset':'editorial_masonry'},
    {'id':'ranking','label':'排行', 'labelKey':'rRankings1044','layoutPreset':'editorial_masonry'},{'id':'favorites','label':'收藏', 'labelKey':'rFavorite449','layoutPreset':'editorial_masonry'},
    {'id':'followingCreators','label':'关注用户', 'labelKey':'rFollowUser927','operation':'followingCreators'},
    {'id':'trendingTags','label':'热门标签', 'labelKey':'rPopularTags417','operation':'trendingTags'}],
  'presentation':{
    'chrome':{'headerStyle':'largeCollapsible','floatingNav':false,'searchBarStyle':'pill'},
    'actionPolicy':{'primaryOrder':['favorite','download','host-star','host-import']}},
  'navigation':{'destinations':[
    {'id':'home','label':'推荐', 'labelKey':'rRecommended1214','icon':'home','entries':['home','manga','recommendedCreators']},
    {'id':'discover','label':'发现', 'labelKey':'rDiscover889','icon':'discover','entries':['ranking','trendingTags','articles']},
    {'id':'following','section':'activity','label':'关注新作', 'labelKey':'rFollowingFeed926','icon':'following','entries':['following','watchlist']},
    {'id':'followingCreators','section':'activity','label':'关注用户', 'labelKey':'rFollowUser927','icon':'people','entries':['followingCreators']},
    {'id':'favorites','section':'personal','label':'收藏', 'labelKey':'rFavorite449','icon':'favorites','entries':['favorites','bookmarkTags']},
    {'id':'settings','label':'设置', 'labelKey':'rSettings433','icon':'settings','kind':'settings'}]},
  'browseSpecs': pixivBrowseSpecs(false),
  'commentEmojis': pixivCommentEmojis(),
  'searchHints': [for (final count in [100,500,1000,5000,10000]) {'label':'$count 收藏', 'labelKey':'rFavorites717', 'labelArgs':{'p0':count},'suffix':'${count}users入り'}],
  'auth':{'kind':'webview','label':'登录 Pixiv', 'labelKey':'rSignInToPixiv860','refreshOperation':'refreshAuth','expiryField':'expiresAt','requiredFields':['accessToken'],
    'methods':[
      {'id':'webview','label':'PKCE 网页登录','labelKey':'oauthWebLogin'},
      {'id':'config','label':'配置 OAuth 参数 / Token','labelKey':'oauthConfigLogin'}],
    'publicReads':[{'operation':'creatorCollections'},{'operation':'collection'},
      {'operation':'search','urlQueryObject':'works','parameters':{'resultType':'works'}}]},
  'mediaQualities':['medium', 'large', 'original'],
    'settings':[
    {'key':'defaultSearchTarget','group':'search','type':'select','default':'partial_match_for_tags','label':'默认搜索匹配方式','labelKey':'settingDefaultSearchTarget',
      'options':[{'value':'partial_match_for_tags','label':'标签部分匹配','labelKey':'rPartialTagMatch758'},{'value':'exact_match_for_tags','label':'标签精确匹配','labelKey':'rExactTagMatch759'},{'value':'title_and_caption','label':'标题与简介','labelKey':'rTitleAndDescription761'}]},
    {'key':'defaultSearchSort','group':'search','type':'select','default':'date_desc','label':'默认搜索排序','labelKey':'settingDefaultSearchSort',
      'options':[{'value':'date_desc','label':'发布时间','labelKey':'rPublicationTime884'},{'value':'popular_desc','label':'人气','labelKey':'rPopular1111'},{'value':'popular_preview','label':'人气预览（独立结果，不应用其他筛选）','labelKey':'rPopularityPreviewSeparateResultsOtherFiltersDo1112'}]},
    {'key':'defaultMinBookmarks','group':'search','type':'select','default':'','label':'搜索默认最少收藏数','labelKey':'settingDefaultMinBookmarks',
      'options':[{'value':'','label':'不限','labelKey':'settingDefaultMinBookmarksAny'},{'value':'100','label':'100+'},{'value':'500','label':'500+'},{'value':'1000','label':'1000+'},{'value':'5000','label':'5000+'}]},
    {'key':'aiWorkPolicy','group':'content','type':'select','default':'allow','label':'AI 作品过滤策略','labelKey':'settingAiWorkPolicy',
      'options':[{'value':'allow','label':'正常显示','labelKey':'settingAiWorkPolicyAllow'},{'value':'hideSearch','label':'仅在搜索中默认隐藏','labelKey':'settingAiWorkPolicyHideSearch'},{'value':'hideAll','label':'推荐、排行与搜索全部隐藏','labelKey':'settingAiWorkPolicyHideAll'}]},
    {'key':'hideRestrictedWorks','group':'content','type':'boolean','default':false,'label':'隐藏 R-18 / R-18G 作品','labelKey':'settingHideRestrictedWorks','hint':'在推荐流、关注流、排行与搜索结果中过滤限制级作品','hintKey':'settingHideRestrictedWorksHint'},
    {'key':'defaultRankingMode','group':'content','type':'select','default':'day','label':'默认排行榜类型','labelKey':'settingDefaultRankingMode',
      'options':[{'value':'day','label':'每日','labelKey':'rDaily1016'},{'value':'week','label':'每周','labelKey':'rWeekly1018'},{'value':'month','label':'每月','labelKey':'rMonthly1017'},{'value':'day_male','label':'男性向','labelKey':'rForMen1036'},{'value':'day_female','label':'女性向','labelKey':'rForWomen1043'},{'value':'week_original','label':'原创','labelKey':'rOriginalWorks1328'},{'value':'week_rookie','label':'新人','labelKey':'rRookies1289'}]},
    {'key':'privateBookmark','group':'content','label':'新增收藏默认私密', 'labelKey':'rNewFavoritesArePrivateByDefault1290','type':'boolean'},
    {'key':'defaultBookmarkTags','group':'content','type':'tags','valueFormat':'csv','label':'默认收藏标签（逗号分隔）', 'labelKey':'rDefaultFavoriteTagsCommaSeparated1025','hint':'一键收藏时自动附加的常用标签','hintKey':'settingDefaultBookmarkTagsHint'},
    {'key':'bookmarkWithWorkTags','group':'content','label':'收藏时自动加入作品标签', 'labelKey':'rAddWorkTagsAutomaticallyWhenFavoriting1152','type':'boolean'},
    {'key':'downloadAfterBookmark','group':'download','label':'收藏后下载', 'labelKey':'rDownloadAfterFavoriting1148','type':'boolean'},
    {'key':'bookmarkAfterDownload','group':'download','label':'下载时收藏', 'labelKey':'rFavoriteWhenDownloading1274','type':'boolean'},
    {'key':'followAfterBookmark','group':'download','label':'收藏后关注作者', 'labelKey':'rFollowCreatorAfterFavoriting1147','type':'boolean'},
    {'key':'oauthConfigJson','group':'account','label':'OAuth 配置 JSON（一键导入）','labelKey':'oauthConfigJson','hint':'粘贴包含 client_id、client_secret、hash_secret 的 JSON（可选附带 refresh_token）','hintKey':'oauthConfigJsonHint','secret':true},
    {'key':'oauthClientId','group':'account','label':'OAuth Client ID','labelKey':'oauthClientId','secret':true},
    {'key':'oauthClientSecret','group':'account','label':'OAuth Client Secret','labelKey':'oauthClientSecret','secret':true},
    {'key':'oauthHashSecret','group':'account','label':'OAuth Hash Secret（X-Client-Hash）','labelKey':'oauthHashSecret','secret':true},
    {'key':'refreshToken','group':'account','label':'Refresh Token（高级恢复）', 'labelKey':'rRefreshTokenAdvancedRecovery1467','secret':true}],
  'actions':[{'id':'favorite','label':'收藏', 'labelKey':'rFavorite449','toggle':true},
    {'id':'editFavorite','label':'收藏设置', 'labelKey':'rFavoriteSettings1151','trigger':'longPress','target':'favorite','read':'bookmarkInfo','fields':[
      {'key':'restrict','type':'select','label':'收藏可见性', 'labelKey':'rFavoriteVisibility1150','options':[{'value':'public','label':'公开', 'labelKey':'rPublic914'},{'value':'private','label':'私密', 'labelKey':'rPrivate1171'}]},
      {'key':'tags','type':'tags','label':'收藏标签', 'labelKey':'rFavoriteTags1145','candidatesKey':'tagCandidates'}]},
    {'id':'editFollow','label':'关注设置', 'labelKey':'rFollowSettings925','trigger':'longPress','target':'follow','scope':'creator','read':'followInfo','fields':[
      {'key':'value','type':'boolean','label':'关注作者', 'labelKey':'rFollowCreator928'},
      {'key':'restrict','type':'select','label':'关注可见性', 'labelKey':'rFollowVisibility922','options':[{'value':'public','label':'公开关注', 'labelKey':'rPublicFollows915'},{'value':'private','label':'悄悄关注', 'labelKey':'rFollowPrivately1063'}]}]},
    {'id':'related','label':'相关作品', 'labelKey':'rRelatedWorks545','page':true},
    {'id':'comments','label':'评论', 'labelKey':'rComments1054','page':true}],
};

Future<dynamic> pluginExtra(Map request) async {
  final slots = request['domainSlots'];
  final rawMirrors = slots is Map ? slots['mediaMirrors'] : null;
  _pixivActiveMediaMirrors = rawMirrors is List
      ? [
          for (final host in rawMirrors)
            if (host is String && host.trim().isNotEmpty) host.trim().toLowerCase(),
        ]
      : const [];
  final operation = request['operation'];
  if (operation == 'beginAuth') {
    final parameters = request['parameters'] ?? {};
    if ('${parameters['method'] ?? ''}' == 'config') {
      return {
        'kind': 'form',
        'label': '配置 OAuth 参数 / Token',
        'labelKey': 'oauthConfigLogin',
        'fields': [
          {'key': 'oauthConfigJson', 'label': 'OAuth 配置 JSON（一键导入）', 'labelKey': 'oauthConfigJson', 'secret': true},
          {'key': 'oauthClientId', 'label': 'OAuth Client ID', 'labelKey': 'oauthClientId', 'secret': true},
          {'key': 'oauthClientSecret', 'label': 'OAuth Client Secret', 'labelKey': 'oauthClientSecret', 'secret': true},
          {'key': 'oauthHashSecret', 'label': 'OAuth Hash Secret（X-Client-Hash）', 'labelKey': 'oauthHashSecret', 'secret': true},
          {'key': 'refreshToken', 'label': 'Refresh Token（高级恢复）', 'labelKey': 'rRefreshTokenAdvancedRecovery1467', 'secret': true},
        ],
      };
    }
    final values = await hostCall('credentials', {});
    Map<String, String> oauth;
    try {
      oauth = _pixivParseOAuthConfig(values is Map ? values : const {});
    } catch (_) {
      return {'_error': pluginTextFallback('oauthConfigInvalid'), 'messageKey': 'oauthConfigInvalid', 'code': 'input'};
    }
    if (oauth['clientId']!.isEmpty || oauth['clientSecret']!.isEmpty || oauth['hashSecret']!.isEmpty) {
      return {'_error': pluginTextFallback('oauthConfigRequired'), 'messageKey': 'oauthConfigRequired', 'code': 'input'};
    }
    final pkce = await hostCall('crypto', {'kind':'pkce'});
    await hostCall('secretWrite', {'field':'codeVerifier','value':pkce['verifier']});
    return {'kind':'webview','url':'https://app-api.pixiv.net/web/v1/login?code_challenge=${pkce['challenge']}&code_challenge_method=S256&client=pixiv-android',
      'callbackScheme':'pixiv','callbackHost':'account','codeParameter':'code',
      'label':'登录 Pixiv', 'labelKey':'rSignInToPixiv860'};
  }
  if (operation != 'completeAuth' && operation != 'refreshAuth') return pixivExtended(request);
  final values = await hostCall('credentials', {});
  final parameters = request['parameters'] ?? {};
  Map<String, String> oauth;
  try {
    oauth = _pixivParseOAuthConfig(
      values is Map ? values : const {},
      parameters is Map ? parameters : const {},
    );
  } catch (_) {
    return {'_error': pluginTextFallback('oauthConfigInvalid'), 'messageKey': 'oauthConfigInvalid', 'code': 'input'};
  }
  final hasCode = '${parameters['code'] ?? ''}'.trim().isNotEmpty;
  if (operation == 'completeAuth' && !hasCode) {
    if (oauth['clientId']!.isEmpty || oauth['clientSecret']!.isEmpty || oauth['hashSecret']!.isEmpty) {
      return {'_error': pluginTextFallback('oauthConfigRequired'), 'messageKey': 'oauthConfigRequired', 'code': 'input'};
    }
    for (final entry in {
      'oauthClientId': oauth['clientId']!,
      'oauthClientSecret': oauth['clientSecret']!,
      'oauthHashSecret': oauth['hashSecret']!,
      if ('${parameters['oauthConfigJson'] ?? ''}'.trim().isNotEmpty)
        'oauthConfigJson': '${parameters['oauthConfigJson']}'.trim(),
    }.entries) {
      await hostCall('secretWrite', {'field': entry.key, 'value': entry.value});
    }
    if (oauth['refreshToken']!.isEmpty) {
      return {'ok': true, 'notice': pluginTextFallback('oauthConfigSavedSignInNext'), 'noticeKey': 'oauthConfigSavedSignInNext'};
    }
  }
  if (oauth['clientId']!.isEmpty || oauth['clientSecret']!.isEmpty || oauth['hashSecret']!.isEmpty) {
    return {'_error': pluginTextFallback('oauthConfigRequired'), 'messageKey': 'oauthConfigRequired', 'code': 'auth'};
  }
  final data = <String, dynamic>{
    'client_id': oauth['clientId'],
    'client_secret': oauth['clientSecret'],
    'include_policy': 'true',
  };
  if (operation == 'completeAuth' && hasCode) {
    data.addAll({'grant_type':'authorization_code','code':'${parameters['code']}',
      'code_verifier':'${values['codeVerifier']}',
      'redirect_uri':'https://app-api.pixiv.net/web/v1/users/auth/pixiv/callback'});
  } else {
    final rt = oauth['refreshToken']!;
    if (rt.isEmpty) return {'_error':'请登录 Pixiv', 'messageKey':'rSignInToPixiv1064','code':'auth'};
    data.addAll({'grant_type':'refresh_token','refresh_token':rt});
  }
  final now = await hostCall('crypto', {'kind':'clientTime'});
  final hash = await hostCall('crypto', {'kind':'md5','text':'${now['time']}${oauth['hashSecret']}'});
  final response = await hostCall('http', {'url':'https://oauth.secure.pixiv.net/auth/token',
    'method':'POST','data':data,'contentType':'application/x-www-form-urlencoded',
    'headers':{'X-Client-Time':now['time'],'X-Client-Hash':hash['value'],
      'User-Agent':'PixivAndroidApp/5.0.234 (Android 12; WowGallery)',
      'App-OS':'Android','App-OS-Version':'12','App-Version':'5.0.234','Accept-Language':'zh-CN'}});
  if (response['status'] >= 400) return {'_error':'Pixiv 认证失败，请重新登录', 'messageKey':'rPixivAuthenticationFailedSignInAgain1452','code':'auth'};
  final token = response['data'];
  final user = token['user'] ?? {};
  if (token['access_token'] == null || token['refresh_token'] == null) {
    return {'_error':'Pixiv 返回的凭据不完整', 'messageKey':'rPixivReturnedIncompleteCredentials1439','code':'auth'};
  }
  final expires = DateTime.now().toUtc().add(Duration(seconds:token['expires_in'] ?? 3600));
  for (final entry in {'accessToken':token['access_token'],'refreshToken':token['refresh_token'],
    'expiresAt':expires.toIso8601String(),'userId':'${user['id'] ?? ''}',
    'accountName':'${user['name'] ?? ''}', 'accountTier':user['is_premium'] == true ? 'premium' : 'standard'}.entries) {
    await hostCall('secretWrite', {'field':entry.key,'value':entry.value});
  }
  return {'ok':true};
}

List pixivBrowseSpecs(bool premium) {
  final privacy = {'key':'restrict','type':'select','label':'可见性', 'labelKey':'rVisibility966','default':'public',
    'options':[{'value':'public','label':'公开', 'labelKey':'rPublic914'},{'value':'private','label':'私密', 'labelKey':'rPrivate1171'}]};
  final target = {'key':'target','type':'select','label':'匹配方式', 'labelKey':'rMatchMode1052','default':'partial_match_for_tags',
    'options':[{'value':'partial_match_for_tags','label':'标签部分匹配', 'labelKey':'rPartialTagMatch758'},{'value':'exact_match_for_tags','label':'标签精确匹配', 'labelKey':'rExactTagMatch759'},{'value':'title_and_caption','label':'标题与简介', 'labelKey':'rTitleAndDescription761'}]};
  final specs = [
    {'entry':'home'}, {'entry':'manga'},
    {'entry':'ranking','defaults':{'sort':'day'},'filters':[{'key':'date','type':'date','label':'排行日期', 'labelKey':'rRankingDate1045'}],
      'sorts':RemoteRankingMode.values.map((v) => {'value':v.apiValue,'label':v.label, 'labelKey':pluginTextKey(v.label)}).toList()},
    {'entry':'favorites','refreshOn':['favorite','editFavorite'],'filters':[privacy,{'key':'tag','label':'收藏标签', 'labelKey':'rFavoriteTags1145'}]},
    {'entry':'following','refreshOn':['follow','editFollow'],'filters':[{'key':'restrict','type':'select','label':'关注范围', 'labelKey':'rFollowScope921','default':'all',
      'options':[{'value':'all','label':'全部', 'labelKey':'rAll400'},{'value':'public','label':'公开关注', 'labelKey':'rPublicFollows915'},{'value':'private','label':'私密关注', 'labelKey':'rPrivateFollows1172'}]}]},
    {'operation':'search','defaults':{'sort':'date_desc'},'filters':[
      {'key':'resultType','type':'select','label':'搜索对象', 'labelKey':'rSearchTarget1174','default':'works','options':[{'value':'works','label':'作品', 'labelKey':'rWork686'},{'value':'creators','label':'作者', 'labelKey':'rCreator695'}]}, target,
      {'key':'start_date','type':'date','label':'开始日期', 'labelKey':'rStartDate964','rangeEnd':'end_date','presets':[{'days':1,'label':'一天', 'labelKey':'rOneDay1299'},{'days':7,'label':'一周', 'labelKey':'rOneWeek1301'},{'days':30,'label':'一月', 'labelKey':'rOneMonth1300'},{'days':180,'label':'半年', 'labelKey':'rSixMonths744'},{'days':365,'label':'一年', 'labelKey':'rOneYear1298'}]}, {'key':'end_date','type':'date','label':'结束日期', 'labelKey':'rEndDate956'},
      {'key':'bookmark_num_min','type':'number','label':'最少收藏数', 'labelKey':'rMinimumBookmarks1384'}, {'key':'bookmark_num_max','type':'number','label':'最多收藏数', 'labelKey':'rMaximumBookmarks1382'},
      {'key':'search_ai_type','type':'select','label':'AI 作品', 'labelKey':'rAiWorks1414','default':'0','options':[{'value':'0','label':'允许', 'labelKey':'rAllow1337'},{'value':'1','label':'隐藏', 'labelKey':'rHide1317'}]},
    ],'sorts':[{'value':'date_desc','reverse':'date_asc','label':'发布时间', 'labelKey':'rPublicationTime884'},
      if (premium) {'value':'popular_desc','label':'人气', 'labelKey':'rPopular1111'},
      if (premium) {'value':'popular_male_desc','label':'男性人气', 'labelKey':'rPopularWithMen1035'},
      if (premium) {'value':'popular_female_desc','label':'女性人气', 'labelKey':'rPopularWithWomen1042'},
      if (!premium) {'value':'popular_preview','label':'人气预览（独立结果，不应用其他筛选）', 'labelKey':'rPopularityPreviewSeparateResultsOtherFiltersDo1112'}]},
    {'operation':'creatorWorks','filters':[{'key':'type','type':'select','label':'作品类型', 'labelKey':'rWorkType1391','default':'illust',
      'options':[{'value':'illust','label':'插画', 'labelKey':'rIllustrations778'},{'value':'manga','label':'漫画', 'labelKey':'rManga998'}]}]},
    {'operation':'creatorBookmarks','refreshOn':['favorite','editFavorite'],'filters':[{'key':'tag','label':'收藏标签', 'labelKey':'rFavoriteTags1145'}]},
    {'operation':'followingCreators','refreshOn':['follow','editFollow'],'filters':[privacy]},
    {'operation':'bookmarkTags','refreshOn':['favorite','editFavorite'],'filters':[privacy]},
    {'operation':'series'}, {'operation':'related'}, {'operation':'watchlist','refreshOn':['watchSeries']},
  ];
  for (final spec in specs) {
    if (spec['operation'] == 'search') {
      for (final field in spec['filters']) {
        if (field['key'] != 'resultType') field['when'] = {'resultType':'works'};
      }
      for (final sort in spec['sorts']) { sort['when'] = {'resultType':'works'}; }
    }
  }
  return specs;
}

Future<dynamic> pixivExtended(Map request) async {
  final op = '${request['operation']}';
  if (op == 'describe' && request['validateOnly'] == true) return pluginDescription();
  final publicParameters = request['parameters'] ?? {};
  if (op == 'creatorCollections') return pixivCreatorCollections(publicParameters);
  if (op == 'collection') return pixivCollection(publicParameters);
  if (op == 'search' && publicParameters['resultType'] != 'creators') {
    final query = '${publicParameters['query'] ?? ''}';
    final collectionId = pixivCollectionId(query);
    if (collectionId != null) return pixivCollection({...publicParameters, 'id': collectionId});
    final uri = Uri.tryParse(query.trim());
    if (uri != null && ['www.pixiv.net', 'pixiv.net'].contains(uri.host) &&
        RegExp(r'^/(?:[a-z]{2}(?:-[a-z]{2})?/)?collections(?:/|$)').hasMatch(uri.path)) {
      return pixivCollectionFailure('collectionInvalidInput', 'input');
    }
  }
  const supported = ['describe','browse','search','getWork','creator','creatorBookmarks','followingCreators','recommendedCreators',
    'bookmarkInfo','bookmarkTags','favorite','editFavorite','follow','followInfo','editFollow','sendComment','watchlist','watchSeries','series','searchSuggestions','trendingTags','articles','article','resolveMedia'];
  if (!supported.contains(op)) return null;
  final values = await hostCall('credentials', {});
  final premium = values['accountTier'] == 'premium';
  if (op == 'describe') {
    final spec = pluginDescription(); spec['browseSpecs'] = pixivBrowseSpecs(premium); return spec;
  }
  if ('${values['accessToken'] ?? ''}'.isEmpty) return {'_error':'请先登录 Pixiv', 'messageKey':'rSignInToPixivFirst1085','code':'auth'};
  final adapter = PixivRemoteAdapter();
  final credentials = RemoteCredentials(pixivAccessToken:values['accessToken'],pixivRefreshToken:values['refreshToken'],
    pixivAccessTokenExpiresAt:DateTime.tryParse('${values['expiresAt'] ?? ''}'),
    pixivUserId:values['userId'],pixivName:values['accountName']);
  final p = request['parameters'] ?? {};
  final config = request['config'] ?? {};
  final id = '${p['id'] ?? ''}';
  final rawCursor = p['cursor'];
  final cursor = rawCursor is Map ? RemotePageCursor(page:rawCursor['page'] ?? 1,raw:rawCursor['raw']) : null;
  final restrict = p['restrict'] == 'private' || p['private'] == true ? 'private' : 'public';
  if (op == 'getWork') {
    final work = await adapter.getWork(id:id,credentials:credentials);
    final result = workJson(work);
    // Only a live detail response supplies resources for the host's existing
    // accepted-work receipt. List snapshots keep their existing payload.
    for (var index = 0; index < work.assets.length; index++) {
      final asset = work.assets[index];
      result['assets'][index]['variants'] = [
        for (final quality in RemotePreviewQuality.values)
          {'id':quality.name,'quality':quality.name,
            'resource':{'kind':'http','locator':asset.urlFor(quality),
              'headers':mediaHeaders(),'mimeType':mediaMime(asset.mimeType)}},
      ];
    }
    return result;
  }
  if (op == 'articles') {
    final response = await adapter._get(credentials:credentials,path:'/v1/spotlight/articles',queryParameters:{'category':'all','filter':'for_android'},cursor:cursor);
    final json = response.data ?? {};
    final next = adapter._cursor(json,cursor);
    return {'records':(json['spotlight_articles'] ?? []).map((v) {
      final thumb = pixivMirrorUrl(v['thumbnail'] is String ? v['thumbnail'] as String : null);
      return {'id':'${v['id']}','kind':'article','title':v['pure_title'] ?? v['title'],'updatedAt':v['publish_date'],'coverUrl':thumb,
        if (thumb != null) 'coverResource':{'kind':'http','locator':thumb,'headers':mediaHeaders()},
        'browseOperation':'article','parameters':{'url':v['article_url']}};
    }).toList(),'cursor':next.hasMore ? cursorJson(next) : null};
  }
  if (op == 'article') return pixivArticle(p);
  if (op == 'creator') {
    final response = await adapter._get(credentials:credentials,path:'/v1/user/detail',queryParameters:{'user_id':id,'filter':'for_android'});
    final profile = jsMap(response.data?['profile']);
    final creator = creatorJson(adapter._creatorFromUser(jsMap(response.data?['user']),profile:profile));
    creator['statistics'] = [for (final entry in {'totalWorks':'作品','totalManga':'漫画','totalBookmarks':'收藏','totalFollowing':'关注'}.entries)
      {'key':entry.key,'label':entry.value,'labelKey':pluginTextKey(entry.value),'value':creator[entry.key] ?? '-'}];
    creator['profileFields'] = [
      {'label':'作者 ID', 'labelKey':'rCreatorId696','value':id},
      for (final key in ['webpage','gender','birth','region','job','twitter_account','twitter_url','pawoo_url'])
        if (profile[key] != null && '${profile[key]}'.isNotEmpty && (key != 'pawoo_url' || jsMap(response.data?['profile_publicity'])['pawoo'] == true))
          {'label':{'webpage':'网站','gender':'性别','birth':'生日','region':'地区','job':'职业','twitter_account':'X 账号','twitter_url':'X','pawoo_url':'Pawoo'}[key], 'labelKey':pluginTextKey({'webpage':'网站','gender':'性别','birth':'生日','region':'地区','job':'职业','twitter_account':'X 账号','twitter_url':'X','pawoo_url':'Pawoo'}[key] ?? ''), 'value':'${profile[key]}', if (['webpage','twitter_url','pawoo_url'].contains(key)) 'url':profile[key]}
    ];
    creator['mediaActions'] = {'avatar':{'workId':'creator-avatar-$id','assetId':'creator-avatar'},'background':{'workId':'creator-background-$id','assetId':'creator-background'}};
    creator['pages'] = [
      {'operation':'creatorWorks','label':'作品', 'labelKey':'rWork686','parameters':{'type':'illust'},'variants':[{'label':'插画', 'labelKey':'rIllustrations778','parameters':{'type':'illust'}},{'label':'漫画', 'labelKey':'rManga998','parameters':{'type':'manga'}}]},
      {'operation':'creatorBookmarks','label':'收藏', 'labelKey':'rFavorite449','parameters':{'restrict':'public'}},
      {'operation':'followingCreators','label':'关注用户', 'labelKey':'rFollowUser927','placement':'profile'},
      {'operation':'creatorCollections','label':'合集', 'labelKey':'collectionsLabel','placement':'profile'},
    ];
    return creator;
  }
  if (op == 'resolveMedia') {
    if (['creator-avatar','creator-background'].contains(id)) {
      final creatorId = '${p['workId']}'.replaceFirst(RegExp(r'^creator-(avatar|background)-'),'');
      if (!RegExp(r'^[0-9]+$').hasMatch(creatorId)) return {'_error':'作者图片引用无效', 'messageKey':'rInvalidCreatorImageReference1408','code':'media'};
      final creator = await adapter.creatorDetail(id:creatorId,credentials:credentials);
      final url = pixivMirrorUrl(id == 'creator-avatar' ? creator.avatarUrl : creator.backgroundUrl);
      if (url == null || url.isEmpty) return {'_error':'作者没有此图片', 'messageKey':'rCreatorHasNoSuchImage1405','code':'media'};
      return {'kind':'http','locator':url,'headers':mediaHeaders(),'mimeType':'image/jpeg'};
    }
    final work = await adapter.getWork(id:'${p['workId']}',credentials:credentials);
    if (work.animation != null && (id == 'animation' || id == '${work.id}-ugoira' || p['quality'] == 'animation')) {
      return {'kind':'http','quality':'animation','locator':pixivMirrorUrl(work.animation!.archiveUrl),
        'mimeType':'application/zip','headers':mediaHeaders()};
    }
    final matches = work.assets.where((value) => value.id == id).toList();
    if (matches.isEmpty) return {'_error':pluginTextFallback('rWorkDoesNotContainThisMediaResource1395'), 'messageKey':'rWorkDoesNotContainThisMediaResource1395','code':'media'};
    final asset = matches.first;
    final requested = '${p['quality'] ?? 'original'}';
    final normalized = requested == 'thumbnail' ? 'medium' : requested;
    final selected = RemotePreviewQuality.values.firstWhere(
      (value) => value.name == normalized,
      orElse: () => RemotePreviewQuality.original,
    );
    return {'kind':'http','quality':requested == 'thumbnail' ? 'thumbnail' : selected.name,
      'locator':pixivMirrorUrl(asset.urlFor(selected)),
      'mimeType':mediaMime(asset.mimeType),'headers':mediaHeaders()};
  }
  if (op == 'searchSuggestions') {
    final word = '${p['query'] ?? ''}'.trim();
    if (word.isEmpty) return {'tags':[]};
    final response = await adapter._get(credentials:credentials,path:'/v2/search/autocomplete',queryParameters:{'word':word,'merge_plain_keyword_results':true});
    return {'tags':(response.data?['tags'] ?? []).map((v) => {'name':v['name'],'translatedName':v['translated_name']}).toList()};
  }
  if (op == 'trendingTags') {
    final response = await adapter._get(credentials:credentials,path:'/v1/trending-tags/illust',queryParameters:{'filter':'for_android'});
    return {'tags':(response.data?['trend_tags'] ?? []).map((v) => {'name':v['tag'],'translatedName':v['translated_name'],if (v['illust'] is Map) 'work':workJson(adapter._illustToRemoteWork(v['illust']))}).toList()};
  }
  if (op == 'browse' || op == 'search' || op == 'creatorBookmarks') {
    final entry = '${p['entry'] ?? 'home'}';
    var path = '/v1/illust/recommended';
    var query = <String,dynamic>{'filter':'for_android'};
    if (op == 'search') {
      if (p['resultType'] == 'creators') return pixivCreatorPage(adapter,credentials,'/v1/search/user',{'filter':'for_android','word':'${p['query'] ?? ''}'},cursor);
      final queryText = '${p['query'] ?? ''}';
      if (queryText.contains('pixiv.net/users/') || queryText.contains('pixiv.net/member.php')) {
        final creator = await adapter.resolveCreatorFromUrl(url:queryText,credentials:credentials);
        return {'creators':creator == null ? [] : [creatorJson(creator)]};
      }
      final workId = p['inputMode'] == 'keyword' ? null : PixivRemoteAdapter.pixivWorkIdFrom('${p['query'] ?? ''}');
      if (workId != null) return pageJson(RemoteSearchPage(items:[await adapter.getWork(id:workId,credentials:credentials)],cursor:const RemotePageCursor(page:1)));
      final rawSort = '${p['sort'] ?? config['defaultSearchSort'] ?? 'date_desc'}';
      final sort = (!premium && p['sort'] == null && rawSort.startsWith('popular_') && rawSort != 'popular_preview') ? 'date_desc' : rawSort;
      if (sort.startsWith('popular_') && sort != 'popular_preview' && !premium) return {'_error':'此排序需要 Pixiv Premium', 'messageKey':'rThisSortingRequiresPixivPremium828','code':'permission'};
      path = sort == 'popular_preview' ? '/v1/search/popular-preview/illust' : '/v1/search/illust';
      final searchTarget = p['target'] ?? config['defaultSearchTarget'] ?? 'partial_match_for_tags';
      query.addAll({'word':'${p['query'] ?? ''}','search_target':sort == 'popular_preview' ? 'partial_match_for_tags' : searchTarget,'merge_plain_keyword_results':true});
      if (sort == 'popular_preview') { query['include_translated_tag_results'] = true; }
      else {
        if (!['date_desc','date_asc','popular_desc','popular_male_desc','popular_female_desc'].contains(sort)) return {'_error':'排序方式无效', 'messageKey':'rInvalidSortMode1048','code':'input'};
        query['sort'] = sort;
        for (final key in ['start_date','end_date','bookmark_num_min','bookmark_num_max','search_ai_type']) {
          if (p[key] != null && '${p[key]}'.isNotEmpty) query[key] = p[key];
        }
        if (query['bookmark_num_min'] == null && '${config['defaultMinBookmarks'] ?? ''}'.isNotEmpty) {
          query['bookmark_num_min'] = '${config['defaultMinBookmarks']}';
        }
        if (query['search_ai_type'] == null && ['hideSearch', 'hideAll'].contains(config['aiWorkPolicy'])) {
          query['search_ai_type'] = '1';
        }
      }
    } else if (op == 'creatorBookmarks' || entry == 'favorites') {
      path = '/v1/user/bookmarks/illust';
      query.addAll({'user_id':op == 'creatorBookmarks' ? id : values['userId'], 'restrict':op == 'creatorBookmarks' ? 'public' : restrict});
      if (p['tag'] != null && '${p['tag']}'.isNotEmpty) query['tag'] = p['tag'];
    } else if (entry == 'ranking') {
      path = '/v1/illust/ranking'; query['mode'] = p['sort'] ?? p['ranking'] ?? config['defaultRankingMode'] ?? config['rankingMode'] ?? 'day';
      if (p['date'] != null) query['date'] = p['date'];
    } else if (entry == 'following') {
      path = '/v2/illust/follow'; query['restrict'] = ['all','public','private'].contains(p['restrict']) ? p['restrict'] : 'all';
    } else { query['content_type'] = entry == 'manga' ? 'manga' : 'illust'; query['include_ranking_label'] = true; }
    final result = pageJson(await adapter._getIllustPage(credentials:credentials,path:path,queryParameters:query,cursor:cursor));
    final hideAi = config['aiWorkPolicy'] == 'hideAll';
    final hideRestricted = config['hideRestrictedWorks'] == true;
    if ((hideAi || hideRestricted) && result['items'] is List) {
      result['items'] = (result['items'] as List).where((item) {
        if (item is! Map) return true;
        if (hideAi && item['isAiGenerated'] == true) return false;
        if (hideRestricted &&
            item['rating'] != null &&
            item['rating'] != 'safe' &&
            item['rating'] != 'general' &&
            item['rating'] != 'g') {
          return false;
        }
        return true;
      }).toList();
    }
    if (p['sort'] == 'popular_preview') {result['warning'] = '人气预览为独立结果，不应用日期、收藏数与 AI 筛选。'; result['warningKey']='rPopularityPreviewsUseSeparateResultsDateBookmark1113';}
    return result;
  }
  if (op == 'recommendedCreators' || op == 'followingCreators') {
    return pixivCreatorPage(adapter,credentials,op == 'recommendedCreators' ? '/v1/user/recommended' : '/v1/user/following',
      {'filter':'for_android', if (op == 'followingCreators') 'user_id':id.isEmpty ? values['userId'] : id,
        if (op == 'followingCreators') 'restrict':id.isEmpty ? restrict : 'public'},cursor);
  }
  if (op == 'bookmarkInfo' || op == 'followInfo') {
    final bookmark = op == 'bookmarkInfo';
    final response = await adapter._get(credentials:credentials,path:bookmark ? '/v2/illust/bookmark/detail' : '/v1/user/follow/detail',
      queryParameters:{bookmark ? 'illust_id' : 'user_id':id});
    final detail = jsMap(response.data?[bookmark ? 'bookmark_detail' : 'follow_detail']);
    final tags = detail['tags'];
    return {'value':detail[bookmark ? 'is_bookmarked' : 'is_followed'] == true,
      'restrict':detail['restrict'] ?? 'public',
      if (bookmark) 'tags':tags is List ? tags.where((v) => v is Map && v['is_registered'] == true).map((v) => '${v['name']}').join(', ') : '',
      if (bookmark) 'tagCandidates':tags is List ? tags.where((v) => v is Map).map((v) => '${v['name']}').toList() : []};
  }
  if (op == 'bookmarkTags') {
    final response = await adapter._get(credentials:credentials,path:'/v1/user/bookmark-tags/illust',
      queryParameters:{'user_id':values['userId'],'restrict':restrict},cursor:cursor);
    final json = response.data ?? {};
    final next = adapter._cursor(json,cursor);
    return {'tags':[if (cursor == null) {'name':'未分類','label':'未分类', 'labelKey':'rUncategorized514'}, ...json['bookmark_tags'] ?? []],'cursor':next.hasMore ? cursorJson(next) : null};
  }
  if (op == 'series' || op == 'watchlist') {
    final response = await adapter._get(credentials:credentials,path:op == 'series' ? '/v1/illust/series' : '/v1/watchlist/manga',
      queryParameters:op == 'series' ? {'illust_series_id':id} : {},cursor:cursor);
    final json = response.data ?? {};
    final next = adapter._cursor(json,cursor);
    if (op == 'watchlist') {
      final series = json['series'] ?? [];
      return {'records':series.map((v) => {...pixivSeries(v),'subtitle':'${v['published_content_count'] ?? 0} 部作品', 'subtitleKey':'rWorks13', 'subtitleArgs':{'p0':v['published_content_count'] ?? 0},'browseOperation':'series'}).toList(),
        'cursor':next.hasMore ? cursorJson(next) : null};
    }
    final detail = jsMap(json['illust_series_detail']);
    final works = [if (cursor == null && json['illust_series_first_illust'] is Map) json['illust_series_first_illust'], ...json['illusts'] ?? []];
    return {'items':{for (final v in works) if (v is Map) '${v['id']}':workJson(adapter._illustToRemoteWork(v))}.values.toList(),
      'series':{...pixivSeries(detail),'id':id,'isWatched':detail['watchlist_added'] == true},
      'cursor':next.hasMore ? cursorJson(next) : null};
  }
  String? path;
  final data = <String,dynamic>{};
  if (op == 'favorite' || op == 'editFavorite') {
    final add = op == 'editFavorite' || p['value'] == true;
    path = add ? '/v2/illust/bookmark/add' : '/v1/illust/bookmark/delete'; data['illust_id'] = id;
    if (add) {
      data['restrict'] = p.containsKey('restrict') ? restrict : p.containsKey('private') ? (p['private'] == true ? 'private' : 'public') : config['privateBookmark'] == true ? 'private' : 'public';
      final tags = '${p['tags'] ?? config['defaultBookmarkTags'] ?? ''}'.split(RegExp('[,，\n]')).map((v) => v.trim()).where((v) => v.isNotEmpty).toList();
      if (op == 'favorite' && config['bookmarkWithWorkTags'] == true) {
        final work = await adapter.getWork(id:id,credentials:credentials);
        for (final tag in work.tags) { if (!tags.contains(tag.name)) tags.add(tag.name); }
      }
      if (op == 'editFavorite' || tags.isNotEmpty) data['tags[]'] = tags.isEmpty ? '' : tags;
    }
  } else if (op == 'editFollow' || op == 'follow') {
    path = p['value'] == true ? '/v1/user/follow/add' : '/v1/user/follow/delete'; data['user_id'] = id;
    if (p['value'] == true) data['restrict'] = restrict;
  } else if (op == 'sendComment') {
    final text = '${p['text'] ?? ''}'.trim();
    if (text.isEmpty || text.length > 1000) return {'_error':'评论需要 1 至 1000 个字符', 'messageKey':'rCommentsRequireCharacters1056','code':'input'};
    path = '/v1/illust/comment/add'; data.addAll({'illust_id':id,'comment':text});
    if (p['parentId'] != null) data['parent_comment_id'] = p['parentId'];
  } else if (op == 'watchSeries') {
    path = p['value'] == true ? '/v1/watchlist/manga/add' : '/v1/watchlist/manga/delete'; data['series_id'] = id;
  }
  if (path == null) return null;
  try {
    await adapter._dio.post<void>(path,data:data,options:Options(headers:adapter._headers(credentials),contentType:Headers.formUrlEncodedContentType));
    return {'ok':true};
  } on DioException catch (error) { throw adapter._exception(error); }
}

Future<dynamic> pixivCreatorPage(PixivRemoteAdapter adapter, RemoteCredentials credentials,
  String path, Map<String,dynamic> query, RemotePageCursor? cursor) async {
  final response = await adapter._get(credentials:credentials,path:path,queryParameters:query,cursor:cursor);
  final json = response.data ?? {};
  final previews = json['user_previews'] ?? [];
  final next = adapter._cursor(json,cursor);
  return {'creators':previews.where((v) => v is Map && v['user'] is Map).map((v) => {...creatorJson(adapter._creatorFromUser(v['user'])), 'previewWorks':(v['illusts'] ?? []).where((work) => work is Map).map((work) => workJson(adapter._illustToRemoteWork(work))).toList()}).toList(),
    'cursor':next.hasMore ? cursorJson(next) : null};
}

Map<String,dynamic> pixivSeries(Map value) {
  final images = jsMap(value['cover_image_urls']);
  final rawCover = images['medium'] ?? images['square_medium'] ?? value['cover_image_url'] ?? value['url'];
  final cover = pixivMirrorUrl(rawCover is String ? rawCover : null);
  return {'id':'${value['id'] ?? ''}','title':value['title'],'description':value['caption'],
    'count':value['published_content_count'] ?? value['series_work_count'],
    'updatedAt':value['last_published_content_datetime'] ?? value['update_date'] ?? value['create_date'],
    'maskText':value['mask_text'],
    'creator':value['user'] is Map ? creatorJson(PixivRemoteAdapter()._creatorFromUser(value['user'])) : null,
    if (cover != null) 'coverUrl':cover,
    if (cover != null) 'coverResource':{'kind':'http','locator':cover,'headers':mediaHeaders()},
    if (value['latest_content_id'] != null) 'latestWorkId':'${value['latest_content_id']}',
  };
}

List<Map<String,dynamic>> pixivCommentEmojis() {
  final groups = [
    {'start':101,'names':['normal','surprise','serious','heaven','happy','excited','sing','cry']},
    {'start':201,'names':['normal2','shame2','love2','interesting2','blush2','fire2','angry2','shine2','panic2']},
    {'start':301,'names':['normal3','satisfaction3','surprise3','smile3','shock3','gaze3','wink3','happy3','excited3','love3']},
    {'start':401,'names':['normal4','surprise4','serious4','love4','shine4','sweat4','shame4','sleep4']},
    {'start':501,'names':['heart','teardrop','star']},
  ];
  final result = <Map<String,dynamic>>[];
  for (final group in groups) {
    for (var i = 0; i < group['names'].length; i++) {
      final id = group['start'] + i;
      result.add({'id':'$id','token':'(${group['names'][i]})','resource':{'kind':'http','locator':'https://s.pximg.net/common/images/emoji/$id.png'}});
    }
  }
  return result;
}

Future<Map<String,dynamic>> pixivArticle(Map p) async {
  final uri = Uri.tryParse('${p['url'] ?? ''}');
  if (uri == null || uri.scheme != 'https' || uri.host != 'www.pixivision.net' || uri.port != 443 || uri.userInfo.isNotEmpty || !RegExp(r'^/[a-z-]+/a/[0-9]+/?$').hasMatch(uri.path)) return {'_error':'特辑链接无效', 'messageKey':'rInvalidFeatureArticleUrl1187','code':'content'};
  // Public article requests deliberately carry no account credentials.
  final response = await hostCall('http',{'url':uri.toString(),'responseType':'text','maxBytes':1048576,'headers':{'User-Agent':'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36','Accept':'text/html'}});
  if (response['status'] != 200) return {'_error':'特辑页面暂不可用，请稍后重试', 'messageKey':'rFeaturePageUnavailableTryAgainLater1188','code':'content'};
  final parsed = await hostCall('html',{'html':response['data'],'groups':[
    {'key':'meta','selector':'article','fields':[{'key':'title','selector':'h1.am__title'},{'key':'date','selector':'time.am__sub-info__date','attribute':'datetime'},{'key':'cover','selector':'.am__body ._feature-article-body__article_thumbnail img.aie__image','attribute':'src'}]},
    {'key':'paragraphs','selector':'article .am__body ._feature-article-body__paragraph .fab__paragraph p','fields':[{'key':'text'}]},
    {'key':'works','selector':'article .am__body .am__work','fields':[
      {'key':'title','selector':'.am__work__title a'},{'key':'url','selector':'.am__work__title a','attribute':'href'},
      {'key':'image','selector':'img.am__work__illust','attribute':'src'},
      {'key':'author','selector':'.am__work__user-name a'},{'key':'authorUrl','selector':'.am__work__user-name a','attribute':'href'},
      {'key':'avatar','selector':'img.am__work__uesr-icon','attribute':'src'}]},
  ]});
  if (!(parsed['meta'] is List) || parsed['meta'].isEmpty) return {'article':{'id':p['id'],'title':'原站文章暂时无法解析', 'titleKey':'rOriginalArticleCannotBeParsedCurrently1333','pageUrl':uri.toString()},'warning':'原站返回的页面结构无法识别，可打开原文继续阅读。', 'warningKey':'rOriginalPageStructureIsUnrecognizedOpenThe1332','items':[]};
  final meta = parsed['meta'] is List && parsed['meta'].isNotEmpty ? parsed['meta'][0] : {};
  final items = <Map<String,dynamic>>[];
  for (final row in parsed['works'] ?? []) {
    final id = pixivArticleLinkId('${row['url'] ?? ''}','artworks');
    if (id == null) continue;
    final authorId = pixivArticleLinkId('${row['authorUrl'] ?? ''}','users');
    final image = pixivMirrorUrl(row['image'] is String ? row['image'] as String : null);
    final avatar = pixivMirrorUrl(row['avatar'] is String ? row['avatar'] as String : null);
    items.add({'id':id,'title':row['title'],'pageUrl':'https://www.pixiv.net/artworks/$id','creator':{'id':authorId,'name':row['author'],'avatarUrl':avatar,if (avatar != null) 'avatarResource':{'kind':'http','locator':avatar,'headers':mediaHeaders()}},
      'assets':[if (image != null) {'id':'0','thumbnailUrl':image,'thumbnailResource':{'kind':'http','locator':image,'headers':mediaHeaders()}}]});
  }
  final cover = pixivMirrorUrl(meta['cover'] is String ? meta['cover'] as String : null);
  return {'article':{'id':p['id'],'title':meta['title'] ?? '特辑','pageUrl':uri.toString(),'updatedAt':meta['date'],
    'description':(parsed['paragraphs'] ?? []).map((v) => '${v['text'] ?? ''}').join('\n\n'),
    'coverUrl':cover,if(cover != null) 'coverResource':{'kind':'http','locator':cover,'headers':mediaHeaders()}},'items':items,
    if(items.isEmpty) 'warning':'这篇特辑没有可直接浏览的插画。可打开原文查看完整内容。', if (items.isEmpty) 'warningKey':'rThisFeatureHasNoDirectlyBrowsableIllustrations1368'};
}
String? pixivArticleLinkId(String value,String kind) {
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host != 'www.pixiv.net') return null;
  return RegExp('/'+kind+r'/([0-9]+)').firstMatch(uri.path)?.group(1);
}
