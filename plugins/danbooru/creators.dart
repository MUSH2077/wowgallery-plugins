// Artist records are mapping evidence; their names remain works lookup tags.
Future<dynamic> dbArtistRead(String path,Map query) async {
  final response=await hostCall('http',{'method':'GET','url':'https://danbooru.donmai.us$path',
    'query':query,'headers':{'User-Agent':'WowGallery/1.0 (creator mapping)'},'minimumIntervalMs':1000});
  return response['data'];
}
Map dbArtistMapping(Map artist) => {
  'namespace':'danbooru.donmai.us','recordId':'${artist['id']}',
  'name':artist['name'],'aliases':artist['other_names'] ?? [],
  'deleted':artist['is_deleted']==true,'banned':artist['is_banned']==true,'updatedAt':artist['updated_at'],
  'links':[{'url':'https://danbooru.donmai.us/artists/${artist['id']}','active':artist['is_deleted']!=true},
    for(final raw in artist['urls'] ?? []) if(raw is Map && raw['url'] is String)
    {'url':raw['url'],'active':raw['is_active']==true}],
};
Future<Map> dbCurrentArtist(Map artist,List seen,String only) async {
  final name='${artist['name']}';
  if(artist['is_deleted']!=true || seen.length>=8 || seen.contains(name)) return artist;
  var alias=artist['tag_alias'];
  if(alias is! Map || alias['status']!='active') {
    final rows=await dbArtistRead('/tag_aliases.json',{'search[antecedent_name]':name,'search[status]':'active',
      'only':'antecedent_name,consequent_name,status','limit':2});
    alias=rows is List && rows.length==1 ? rows[0] : null;
  }
  if(alias is! Map || alias['status']!='active') return artist;
  final next=await dbArtistRead('/artists.json',{'search[name]':alias['consequent_name'],'only':only,'limit':2});
  if(next is! List || next.length!=1) return artist;
  return await dbCurrentArtist(next[0],[...seen,name],only);
}
Future<Map> dbDiscoverCreators(Map parameters) async {
  final input='${parameters['url'] ?? parameters['query'] ?? parameters['id'] ?? ''}'.trim();
  final uri=Uri.tryParse(input);
  var record='${parameters['recordId'] ?? ''}';
  if(record.isEmpty && parameters['search']!=true && RegExp(r'^\d{1,16}$').hasMatch(input)) record=input;
  if(record.isEmpty && uri!=null && uri.host.endsWith('donmai.us') &&
      uri.pathSegments.length==2 && uri.pathSegments[0]=='artists') record=uri.pathSegments[1];
  final only='id,name,other_names,is_deleted,is_banned,updated_at,urls,tag_alias';
  dynamic raw;
  if(RegExp(r'^\d{1,16}$').hasMatch(record)) {
    raw=await dbArtistRead('/artists/$record.json',{'only':only});
  }
  else if(uri!=null && ['http','https'].contains(uri.scheme) && !uri.host.endsWith('donmai.us')) {
    raw=await dbArtistRead('/artists.json',{'search[url_matches]':input,'limit':20,'only':only});
  } else {
    final name=uri!=null && uri.host.endsWith('donmai.us') ? uri.queryParameters['search[name]'] ?? input : input;
    raw=await dbArtistRead('/artists.json',{
      parameters['search']==true ? 'search[any_name_matches]' : 'search[name]':parameters['search']==true ? '*$name*' : name,
      'limit':20,'only':only});
    if(raw is List && raw.isEmpty && parameters['search']!=true && name.isNotEmpty) {
      final aliases=await dbArtistRead('/tag_aliases.json',{'search[antecedent_name]':name,'search[status]':'active',
        'only':'antecedent_name,consequent_name,status','limit':2});
      if(aliases is List && aliases.length==1 && aliases[0]['status']=='active') {
        raw=await dbArtistRead('/artists.json',{'search[name]':aliases[0]['consequent_name'],'limit':20,'only':only});
      }
    }
  }
  if(raw is! Map && raw is! List) return {'_error':'Danbooru 作者接口返回无效数据', 'messageKey':'rDanbooruCreatorApiReturnedInvalidData1426','code':'plugin'};
  final artists=raw is Map ? [raw] : raw;
  if(artists.any((v)=>v is! Map || v['id']==null || v['name'] is! String)) {
    return {'_error':'Danbooru 作者接口返回结构已变化', 'messageKey':'rDanbooruCreatorResponseStructureChanged1425','code':'plugin'};
  }
  final result=[];
  for(final artist in artists) {
    if(artist is! Map) continue;
    final current=await dbCurrentArtist(artist,[],only);
    if(!result.any((v)=>'${v['recordId']}'=='${current['id']}')) result.add(dbArtistMapping(current));
  }
  return {'matches':result};
}
Future<Map?> dbCreatorIntegration(Map request) async {
  final operation=request['operation'];
  final parameters=request['parameters'] ?? {};
  if(operation=='discoverCreatorLinks') return await dbDiscoverCreators(parameters);
  if(operation!='creator' && operation!='resolveCreator') return null;
  final discovered=await dbDiscoverCreators(parameters);
  if(discovered['_error']!=null) return discovered;
  final matches=discovered['matches'];
  if(matches is! List || matches.length!=1 || matches[0]['deleted']==true) {
    return operation=='resolveCreator' ? {'creator':null,'candidates':matches} :
      {'_error':'未找到唯一有效的 Danbooru 作者映射，请选择作者记录或检查别名', 'messageKey':'rNoUniqueValidDanbooruCreatorMappingSelect1238','code':'content'};
  }
  final record=matches[0];
  final name='${record['name']}';
  final profileUrl='https://danbooru.donmai.us/artists/${record['recordId']}';
  final aliases=(record['aliases'] as List? ?? []).where((value)=>value is String)
      .map((value)=>value.trim()).where((value)=>value.isNotEmpty && value!=name).toSet().toList();
  final links=(record['links'] as List? ?? []).where((value)=>value is Map &&
      value['active']==true && value['url'] is String && value['url']!=profileUrl)
      .map((value)=>value['url']).toSet().toList();
  final creator={'id':name,'lookupKey':name,'name':name,'displayName':name,
    'profileUrl':profileUrl,'statistics':[],
    'profileFields':[
      if(aliases.isNotEmpty) {'label':'别名','labelKey':'artistAliases','value':aliases.join(' · ')},
      for(final url in links) {'label':'站点链接','labelKey':'artistWebsite','value':url,'url':url},
    ],
    'identity':{'namespace':'danbooru.donmai.us','id':record['recordId'],'verified':true},
    'mapping':record,'accounts':[{'id':name,'lookupKey':name,'name':name,'sourceId':'danbooru',
      'url':'https://danbooru.donmai.us/artists/${record['recordId']}'}]};
  return operation=='resolveCreator' ? {'creator':creator} : creator;
}
