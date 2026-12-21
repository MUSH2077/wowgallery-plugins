RemoteSourceAdapter createAdapter() => DanbooruRemoteAdapter();
Map<String, dynamic> mediaHeaders() => {};
Map<String, dynamic> dbLegacyDescription() => {
  'creatorIntegration':{'discoveryOperation':'discoverCreatorLinks','inputs':[
    {'type':'creator','kind':'url','hosts':['danbooru.donmai.us'],'pathMarker':'artists'},
    {'type':'creator','kind':'numeric'}],
    'streams':[{'id':'works','operation':'creatorWorks','backgroundCheck':true,'timestampKind':'indexed'}]},
  'search':{'defaultEntry':'home','scope':'Danbooru 远端标签查询', 'scopeKey':'rDanbooruRemoteTagQuery1421',
    'targets':[{'id':'works','label':'作品', 'labelKey':'rWork686'}],
    'inputs':[{'type':'work','kind':'numeric'},
      {'type':'work','kind':'url','hosts':['danbooru.donmai.us'],'pathMarker':'posts'}]},
  'operations': ['browse','search','getWork','resolveMedia','creator','creatorWorks','resolveCreator','discoverCreatorLinks','favorite'],
  'entries': [{'id':'home','label':'最新', 'labelKey':'rLatest1385','layoutPreset':'editorial_masonry'}, {'id':'ranking','label':'排行', 'labelKey':'rRankings1044','layoutPreset':'editorial_masonry'},
    {'id':'favorites','label':'收藏', 'labelKey':'rFavorite449','layoutPreset':'editorial_masonry'}],
  'filters': [{'key':'includeRestricted','type':'boolean','label':'包含限制级内容', 'labelKey':'rIncludeSensitiveContent746'}],
  'browseSpecs': [
    {'operation':'browse','emptyPageLimit':3},
    {'operation':'search','emptyPageLimit':3},
    {'operation':'creatorWorks','emptyPageLimit':3},
  ],
  'navigation':{'destinations':[
    {'id':'home','label':'作品', 'labelKey':'rWork686','icon':'home','entries':['home']},
    {'id':'ranking','label':'发现', 'labelKey':'rDiscover889','icon':'discover','entries':['ranking']},
    {'id':'favorites','label':'收藏', 'labelKey':'rFavorite449','icon':'favorites','entries':['favorites']},
    {'id':'settings','label':'设置', 'labelKey':'rSettings433','icon':'settings','kind':'settings'}]},
  'auth': {'kind':'form','label':'账号 / API Key', 'labelKey':'rAccountApiKey1348'},
  'mediaQualities':['medium', 'large', 'original'],
    'settings': [ {'key':'username','group':'account','label':'用户名', 'labelKey':'rUsername1323','secret':true},
    {'key':'apiKey','group':'account','label':'API Key','secret':true},
    {'key':'defaultTags','group':'content','label':'默认标签', 'labelKey':'rDefaultTags1023'},
    {'key':'defaultRating','group':'content','label':'默认 rating', 'labelKey':'rDefaultRating1022','default':'safe'}],
  'actions': [{'id':'favorite','label':'收藏', 'labelKey':'rFavorite449','toggle':true}],
};
Future<dynamic> dbLegacyExtra(Map request) async {
  final operation = request['operation'];
  final parameters = request['parameters'] ?? {};
  final creatorResult=await dbCreatorIntegration(request);
  if(creatorResult!=null) return creatorResult;
  if (operation == 'describe' && request['validateOnly'] != true) {
    final description=pluginDescription(); final account=await hostCall('credentials',{});
    if ('${account['username'] ?? ''}'.isEmpty || '${account['apiKey'] ?? ''}'.isEmpty) {
      description['operations'].remove('favorite');
      description['notice']='匿名浏览可用；收藏需要账号和 API Key，搜索限制由账号等级决定。';
      description['noticeKey']='rAnonymousBrowsingIsAvailableFavoritesRequireAn1041';
    }
    return description;
  }
  if (operation=='browse' && (parameters['entry'] ?? 'home')=='home' || operation=='search') {
    final config=request['config'] ?? {};
    final query=dbQuery(parameters, config);
      final account=await hostCall('credentials',{}); final cursor=parameters['cursor'];
      final result=await DanbooruRemoteAdapter().search(query:query,credentials:RemoteCredentials(danbooruUsername:account['username'],danbooruApiKey:account['apiKey']),
        cursor:cursor is Map ? RemotePageCursor(page:cursor['page'] ?? 1,nextPage:cursor['nextPage']) : null,includeNsfw:true);
      return pageJson(result);
  }
  if (operation != 'favorite' && !(operation == 'browse' && parameters['entry'] == 'favorites')) return null;
  final values = await hostCall('credentials', {});
  if ('${values['username'] ?? ''}'.isEmpty || '${values['apiKey'] ?? ''}'.isEmpty) {
    return {'_error':'此操作需要账号和 API Key', 'messageKey':'rThisActionRequiresAnAccountAndApi812','code':'auth'};
  }
  final client = Dio(BaseOptions(baseUrl:'https://danbooru.donmai.us'));
  final headers = {'Authorization':'Basic ${base64Encode(utf8.encode('${values['username']}:${values['apiKey']}'))}'};
  if (operation == 'favorite') {
    if (parameters['value'] == true) {
      await client.post<dynamic>('/favorites.json', data:{'post_id':parameters['id']}, options:Options(headers:headers));
    } else {
      await client.delete<dynamic>('/favorites/${parameters['id']}.json', options:Options(headers:headers));
    }
    return {'ok':true};
  }
  final adapter = DanbooruRemoteAdapter();
  final result = await adapter.search(query:'fav:${values['username']}',
    credentials:RemoteCredentials(danbooruUsername:values['username'],danbooruApiKey:values['apiKey']),
    cursor:parameters['cursor'] is Map ? RemotePageCursor(page:parameters['cursor']['nextPage'] ?? 1) : null,
    includeNsfw: parameters['includeRestricted'] == true);
  return pageJson(result);
}

String dbQuery(Map parameters, Map config) {
  final parts = '${parameters['query'] ?? ''}'
      .trim().split(RegExp(r'\s+')).where((v) => v.isNotEmpty).toList();
  final explicitRating = parts.any((v) => RegExp(r'^-?rating:').hasMatch(v));
  final explicitOrder = parts.any((v) => RegExp(r'^(order|ordpool|ordfavgroup):').hasMatch(v));
  final defaults = '${config['defaultTags'] ?? ''}'.trim().split(RegExp(r'\s+'));
  parts.addAll(defaults.where((v) => v.isNotEmpty &&
    !(RegExp(r'^-?rating:').hasMatch(v) && (explicitRating || parameters['rating'] != null || parameters['includeRestricted'] == true)) &&
    !(RegExp(r'^(order|ordpool|ordfavgroup):').hasMatch(v) && (explicitOrder || parameters['sort'] != null))));
  if (!parts.any((v) => RegExp(r'^-?rating:').hasMatch(v))) {
    if (parameters['rating'] != null || parameters['includeRestricted'] == true) {
      final raw = '${parameters['rating'] ?? 'all'}';
      final rating = raw == 'safe' ? 'g' : raw;
      if (['g','s','q','e'].contains(rating)) parts.add('rating:$rating');
    } else if (config['defaultRatings'] is List && (config['defaultRatings'] as List).isNotEmpty) {
      final allowed = (config['defaultRatings'] as List)
          .map((v) => v == 'safe' ? 'g' : '$v')
          .where((v) => ['g','s','q','e'].contains(v))
          .toSet()
          .toList();
      if (allowed.isNotEmpty && allowed.length < 4) {
        parts.add('rating:${allowed.join(',')}');
      }
    } else {
      final raw = '${config['defaultRating'] ?? 'safe'}';
      final rating = raw == 'safe' ? 'g' : raw;
      if (['g','s','q','e'].contains(rating)) parts.add('rating:$rating');
    }
  }
  final effectiveSort = parameters['sort'] ?? config['defaultSort'];
  if (!parts.any((v) => RegExp(r'^(order|ordpool|ordfavgroup):').hasMatch(v)) &&
      effectiveSort != null && effectiveSort != 'id' && '$effectiveSort'.isNotEmpty) {
    parts.add('order:$effectiveSort');
  }
  return parts.join(' ');
}
