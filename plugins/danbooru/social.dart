// Remote mutations require independent reads. No local library side effects.
Map<String, dynamic> asMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
Map<String, dynamic> pluginDescription() {
  final d = dbReadDescription();
  d['operations'].addAll([
    'favorite',
    'vote',
    'interactionInfo',
    'comments',
    'sendComment',
    'confirmComment',
    'favoriteGroups',
    'favoriteGroupWorks',
    'favoriteGroupInfo',
    'saveFavoriteGroup',
    'deleteFavoriteGroup',
    'favoriteGroupMembership',
    'setFavoriteGroupMembership',
    'readBlacklist',
    'saveBlacklist',
    'compileBlacklist',
    'confirmFavoriteGroup',
    'confirmFavoriteGroupDeletion',
    'confirmFavoriteGroupMembership',
    'confirmBlacklist',
  ]);
  d['auth']['identityOperation'] = 'accountInfo';
  d['auth']['identityCredential'] = 'userId';
  d['visibility'] = {
    'operation': 'readBlacklist',
    'accountCredential': 'userId',
    'requiresCredentials': ['username', 'apiKey'],
    'label': 'Danbooru 账号黑名单（本机展示过滤）', 'labelKey':'rDanbooruAccountBlacklistLocalDisplayFiltering1424',
  };
  d['interactions'] = [
    {
      'id': 'favorite',
      'label': 'Danbooru 收藏', 'labelKey':'rDanbooruFavorites1419',
      'operation': 'favorite',
      'read': 'interactionInfo',
      'stateKey': 'isFavorite',
      'accountCredential': 'userId',
      'countKey': 'bookmarks',
    },
    {
      'id': 'vote',
      'label': '投票', 'labelKey':'rVote1201',
      'operation': 'vote',
      'read': 'interactionInfo',
      'stateKey': 'vote',
      'accountCredential': 'userId',
      'countKey': 'score',
      'choices': [
        {'value': 1, 'label': '赞成', 'labelKey':'rUpvote622', 'icon': 'upvote'},
        {'value': 0, 'label': '未投票', 'labelKey':'rNoVote1237', 'icon': 'neutral'},
        {'value': -1, 'label': '反对', 'labelKey':'rDownvote194', 'icon': 'downvote'},
      ],
    },
  ];
  d['commentEditor'] = {
    'operation': 'sendComment',
    'confirmOperation': 'confirmComment',
    'accountCredential': 'userId',
    'identityOperation': 'accountInfo',
    'draftScope': 'account',
    'title': '评论', 'titleKey':'rComments1054',
    'replyMode': 'quote',
    'replyLabel': '引用回复',
    'maxLength': 15000,
  };
  d['entries'].add({
    'id': 'favoriteGroups',
    'label': '收藏组', 'labelKey':'rFavoriteGroups1157',
    'operation': 'favoriteGroups',
  });
  d['navigation']['destinations'][2]['entries'].add('favoriteGroups');
  d['browseSpecs'].addAll([
    {
      'operation': 'browse',
      'entry': 'favorites',
      'emptyPageLimit': 3,
      'filters': d['browseSpecs'][0]['filters'],
      'sorts': d['browseSpecs'][0]['sorts'],
      'refreshOn': ['favorite', 'vote'],
    },
    {
      'operation': 'favoriteGroupWorks',
      'emptyPageLimit': 3,
      'filters': [],
      'sorts': [],
    },
    {'operation': 'favoriteGroups', 'filters': [], 'sorts': []},
    {
      'operation': 'browse',
      'entry': 'favoriteGroups',
      'filters': [],
      'sorts': [],
    },
  ]);
  for (final spec in d['browseSpecs']) {
    if (spec['operation'] == 'favoriteGroups' ||
        spec['entry'] == 'favoriteGroups' ||
        spec['operation'] == 'favoriteGroupWorks') {
      spec['refreshOn'] = [
        'saveFavoriteGroup',
        'deleteFavoriteGroup',
        'setFavoriteGroupMembership',
      ];
    }
  }
  d['actions'].addAll([
    {
      'id': 'createFavoriteGroup',
      'operation': 'saveFavoriteGroup',
      'label': '创建收藏组', 'labelKey':'rCreateFavoriteGroup807',
      'pageEntry': 'favoriteGroups',
      'read': 'favoriteGroupInfo',
      'confirmedWrite': true,
      'scope': 'collection',
      'accountCredential': 'userId',
      'defaults': {'name': '', 'isPublic': true},
      'parameters': {'id': ''},
    },
    {
      'id': 'manageFavoriteGroup',
      'operation': 'saveFavoriteGroup',
      'label': '编辑收藏组', 'labelKey':'rEditFavoriteGroup751',
      'read': 'favoriteGroupInfo',
      'confirmedWrite': true,
      'scope': 'collection',
      'accountCredential': 'userId',
    },
    {
      'id': 'deleteFavoriteGroup',
      'operation': 'deleteFavoriteGroup',
      'label': '删除收藏组', 'labelKey':'rDeleteFavoriteGroup1122',
      'read': 'favoriteGroupInfo',
      'confirmedWrite': true,
      'scope': 'collection',
      'accountCredential': 'userId',
      'parameters': {'delete': true},
    },
    {
      'id': 'favoriteGroupMembership',
      'operation': 'setFavoriteGroupMembership',
      'label': '收藏组成员', 'labelKey':'rFavoriteGroupMembers1158',
      'target': 'favorite',
      'trigger': 'longPress',
      'read': 'favoriteGroupMembership',
      'confirmedWrite': true,
      'scope': 'work',
      'accountCredential': 'userId',
    },
    {
      'id': 'accountBlacklist',
      'operation': 'saveBlacklist',
      'label': 'Danbooru 账号黑名单', 'labelKey':'rDanbooruAccountBlacklist1423',
      'settingsPage': true,
      'read': 'readBlacklist',
      'confirmedWrite': true,
      'scope': 'account',
      'accountCredential': 'userId',
      'fields': [
        {
          'key': 'text',
          'label': '远端规则（每行一条）', 'labelKey':'rRemoteRulesOnePerLine1335',
          'type': 'multiline',
          'hint': '明确保存才修改账号规则。与“在本应用屏蔽”独立；未知表达式保留但不执行。', 'hintKey':'rAccountRulesChangeOnlyWhenExplicitlySaved1020',
        },
      ],
    },
  ]);
  for (final action in d['actions']) {
    if (action['operation'] == 'saveFavoriteGroup') {
      action['confirmOperation'] = 'confirmFavoriteGroup';
      action['confirmationParameters'] = ['name', 'isPublic', 'postIds'];
      action['normalizers'] = {'name': 'underscoreWhitespace'};
    } else if (action['operation'] == 'deleteFavoriteGroup') {
      action['confirmOperation'] = 'confirmFavoriteGroupDeletion';
      action['confirmationParameters'] = [];
    } else if (action['operation'] == 'setFavoriteGroupMembership') {
      action['confirmOperation'] = 'confirmFavoriteGroupMembership';
      action['confirmationParameters'] = ['groupId', 'include'];
    } else if (action['operation'] == 'saveBlacklist') {
      action['confirmOperation'] = 'confirmBlacklist';
      action['confirmationParameters'] = [];
      action['confirmationHashes'] = ['text'];
      action['normalizers'] = {'text': 'trimLines'};
    }
  }
  return d;
}

Future<Map> dbAccount() async {
  final p = await dbProfile();
  await hostCall('secretWrite', {'field': 'userId', 'value': '${p['id']}'});
  await hostCall('secretWrite', {
    'field': 'accountName', 'value': '${p['name'] ?? ''}',
  });
  return p;
}

void dbMayWrite(Map p) {
  if (p['is_banned'] == true || p['is_restricted'] == true)
    throw DbFailure('当前账号被限制为只读', 'permission');
}

Future<Map<String, dynamic>> dbInteraction(String id, Map p) async {
  final favorites = dbRows(
    await dbHttp(
      '/favorites.json',
      auth: true,
      query: {'search[post_id]': id, 'search[user_id]': p['id'], 'limit': 100},
    ),
  );
  final votes = dbRows(
    await dbHttp(
      '/post_votes.json',
      auth: true,
      query: {
        'search[post_id]': id,
        'search[user_id]': p['id'],
        'search[is_deleted]': false,
        'limit': 100,
      },
    ),
  );
  if (favorites.any(
        (v) => '${v['post_id']}' != id || '${v['user_id']}' != '${p['id']}',
      ) ||
      votes.any(
        (v) =>
            '${v['post_id']}' != id ||
            '${v['user_id']}' != '${p['id']}' ||
            v['id'] is! num ||
            ![1, -1].contains(v['score']),
      ))
    throw DbFailure('互动回读缺少可靠状态，请在原站核对', 'pending_write');
  final active = votes.where((v) => v['is_deleted'] != true).toList();
  if (active.length > 1) throw DbFailure('投票状态不唯一', 'pending_write');
  final post = await dbHttp('/posts/$id.json', auth: true);
  if (post is! Map || post['score'] is! num || post['fav_count'] is! num)
    throw DbFailure('未能回读评分及收藏数', 'pending_write');
  return {
    'isFavorite': favorites.isNotEmpty,
    'vote': active.isEmpty ? 0 : active.first['score'],
    'voteId': active.isEmpty ? null : '${active.first['id']}',
    'stats': {
      'score': post['score'],
      'bookmarks': post['fav_count'],
      'upvotes': post['up_score'],
      'downvotes': post['down_score'] is num ? post['down_score'].abs() : null,
    },
  };
}

List<String> dbIds(dynamic input) {
  final values = input is List ? input : '$input'.split(RegExp(r'[\s,]+'));
  final result = <String>[];
  for (final value in values) {
    if ('$value'.isEmpty) continue;
    if (!RegExp(r'^\d+$').hasMatch('$value'))
      throw DbFailure('作品 ID 无效', 'query');
    if (!result.contains('$value')) result.add('$value');
  }
  if (result.length > 10000) throw DbFailure('收藏组最多 10,000 个作品', 'query');
  return result;
}

bool dbSame(List a, List b) =>
    jsonEncode(a.map((v) => '$v').toList()) ==
    jsonEncode(b.map((v) => '$v').toList());
Future<Map> dbGroup(String id, Map p) async {
  final g = await dbHttp('/favorite_groups/$id.json', auth: true);
  if (g is! Map || g['post_ids'] is! List || '${g['id']}' != id)
    throw DbFailure('收藏组资料缺失', 'protocol');
  if ('${g['creator_id']}' != '${p['id']}')
    throw DbFailure('只能管理自己的收藏组', 'permission');
  return g;
}

List<Map<String, dynamic>> dbGroupFields(Map p, {bool existing = false}) => [
  {'key': 'name', 'label': '名称', 'labelKey':'rName347'},
  if ((p['level'] as num? ?? 0) >= 30)
    {'key': 'isPublic', 'label': '公开收藏组', 'labelKey':'rPublicFavoriteGroups916', 'type': 'boolean'},
  if (existing) {'key': 'postIds', 'label': '拖动调整作品顺序', 'labelKey':'rDragToReorderWorks1216', 'type': 'orderedIds'},
];
Map<String, dynamic> dbComment(Map row) => {
  'id': '${row['id']}',
  'text': row['body'],
  'postedAt': row['created_at'],
  'author': {
    'id': '${row['creator_id']}',
    'name': row['creator_name'] ?? '${row['creator_id']}',
    'profileUrl': 'https://danbooru.donmai.us/users/${row['creator_id']}',
    'externalProfile': true,
  },
};
Future<Map<String, dynamic>> dbConfirmComment(
  String id,
  String postId,
  Map p,
) async {
  final c = await dbHttp('/comments/$id.json', auth: true);
  if (c is! Map ||
      '${c['id']}' != id ||
      '${c['post_id']}' != postId ||
      '${c['creator_id']}' != '${p['id']}' ||
      c['body'] is! String)
    return {'confirmed': false, 'createdId': id, 'message': '评论资料未能独立核对', 'messageKey':'rCommentDataCouldNotBeIndependentlyVerified1057'};
  return {
    'confirmed': true,
    'createdId': id,
    'body': c['body'],
    'comment': dbComment(c),
  };
}

Map<String, dynamic> dbCompileBlacklist(String text) {
  if (text.length > 100000 || text.split('\n').length > 5000)
    throw DbFailure('黑名单超过允许大小', 'query');
  final predicates = <Map<String, dynamic>>[], unsupported = <String>[];
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final all = <Map<String, dynamic>>[], any = <Map<String, dynamic>>[];
    var valid = true;
    final terms = line.split(RegExp(r'\s+'));
    if (terms.length > 5000) throw DbFailure('黑名单条件过多', 'query');
    for (var term in terms) {
      term = term
          .toLowerCase(); // Matches the server's blacklist_rules normalization.
      final optional = term.startsWith('~');
      if (optional) term = term.substring(1);
      if (optional && (term.startsWith('-') || term.contains(':'))) {
        valid = false;
        break;
      }
      final negative = term.startsWith('-');
      if (negative) term = term.substring(1);
      Map<String, dynamic>? rule;
      if (RegExp(r'^[A-Za-z0-9_()/.!+\u0080-\uffff]+$').hasMatch(term) &&
          !term.contains(':'))
        rule = {'op': 'tag', 'value': term};
      else if (RegExp(r'^rating:[gsqe][a-z_]*$').hasMatch(term))
        rule = {
          'op': 'eq',
          'field': 'rating',
          'value': term.split(':').last.substring(0, 1),
        };
      else if (RegExp(r'^score:<-?\d+$').hasMatch(term))
        rule = {
          'op': 'lt',
          'field': 'score',
          'value': int.parse(term.substring(7)),
        };
      else if (RegExp(r'^uploaderid:\d+$').hasMatch(term))
        rule = {'op': 'eq', 'field': 'uploaderId', 'value': term.substring(11)};
      else if (RegExp(
        r'^status:(pending|flagged|deleted|banned)$',
      ).hasMatch(term))
        rule = {
          'op': 'contains',
          'field': 'status',
          'value': term.split(':').last,
        };
      if (rule == null) {
        valid = false;
        break;
      }
      if (negative)
        rule = {
          'op': 'not',
          'items': [rule],
        };
      if (optional)
        any.add(rule);
      else
        all.add(rule);
    }
    if (!valid) {
      unsupported.add(line);
      continue;
    }
    if (any.isNotEmpty) all.add({'op': 'any', 'items': any});
    if (all.isNotEmpty) predicates.add({'op': 'all', 'items': all});
  }
  return {
    'predicates': predicates,
    'unsupported': unsupported,
    if (unsupported.isNotEmpty)
      'warning': '${unsupported.length} 条规则保留原文，当前应用不执行', if (unsupported.isNotEmpty) 'warningKey':'rRulesRetainedVerbatimThisAppDoesNot718', if (unsupported.isNotEmpty) 'warningArgs':{'p0':unsupported.length},
  };
}

Future<dynamic> dbSocial(Map request) async {
  final op = '${request['operation']}',
      a = asMap(request['parameters']),
      config = asMap(request['config']);
  final id = '${a['id'] ?? ''}';
  if (op.startsWith('confirmFavoriteGroup') || op == 'confirmBlacklist') {
    final p = await dbAccount();
    if (op == 'confirmBlacklist') {
      if (p['blacklisted_tags'] is! String)
        throw DbFailure('账号黑名单无法读取', 'protocol');
      return {
        ...dbCompileBlacklist(p['blacklisted_tags']),
        'text': p['blacklisted_tags'],
        'confirmed': true,
      }; // Host compares the privately retained desired hash.
    }
    final gid =
        '${a['createdId'] ?? (op == 'confirmFavoriteGroupMembership' ? a['groupId'] : id) ?? ''}';
    if (gid.isEmpty)
      return {'confirmed': false, 'message': '缺少创建 ID，请在原站核对，勿重复创建', 'messageKey':'rCreationIdMissingCheckTheOriginalSite1105'};
    if (op == 'confirmFavoriteGroupDeletion') {
      try {
        await dbHttp('/favorite_groups/$gid.json', auth: true);
      } on DbFailure catch (e) {
        if (e.code == 'content') return {'confirmed': true};
        rethrow;
      }
      return {'confirmed': false};
    }
    final g = await dbGroup(gid, p);
    if (op == 'confirmFavoriteGroupMembership')
      return {
        'confirmed':
            dbIds(g['post_ids']).contains(id) == (a['include'] == true),
      };
    final name = '${a['name'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), '_');
    return {
      'confirmed':
          g['name'] == name &&
          g['is_public'] == (a['isPublic'] != false) &&
          dbSame(dbIds(g['post_ids']), dbIds(a['postIds'] ?? [])),
    };
  }
  if (op == 'describe' && request['validateOnly'] != true) {
    final d = pluginDescription();
    final c = await hostCall('credentials', {});
    if ('${c['username'] ?? ''}'.isEmpty || '${c['apiKey'] ?? ''}'.isEmpty) {
      d['operations'].removeWhere(
        (v) => [
          'favorite',
          'vote',
          'sendComment',
          'saveFavoriteGroup',
          'deleteFavoriteGroup',
          'setFavoriteGroupMembership',
          'saveBlacklist',
        ].contains(v),
      );
      d['interactions'] = [];
      d['notice'] = '匿名浏览可用；收藏、投票、评论与账号黑名单需要用户名及 API Key。';
      d['noticeKey'] = 'rAnonymousBrowsingIsAvailableFavoritesVotingComments1040';
    }
    return d;
  }
  if (op == 'getWork') {
    dbRelationshipId(id);
    final raw = await dbHttp('/posts/$id.json', query: {'only': dbPostSelection(detail: true)});
    if (raw is! Map || '${raw['id']}' != id) throw DbFailure('作品资料缺失', 'protocol');
    final work = dbPost(raw);
    await dbAttachRelationships(work, raw, dbRelationshipId(id));
    final c = await hostCall('credentials', {});
    if ('${c['username'] ?? ''}'.isNotEmpty &&
        '${c['apiKey'] ?? ''}'.isNotEmpty) {
      try {
        final profile = await dbAccount();
        final interaction = await dbInteraction(id, profile);
        work.addAll(interaction);
      } on DbFailure catch (e) {
        work['interactionNotice'] = '互动状态未能核对：${e.message}';
        work['interactionNoticeKey'] = 'rInteractionStateCouldNotBeVerified942';
        work['interactionNoticeArgs'] = {'p0': e.message};
      }
    }
    return work;
  }
  if (op == 'compileBlacklist') return dbCompileBlacklist('${a['text'] ?? ''}');
  if (op == 'accountInfo') {
    final p = await dbAccount();
    return {
      'id': '${p['id']}',
      'userId': '${p['id']}',
      'label': '${p['name']} · 等级 ${p['level']}', 'labelKey':'rLevel714', 'labelArgs':{'p0':p['name'],'p1':p['level']},
      'name': p['name'],
      'level': p['level'],
      'tagQueryLimit': p['tag_query_limit'],
      'isRestricted': p['is_restricted'] == true,
    };
  }
  if (op == 'interactionInfo' || op == 'favorite' || op == 'vote') {
    final p = await dbAccount();
    if (op == 'interactionInfo') return await dbInteraction(id, p);
    dbMayWrite(p);
    final before = await dbInteraction(id, p);
    if (op == 'favorite') {
      if (a['value'] is! bool) throw DbFailure('收藏状态无效', 'query');
      if (a['value'] != before['isFavorite']) {
        if (a['value'] == true) {
          await dbHttp(
            '/favorites.json',
            method: 'POST',
            data: {'post_id': id},
            auth: true,
          );
        } else {
          await dbHttp('/favorites/$id.json', method: 'DELETE', auth: true);
        }
      }
    } else {
      if (![1, 0, -1].contains(a['value']))
        throw DbFailure('投票只能是赞成、反对或未投票', 'query');
      if (before['vote'] != a['value']) {
        if (a['value'] == 0) {
          if (before['voteId'] == null)
            throw DbFailure('缺少投票记录 ID', 'pending_write');
          await dbHttp(
            '/post_votes/${before['voteId']}.json',
            method: 'DELETE',
            auth: true,
          );
        } else {
          await dbHttp(
            '/posts/$id/votes.json',
            method: 'POST',
            data: {'score': a['value']},
            auth: true,
          );
        }
      }
    }
    try {
      final after = await dbInteraction(id, p);
      return {
        ...after,
        'confirmed':
            after[op == 'favorite' ? 'isFavorite' : 'vote'] == a['value'],
      };
    } on DbFailure catch (e) {
      return {'confirmed': false, 'message': e.message};
    }
  }
  if (op == 'browse' && a['entry'] == 'favorites') {
    final p = await dbAccount();
    final result = await dbPostPage(
      dbEffectiveQuery({
        ...a,
        'query': 'fav:${p['name']} ${a['query'] ?? ''}',
      }, config),
      a,
    );
    for (final item in result['items']) item['isFavorite'] = true;
    return result;
  }
  if (op == 'favoriteGroups' ||
      op == 'browse' && a['entry'] == 'favoriteGroups') {
    final p = await dbAccount();
    final rows = dbRows(
      await dbHttp(
        '/favorite_groups.json',
        auth: true,
        query: {'search[creator_id]': p['id'], 'page': dbPage(a), 'limit': 30},
      ),
    );
    return {
      'records': [
        for (final g in rows)
          {
            'id': '${g['id']}',
            'title': g['name'],
            'subtitle':
                '${(g['post_ids'] as List? ?? []).length} 个作品 · ${g['is_public'] == true ? '公开' : '私密'}', 'subtitleKey':g['is_public']==true ? 'favoriteGroupPublic':'favoriteGroupPrivate', 'subtitleArgs':{'p0':(g['post_ids'] as List? ?? []).length},
            'browseOperation': 'favoriteGroupWorks',
            'actions': [
              for (final action in pluginDescription()['actions'])
                if ([
                  'manageFavoriteGroup',
                  'deleteFavoriteGroup',
                ].contains(action['id']))
                  action,
            ],
          },
      ],
      'cursor': rows.length < 30 ? null : {'nextPage': dbPage(a) + 1},
    };
  }
  if (op == 'favoriteGroupWorks') {
    final p = await dbAccount();
    final g = await dbGroup(id, p);
    final ids = dbIds(g['post_ids']),
        offset = (asMap(a['cursor'])['offset'] as num? ?? 0).toInt();
    final chunk = ids.skip(offset).take(30).toList();
    final rows = chunk.isEmpty
        ? <Map<String, dynamic>>[]
        : dbRows(
            await dbHttp(
              '/posts.json',
              auth: true,
              query: {'tags': 'id:${chunk.join(',')}', 'limit': 30},
            ),
          );
    return {
      'items': [
        for (final pid in chunk)
          for (final row in rows)
            if ('${row['id']}' == pid) dbPost(row),
      ],
      'cursor': offset + chunk.length < ids.length
          ? {'offset': offset + chunk.length}
          : null,
      'series': {'title': g['name'], 'id': id},
      'accountId': '${p['id']}',
    };
  }
  if (op == 'favoriteGroupInfo') {
    final p = await dbAccount();
    if (id.isEmpty) return {'fields': dbGroupFields(p), 'isPublic': true};
    final g = await dbGroup(id, p);
    final ids = dbIds(g['post_ids']);
    return {
      'name': g['name'],
      'isPublic': g['is_public'],
      'postIds': ids,
      'expectedPostIds': ids,
      'fields': dbGroupFields(p, existing: true),
    };
  }
  if (op == 'saveFavoriteGroup' || op == 'deleteFavoriteGroup') {
    final p = await dbAccount();
    dbMayWrite(p);
    Map? old;
    if (id.isNotEmpty) {
      old = await dbGroup(id, p);
      if (a['expectedPostIds'] is! List ||
          !dbSame(dbIds(old['post_ids']), dbIds(a['expectedPostIds'])))
        throw DbFailure('收藏组成员已变化，请重新读取后提交', 'conflict');
    }
    if (op == 'deleteFavoriteGroup') {
      await dbHttp('/favorite_groups/$id.json', method: 'DELETE', auth: true);
      try {
        await dbHttp('/favorite_groups/$id.json', auth: true);
      } on DbFailure catch (e) {
        if (e.code == 'content') return {'confirmed': true};
        rethrow;
      }
      return {'confirmed': false, 'message': '删除后仍能读取该收藏组', 'messageKey':'rFavoriteGroupIsStillReadableAfterDeletion1121'};
    }
    final name = '${a['name'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), '_');
    if (name.isEmpty) throw DbFailure('请填写名称', 'query');
    final public = a['isPublic'] != false;
    if (!public && (p['level'] as num? ?? 0) < 30)
      throw DbFailure('私密收藏组需要 Gold 及以上账号', 'permission');
    final ids = id.isEmpty ? <String>[] : dbIds(a['postIds']);
    if (old != null &&
        (ids.toSet().length != dbIds(old['post_ids']).toSet().length ||
            !ids.toSet().containsAll(dbIds(old['post_ids']))))
      throw DbFailure('排序表单不能新增或删除成员，请使用成员管理', 'query');
    final saved = await dbHttp(
      id.isEmpty ? '/favorite_groups.json' : '/favorite_groups/$id.json',
      method: id.isEmpty ? 'POST' : 'PATCH',
      auth: true,
      data: {
        'favorite_group': {
          'name': name,
          'is_public': public,
          if (id.isNotEmpty) 'post_ids': ids.map(int.parse).toList(),
        },
      },
    );
    final gid = id.isNotEmpty
        ? id
        : saved is Map
        ? '${saved['id'] ?? ''}'
        : '';
    if (gid.isEmpty)
      return {'confirmed': false, 'message': '站点未返回创建 ID，请在原站核对', 'messageKey':'rSiteDidNotReturnACreationId1345'};
    try {
      final after = await dbGroup(gid, p);
      final canonicalName = saved is Map && saved['name'] is String
          ? saved['name']
          : name;
      return {
        'confirmed':
            after['name'] == canonicalName &&
            after['is_public'] == public &&
            dbSame(dbIds(after['post_ids']), ids),
        'createdId': gid,
      };
    } on DbFailure catch (e) {
      return {'confirmed': false, 'createdId': gid, 'message': e.message};
    }
  }
  if (op == 'favoriteGroupMembership') {
    final p = await dbAccount();
    final rows = dbRows(
      await dbHttp(
        '/favorite_groups.json',
        auth: true,
        query: {'search[creator_id]': p['id'], 'limit': 1000},
      ),
    );
    return {
      'fields': [
        {
          'key': 'groupId',
          'label': '收藏组', 'labelKey':'rFavoriteGroups1157',
          'type': 'select',
          'options': [
            for (final g in rows)
              {
                'value': '${g['id']}',
                'label':
                    '${g['name']} ${(g['post_ids'] as List? ?? []).contains(int.tryParse(id)) ? '（已包含）' : ''}', 'labelKey':(g['post_ids'] as List? ?? []).contains(int.tryParse(id)) ? 'favoriteGroupIncluded':'favoriteGroupName', 'labelArgs':{'p0':g['name']},
              },
          ],
        },
        {'key': 'include', 'label': '将此作品加入所选组（关闭即移出）', 'labelKey':'rAddThisWorkToTheSelectedGroup952', 'type': 'boolean'},
      ],
      'include': true,
      if (rows.isEmpty) 'warning': '还没有收藏组，请到“收藏 → 收藏组”创建', if (rows.isEmpty) 'warningKey':'rNoFavoriteGroupsYetCreateOneUnder935',
    };
  }
  if (op == 'setFavoriteGroupMembership') {
    final p = await dbAccount();
    dbMayWrite(p);
    final gid = '${a['groupId'] ?? ''}';
    if (gid.isEmpty) throw DbFailure('请选择收藏组', 'query');
    final before = await dbGroup(gid, p);
    final include = a['include'] == true;
    if (dbIds(before['post_ids']).contains(id) != include) {
      await dbHttp(
        '/favorite_groups/$gid/${include ? 'add_post' : 'remove_post'}.json',
        method: 'PUT',
        auth: true,
        data: {'post_id': id},
      );
    }
    final after = await dbGroup(gid, p);
    return {'confirmed': dbIds(after['post_ids']).contains(id) == include};
  }
  if (op == 'comments') {
    final rows = dbRows(
      await dbHttp(
        '/comments.json',
        query: {
          'search[post_id]': id,
          'group_by': 'comment',
          'page': dbPage(a),
          'limit': 30,
        },
      ),
    );
    return {
      'comments': rows.map(dbComment).toList(),
      'cursor': rows.length < 30 ? null : {'nextPage': dbPage(a) + 1},
    };
  }
  if (op == 'sendComment' || op == 'confirmComment') {
    final p = await dbAccount();
    dbMayWrite(p);
    if (op == 'confirmComment')
      return await dbConfirmComment('${a['createdId']}', id, p);
    var text = '${a['text'] ?? ''}'.trim();
    if (text.isEmpty || text.length > 15000)
      throw DbFailure('评论需包含 1–15,000 个字符', 'query');
    if ('${a['parentId'] ?? ''}'.isNotEmpty) {
      final c = await dbHttp('/comments/${a['parentId']}.json');
      if (c is! Map || '${c['post_id']}' != id || c['body'] is! String)
        throw DbFailure('引用评论已失效', 'content');
      text = '[quote]\n${c['body']}\n[/quote]\n\n$text';
    }
    if (text.length > 15000) throw DbFailure('包含引用后超过评论长度限制', 'query');
    final saved = await dbHttp(
      '/comments.json',
      method: 'POST',
      auth: true,
      data: {
        'comment': {'post_id': id, 'body': text, 'do_not_bump_post': true},
      },
    );
    final cid = saved is Map ? '${saved['id'] ?? ''}' : '';
    if (cid.isEmpty)
      return {'confirmed': false, 'message': '未取得评论 ID，请在原站核对，勿重复发送', 'messageKey':'rCommentIdMissingCheckTheOriginalSite1236'};
    try {
      final checked = await dbConfirmComment(cid, id, p);
      checked['confirmed'] =
          checked['confirmed'] == true && checked['body'] == text;
      return checked;
    } on DbFailure catch (e) {
      return {'confirmed': false, 'createdId': cid, 'message': e.message};
    }
  }
  if (op == 'readBlacklist' || op == 'saveBlacklist') {
    var p = await dbAccount();
    if (op == 'saveBlacklist') {
      dbMayWrite(p);
      final text = '${a['text'] ?? ''}'
          .split('\n')
          .map((v) => v.trim())
          .join('\n')
          .trim();
      dbCompileBlacklist(text);
      await dbHttp(
        '/users/${p['id']}.json',
        method: 'PATCH',
        auth: true,
        data: {
          'user': {'blacklisted_tags': text},
        },
      );
      p = await dbAccount();
      if (p['blacklisted_tags'] != text)
        return {'confirmed': false, 'message': '黑名单尚未独立确认', 'messageKey':'rBlacklistHasNotBeenIndependentlyVerified937'};
    }
    if (p['blacklisted_tags'] is! String)
      throw DbFailure('未能读取账号黑名单，未应用空规则', 'protocol');
    final text = p['blacklisted_tags'];
    return {
      'text': text,
      ...dbCompileBlacklist(text),
      'accountId': '${p['id']}',
      if (op == 'saveBlacklist') 'confirmed': true,
    };
  }
  return null;
}
