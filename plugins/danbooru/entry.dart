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
