Map biliDescription() => {
  'performance': {'reusePlaybackDescription': true},
  'operations': [
    'browse',
    'search',
    'getWork',
    'comments',
    'commentReplies',
    'commentState',
    'commentExistence',
    'likeComment',
    'deleteComment',
    'sendComment',
    'confirmComment',
    'commentEmotes',
    'commentMentions',
    'videoDanmaku',
    'videoCommunitySegments',
    'videoSubtitles',
    'related',
    'pgcSeason',
    'seasonFollowInfo',
    'seasonFollow',
    'confirmSeasonFollow',
    'series',
    'likeInfo',
    'bookmarkInfo',
    'videoLikeInfo',
    'videoLike',
    'confirmVideoLike',
    'videoCoinInfo',
    'videoCoin',
    'confirmVideoCoin',
    'videoTripleInfo',
    'videoTriple',
    'confirmVideoTriple',
    'videoWatchLaterInfo',
    'videoWatchLater',
    'confirmVideoWatchLater',
    'videoFavoriteInfo',
    'videoFavorite',
    'confirmVideoFavorite',
    'bookmark',
    'resolveMedia',
    'mediaFormats',
    'prepareVideoSave',
    'creator',
    'creatorWorks',
    'creatorVideos',
    'resolveCreator',
    'beginAuth',
    'completeAuth',
    'accountInfo',
    'followingUsers',
    'creatorFollowing',
    'creatorFans',
    'followingGroups',
    'followingGroupMembers',
    'imageFavoriteItems',
    'videoFavoriteFolders',
    'videoFavoriteFolderItems',
    'followingGroupForm',
    'followingGroupInfo',
    'saveFollowingGroup',
    'confirmFollowingGroup',
    'followingGroupDeletionInfo',
    'deleteFollowingGroup',
    'confirmFollowingGroupDeletion',
    'setFollowingGroups',
    'confirmFollowingGroups',
    'specialFollowInfo',
    'setSpecialFollow',
    'confirmSpecialFollow',
    'followInfo',
    'follow',
    'like',
  ],
  'playback': {
    'containers': ['application/dash+xml', 'video/mp4'],
    'automaticMp4Fallback': true,
    'dashRedirectRecovery': true,
    'resolveOperation': 'resolveMedia',
    'formatsOperation': 'mediaFormats',
    'prepareSaveOperation': 'prepareVideoSave',
    'danmakuOperation': 'videoDanmaku',
    'communitySegmentsOperation': 'videoCommunitySegments',
    'subtitlesOperation': 'videoSubtitles',
    'detailPresentation': 'video',
    'commentTimeLinks': true,
  },
  'commentFeed': {
    'workIdPrefix': 'video:',
    'sourceUrlTemplate': 'https://www.bilibili.com/video/{id}/',
    'sorts': ['hot', 'latest'],
    'threads': true,
    'richMedia': true,
    'likeInteraction': 'commentLike',
    'deleteInteraction': 'commentDelete',
  },
  'commentEditor': {
    'workIdPrefix': 'video:', 'operation': 'sendComment',
    'confirmOperation': 'confirmComment', 'accountCredential': 'userId',
    'draftScope': 'account', 'maxLength': 1000, 'requireConfirmation': true,
    'emojiOperation': 'commentEmotes', 'mentionOperation': 'commentMentions',
    'imageUpload': {
      'origin': 'https://api.bilibili.com',
      'pageOrigin': 'https://www.bilibili.com',
      'path': '/x/dynamic/feed/draw/upload_bfs',
      'fileField': 'file_up', 'fields': {'category': 'daily', 'biz': 'new_dyn'},
      'limit': 9,
    },
  },
  'interactions': [
    {
      'id': 'commentLike', 'label': '点赞评论', 'labelKey': 'likeComment',
      'operation': 'likeComment', 'read': 'commentState', 'stateKey': 'isLiked',
      'countKey': 'likes', 'when': {'type': 'comment'},
    },
    {
      'id': 'commentDelete', 'label': '删除评论', 'labelKey': 'deleteComment',
      'operation': 'deleteComment', 'read': 'commentExistence', 'stateKey': 'present',
      'when': {'type': 'comment'},
    },
    {
      'id': 'bookmark',
      'label': '收藏图文',
      'labelKey': 'bookmark',
      'operation': 'bookmark',
      'read': 'bookmarkInfo',
      'stateKey': 'isBookmarked',
      'when': {'type': 'post'},
      'countKey': 'bookmarks',
      'accountCredential': 'userId',
      'icon': 'bookmark',
    },
    {
      'id': 'like',
      'label': '点赞',
      'labelKey': 'like',
      'operation': 'like',
      'read': 'likeInfo',
      'stateKey': 'isLiked',
      'when': {'type': 'post'},
      'countKey': 'likes',
      'accountCredential': 'userId',
      'placement': 'floating',
      'icon': 'heart',
    },
    {
      'id': 'follow',
      'label': '关注',
      'labelKey': 'follow',
      'scope': 'creator',
      'operation': 'follow',
      'read': 'followInfo',
      'stateKey': 'isFollowed',
      'accountCredential': 'userId',
    },
  ],
  'presentation': {
    'browse': {
      'layoutPreset': 'editorial_masonry',
      'layoutConfig': {
        'layout': 'masonry', 'columns': 2, 'columnsLandscape': 4,
        'cardStyle': 'standard', 'spacingDp': 8, 'tileRadius': 12,
        'showTitle': true, 'showCreator': true,
        'showSourceBadge': false, 'showTime': false,
        'showDurationBadge': true, 'aspectRatio': 1.7777777777777777,
      },
    },
    'work.information': {'blocks': [
      {
        'id': 'videoActions',
        'type': 'actions',
        'layout': 'iconBar',
        'dataKey': 'extensions.bilibili.videoActions',
      },
    ]},
    'work.card': {'blocks': [
      {'id': 'views', 'type': 'statistics', 'dataKey': 'stats.views',
        'label': '播放量', 'labelKey': 'cardViews', 'defaultVisible': true},
      {'id': 'replies', 'type': 'statistics', 'dataKey': 'stats.replies',
        'label': '评论数', 'labelKey': 'cardReplies', 'defaultVisible': false},
      {'id': 'published', 'type': 'date', 'dataKey': 'postedAt',
        'label': '发布时间', 'labelKey': 'cardPublished', 'defaultVisible': false},
      {'id': 'danmaku', 'type': 'statistics', 'dataKey': 'stats.danmaku',
        'label': '弹幕数', 'labelKey': 'cardDanmaku', 'defaultVisible': true},
      {'id': 'likes', 'type': 'statistics', 'dataKey': 'stats.likes',
        'label': '点赞数', 'labelKey': 'cardLikes'},
      {'id': 'bookmarks', 'type': 'statistics', 'dataKey': 'stats.bookmarks',
        'label': '收藏数', 'labelKey': 'cardBookmarks'},
    ]},
    // Account backups must still include follows when their tabs move.
    'account.backup': {'blocks': [
      {'id': 'favorites', 'type': 'list', 'operation': 'imageFavoriteItems'},
      {'id': 'videoFavorites', 'type': 'list', 'operation': 'videoFavoriteFolders'},
      {'id': 'followingUsers', 'type': 'list', 'operation': 'followingUsers'},
      {'id': 'followingGroups', 'type': 'list', 'operation': 'followingGroups'},
    ]},
    'chrome': {
      'headerStyle': 'largeCollapsible',
      'floatingNav': false,
      'searchBarStyle': 'pill',
      'browseTabsStyle': 'swipeableTabs',
    },
    'workDetail': {'preset': 'standard'},
    'actionPolicy': {
      'primaryOrder': [
        'interaction:like',
        'interaction:bookmark',
        'download',
        'host-import',
      ],
    },
  },
  'actions': [{
    'id': 'comments', 'page': true, 'placement': 'body',
    'workIdPrefix': 'video:', 'label': '查看评论', 'labelKey': 'viewVideoComments',
  }, biliVideoLikeAction(), biliVideoCoinAction(), biliVideoFavoriteAction(), biliVideoTripleAction(), biliVideoWatchLaterAction(), biliSeasonFollowAction(), {
    'id': 'createFollowingGroup', 'scope': 'collection', 'pageEntry': 'followingGroups',
    'operation': 'saveFollowingGroup', 'read': 'followingGroupInfo',
    'confirmOperation': 'confirmFollowingGroup', 'confirmedWrite': true,
    'confirmationParameters': ['name', '_readAccountId'],
    'accountCredential': 'userId', 'parameters': {'id': ''}, 'defaults': {'name': ''},
    'normalizers': {'name': 'trimLines'}, 'label': '创建分组', 'labelKey': 'createFollowingGroup',
    'fields': [{'key': 'name', 'label': '分组名称', 'labelKey': 'followingGroupName', 'required': true, 'maxLength': 16}],
  }, {
    'id': 'renameFollowingGroup', 'scope': 'collection',
    'operation': 'saveFollowingGroup', 'read': 'followingGroupInfo',
    'confirmOperation': 'confirmFollowingGroup', 'confirmedWrite': true,
    'confirmationParameters': ['name', '_readAccountId'], 'accountCredential': 'userId',
    'normalizers': {'name': 'trimLines'}, 'label': '改名', 'labelKey': 'renameFollowingGroup',
    'fields': [{'key': 'name', 'label': '分组名称', 'labelKey': 'followingGroupName', 'required': true, 'maxLength': 16}],
  }, {
    'id': 'deleteFollowingGroup', 'scope': 'collection',
    'operation': 'deleteFollowingGroup', 'read': 'followingGroupDeletionInfo',
    'parameters': {'delete': true},
    'confirmOperation': 'confirmFollowingGroupDeletion', 'confirmedWrite': true,
    'confirmationParameters': ['_readAccountId'], 'accountCredential': 'userId',
    'label': '删除分组', 'labelKey': 'deleteFollowingGroup',
    'fields': [{'key': 'deleteConfirmed', 'type': 'boolean', 'label': '确认删除分组', 'labelKey': 'deleteFollowingGroupRequired'}],
  }, {
    'id': 'specialFollow', 'scope': 'creator',
    'operation': 'setSpecialFollow', 'read': 'specialFollowInfo',
    'confirmOperation': 'confirmSpecialFollow', 'confirmedWrite': true,
    'confirmationParameters': ['value', '_readGroupIds', '_readIsSpecial', '_readAccountId'], 'accountCredential': 'userId',
    'label': '特别关注', 'labelKey': 'specialFollow',
    'fields': [{'key': 'value', 'type': 'boolean', 'label': '特别关注', 'labelKey': 'specialFollow'}],
  }, {
    'id': 'followingGroupMembership', 'scope': 'creator',
    'operation': 'setFollowingGroups', 'read': 'followingGroupForm',
    'confirmOperation': 'confirmFollowingGroups', 'confirmedWrite': true,
    'confirmationParameters': ['groupIds', '_readGroupIds', '_readIsSpecial', '_readAccountId'],
    'accountCredential': 'userId', 'label': '关注分组', 'labelKey': 'followingGroups',
    'fields': [{'key': 'groupIds', 'type': 'multiselect', 'label': '关注分组', 'labelKey': 'followingGroups'}],
  }],
  'entries': [
    {'id': 'recommendations', 'label': '推荐', 'labelKey': 'recommendations', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2, 'showDurationBadge': true}},
    {'id': 'popular', 'label': '热门', 'labelKey': 'popular', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2, 'showDurationBadge': true}},
    {'id': 'partition', 'label': '分区', 'labelKey': 'partition', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2, 'showDurationBadge': true}},
    {'id': 'bangumi', 'label': '番剧', 'labelKey': 'bangumi', 'layoutPreset': 'editorial_masonry', 'layoutConfig': {'columns': 2, 'showDurationBadge': true}},
    {'id': 'own', 'label': '我的图文', 'labelKey': 'own', 'template': 'post', 'layoutPreset': 'feed_post'},
    {
      'id': 'videoFavorites',
      'label': '视频收藏夹',
      'labelKey': 'videoFavorites',
      'operation': 'videoFavoriteFolders',
    },
    {
      'id': 'favorites',
      'label': 'B站图文收藏',
      'labelKey': 'favorites',
      'template': 'post',
      'layoutPreset': 'feed_post',
    },
    {
      'id': 'watchLater',
      'label': '稍后再看',
      'labelKey': 'watchLater',
      'pageUrl': 'https://www.bilibili.com/list/watchlater',
    },
    {
      'id': 'bangumiFollow',
      'label': '我的追番',
      'labelKey': 'bangumiFollow',
    },
    {
      'id': 'siteHistory',
      'label': 'B站原站历史',
      'labelKey': 'siteHistory',
      'pageUrl': 'https://www.bilibili.com/account/history',
    },
    {
      'id': 'following',
      'label': '关注动态',
      'labelKey': 'followingDynamics',
      'template': 'post',
      'layoutPreset': 'feed_post',
      'pageUrl': 'https://t.bilibili.com/',
    },
    {
      'id': 'followingUsers',
      'label': '关注列表',
      'labelKey': 'followingUsers',
      'operation': 'followingUsers',
    },
    {
      'id': 'followingGroups',
      'label': '关注分组',
      'labelKey': 'followingGroups',
      'operation': 'followingGroups',
    },
  ],
  'navigation': {
    'startDestination': 'recommendations',
    'destinations': [
      {
        'id': 'recommendations',
        'section': 'browse',
        'scope': 'remote',
        'label': '推荐',
        'labelKey': 'recommendations',
        'icon': 'home',
        'entries': ['recommendations'],
      },
      {
        'id': 'popular',
        'section': 'browse',
        'scope': 'remote',
        'label': '热门',
        'labelKey': 'popular',
        'icon': 'explore',
        'entries': ['popular'],
      },
      {
        'id': 'partition',
        'section': 'browse',
        'scope': 'remote',
        'label': '分区',
        'labelKey': 'partition',
        'icon': 'gallery',
        'entries': ['partition'],
      },
      {
        'id': 'bangumi',
        'section': 'browse',
        'scope': 'remote',
        'label': '番剧',
        'labelKey': 'bangumi',
        'icon': 'gallery',
        'entries': ['bangumi'],
      },
      {
        'id': 'videoFavorites',
        'section': 'personal',
        'label': '视频收藏夹',
        'labelKey': 'videoFavorites',
        'icon': 'bookmark',
        'entries': ['videoFavorites'],
      },
      {
        'id': 'own',
        'section': 'personal',
        'label': '我的图文',
        'labelKey': 'own',
        'icon': 'gallery',
        'entries': ['own'],
      },
      {
        'id': 'favorites',
        'section': 'personal',
        'label': 'B站图文收藏',
        'labelKey': 'favorites',
        'icon': 'bookmark',
        'entries': ['favorites'],
      },
      {
        'id': 'watchLater',
        'section': 'personal',
        'label': '稍后再看',
        'labelKey': 'watchLater',
        'icon': 'bookmark',
        'entries': ['watchLater'],
      },
      {
        'id': 'bangumiFollow',
        'section': 'personal',
        'label': '我的追番',
        'labelKey': 'bangumiFollow',
        'icon': 'bookmark',
        'entries': ['bangumiFollow'],
      },
      {
        'id': 'history',
        'section': 'local',
        'scope': 'local',
        'kind': 'history',
        'label': '本机图文历史',
        'labelKey': 'localHistory',
        'icon': 'history',
      },
      {
        'id': 'siteHistory',
        'section': 'personal',
        'label': 'B站原站历史',
        'labelKey': 'siteHistory',
        'icon': 'history',
        'entries': ['siteHistory'],
      },
      {
        'id': 'following',
        'section': 'activity',
        'label': '关注动态',
        'labelKey': 'followingDynamics',
        'icon': 'following',
        'entries': ['following'],
      },
      {
        'id': 'followingUsers',
        'section': 'activity',
        'label': '关注列表',
        'labelKey': 'followingUsers',
        'icon': 'creators',
        'entries': ['followingUsers', 'followingGroups'],
      },
      {
        'id': 'settings',
        'label': '设置',
        'labelKey': 'settings',
        'kind': 'settings',
        'icon': 'settings',
      },
    ],
  },
  'auth': {
    'kind': 'webview',
    'label': '登录 Bilibili',
    'labelKey': 'signIn',
    'requiredFields': ['authToken', 'csrfToken', 'userId'],
    'credentialKeys': ['authToken', 'csrfToken', 'userId', 'accountName'],
    'identityOperation': 'accountInfo',
    'identityCredential': 'userId',
    'methods': [
      {
        'id': 'qrcode',
        'label': '扫码登录',
        'labelKey': 'qrLogin',
        'icon': 'qrcode',
      },
      {
        'id': 'web',
        'label': '网页登录（短信/密码）',
        'labelKey': 'webLogin',
        'icon': 'web',
      },
      {
        'id': 'cookie',
        'label': 'Cookie 登录',
        'labelKey': 'cookieLogin',
        'icon': 'key',
      },
    ],
  },
  'search': {
    'scope': '搜索作者、视频、番剧和影视，支持 UID、BV、ep/ss 及原站链接；全站图文关键词请前往原站。',
    'scopeKey': 'searchScope',
    'targets': [
      {
        'id': 'works', 'label': '视频、番剧与影视', 'labelKey': 'videoSearchWorks',
        'parameters': {'resultType': 'works'},
      },
      {
        'id': 'creators',
        'label': '作者',
        'labelKey': 'authors',
        'resultType': 'creators',
        'parameters': {'resultType': 'creators'},
      },
    ],
    'urlQueries': [
      for (final prefix in ['/video/', '/bangumi/play/'])
        {'object': 'works', 'hosts': ['www.bilibili.com', 'bilibili.com'], 'pathPrefix': prefix},
    ],
    'inputs': [
      {'type': 'creator', 'kind': 'numeric'},
      {
        'type': 'creator',
        'kind': 'url',
        'hosts': ['space.bilibili.com'],
        'numericPathSegment': 0,
      },
      {
        'type': 'creator',
        'kind': 'url',
        'hosts': ['m.bilibili.com'],
        'pathMarker': 'space',
      },
      {
        'type': 'work',
        'kind': 'url',
        'hosts': ['www.bilibili.com'],
        'pathMarker': 'opus',
      },
      {
        'type': 'work',
        'kind': 'url',
        'hosts': ['t.bilibili.com'],
        'numericPathSegment': 0,
      },
    ],
  },
  'creatorIntegration': {
    'inputs': [
      {'type': 'creator', 'kind': 'numeric'},
      {
        'type': 'creator',
        'kind': 'url',
        'hosts': ['space.bilibili.com'],
        'numericPathSegment': 0,
      },
      {
        'type': 'creator',
        'kind': 'url',
        'hosts': ['m.bilibili.com'],
        'pathMarker': 'space',
      },
    ],
    'streams': [
      {
        'id': 'images',
        'label': '关注图文',
        'labelKey': 'following',
        'operation': 'creatorWorks',
        'backgroundCheck':true,'timestampKind': 'unknown',
      },
      {
        'id': 'videos', 'label': '视频', 'labelKey': 'searchVideo',
        'operation': 'creatorVideos', 'backgroundCheck':true,'timestampKind': 'published',
        'mixedDefaultEnabled': false,
      },
    ],
  },
  'browseSpecs': [
    {
      'entry': 'popular',
      'filters': [
        {
          'key': 'popularKind',
          'label': '热门榜单',
          'labelKey': 'popularKind',
          'type': 'select',
          'placement': 'inline',
          'default': 'all',
          'options': [
            {'value': 'all', 'label': '综合热门', 'labelKey': 'popularAll'},
            {'value': 'weekly', 'label': '每周必看', 'labelKey': 'popularWeekly'},
            {'value': 'precious', 'label': '入站必刷', 'labelKey': 'popularPrecious'},
            {'value': 'ranking', 'label': '全站排行', 'labelKey': 'popularRanking'},
          ],
        },
      ],
    },
    {
      'entry': 'partition',
      'filters': [
        {
          'key': 'rid',
          'label': '分区排行',
          'labelKey': 'partitionCategory',
          'type': 'select',
          'placement': 'inline',
          'default': '0',
          'options': [
            for (final category in biliPartitionOptions)
              {
                'value': category['value'],
                'label': category['label'],
                'labelKey': category['labelKey'],
              },
          ],
        },
      ],
    },
    {
      'entry': 'bangumi',
      'filters': [
        {
          'key': 'seasonType',
          'label': '番剧分类',
          'labelKey': 'bangumiType',
          'type': 'select',
          'placement': 'inline',
          'default': '1',
          'options': [
            {'value': '1', 'label': '番剧', 'labelKey': 'bangumiAnime'},
            {'value': '4', 'label': '国创', 'labelKey': 'bangumiGuochuang'},
            {'value': '2', 'label': '电影', 'labelKey': 'bangumiMovie'},
            {'value': '3', 'label': '纪录片', 'labelKey': 'bangumiDoc'},
            {'value': '5', 'label': '电视剧', 'labelKey': 'bangumiTv'},
          ],
        },
      ],
    },
    {
      'entry': 'bangumiFollow',
      'filters': [
        {
          'key': 'followType',
          'label': '追番类型',
          'labelKey': 'bangumiFollowType',
          'type': 'select',
          'placement': 'inline',
          'default': '1',
          'options': [
            {'value': '1', 'label': '追番', 'labelKey': 'bangumiFollowAnime'},
            {'value': '2', 'label': '追剧', 'labelKey': 'bangumiFollowCinema'},
          ],
        },
      ],
    },
    {
      'operation': 'search',
      'sorts': [
        {'value': 'totalrank', 'label': '综合排序', 'labelKey': 'orderTotalRank', 'when': {'resultType': 'works', 'mediaType': 'video'}},
        {'value': 'click', 'label': '最多播放', 'labelKey': 'orderClick', 'when': {'resultType': 'works', 'mediaType': 'video'}},
        {'value': 'pubdate', 'label': '最新发布', 'labelKey': 'orderPubdate', 'when': {'resultType': 'works', 'mediaType': 'video'}},
        {'value': 'dm', 'label': '最多弹幕', 'labelKey': 'orderDanmaku', 'when': {'resultType': 'works', 'mediaType': 'video'}},
        {'value': 'stow', 'label': '最多收藏', 'labelKey': 'orderStow', 'when': {'resultType': 'works', 'mediaType': 'video'}},
      ],
      'filters': [
        {
          'key': 'mediaType', 'label': '内容类型', 'labelKey': 'searchMediaType',
          'type': 'select', 'default': 'video', 'when': {'resultType': 'works'},
          'options': [
            {'value': 'video', 'label': '视频', 'labelKey': 'searchVideo'},
            {'value': 'media_bangumi', 'label': '番剧', 'labelKey': 'searchBangumi'},
            {'value': 'media_ft', 'label': '影视', 'labelKey': 'searchFilm'},
          ],
        },
        {
          'key': 'searchDuration', 'label': '视频时长', 'labelKey': 'searchDuration',
          'type': 'select', 'default': '0',
          'when': {'resultType': 'works', 'mediaType': 'video'},
          'options': [
            {'value': '0', 'label': '全部时长', 'labelKey': 'durationAll'},
            {'value': '1', 'label': '10分钟以下', 'labelKey': 'durationUnder10'},
            {'value': '2', 'label': '10–30分钟', 'labelKey': 'duration10To30'},
            {'value': '3', 'label': '30–60分钟', 'labelKey': 'duration30To60'},
            {'value': '4', 'label': '60分钟以上', 'labelKey': 'durationOver60'},
          ],
        },
      ],
    },
    {
      'operation': 'followingUsers',
      'refreshOn': ['follow'],
    },
    {
      'operation': 'followingGroups',
      'refreshOn': ['setFollowingGroups', 'setSpecialFollow', 'saveFollowingGroup', 'deleteFollowingGroup', 'follow'],
    },
    {
      'operation': 'followingGroupMembers',
      'refreshOn': ['setFollowingGroups', 'setSpecialFollow', 'saveFollowingGroup', 'deleteFollowingGroup', 'follow'],
    },
    {
      'entry': 'favorites',
      'emptyPageLimit': 3,
      'refreshOn': ['bookmark'],
    },
    {
      'entry': 'following',
      'emptyPageLimit': 3,
      'refreshOn': ['follow'],
      'filters': [
        {
          'key': 'dynamicType', 'label': '内容类型', 'labelKey': 'searchMediaType',
          'type': 'select', 'placement': 'inline', 'default': 'all',
          'options': [
            {'value': 'all', 'label': '全部', 'labelKey': 'dynamicAll'},
            {'value': 'images', 'label': '图文', 'labelKey': 'dynamicImages'},
            {'value': 'video', 'label': '视频', 'labelKey': 'searchVideo'},
          ],
        },
        {
          'key': 'hostMid',
          'label': '按作者筛选',
          'labelKey': 'filterCreator',
          'type': 'text',
          'hidden': true,
        },
        {
          'key': 'hideReposts',
          'label': '隐藏转发',
          'labelKey': 'hideReposts',
          'type': 'boolean',
          'scope': 'loaded',
          'dataKey': 'isOriginal',
        },
      ],
    },
  ],
  'mediaQualities': ['thumbnail', 'medium', 'large', 'original'],
  'settings': [
    {
      'key': 'hideAdCards',
      'group': 'content',
      'type': 'boolean',
      'default': true,
      'label': '过滤推荐流推广与广告卡片',
      'labelKey': 'settingHideAdCards',
      'hint': '隐藏推荐流中的商业推广与非视频卡片',
      'hintKey': 'settingHideAdCardsHint',
    },
    {
      'key': 'rcmdMinDuration',
      'group': 'content',
      'type': 'slider',
      'integer': true,
      'min': 0,
      'max': 600,
      'step': 30,
      'default': 0,
      'unit': 's',
      'label': '推荐流最小时长（秒）',
      'labelKey': 'settingRcmdMinDuration',
      'hint': '过滤低于此时长的短视频（0 表示不限）',
      'hintKey': 'settingRcmdMinDurationHint',
    },
    {
      'key': 'rcmdMinViews',
      'group': 'content',
      'type': 'select',
      'default': '0',
      'label': '推荐流最低播放量',
      'labelKey': 'settingRcmdMinViews',
      'options': [
        {'value': '0', 'label': '不限', 'labelKey': 'settingRcmdMinViewsAny'},
        {'value': '1000', 'label': '至少 1,000 播放', 'labelKey': 'settingRcmdMinViews1k'},
        {'value': '10000', 'label': '至少 1 万播放', 'labelKey': 'settingRcmdMinViews10k'},
        {'value': '100000', 'label': '至少 10 万播放', 'labelKey': 'settingRcmdMinViews100k'},
      ],
    },
    {
      'key': 'rcmdBlockedKeywords',
      'group': 'content',
      'type': 'tags',
      'default': [],
      'label': '推荐与热门标题屏蔽词',
      'labelKey': 'settingRcmdBlockedKeywords',
      'hint': '标题命中任意屏蔽词的视频将从推荐与热门流隐藏',
      'hintKey': 'settingRcmdBlockedKeywordsHint',
    },
    {
      'key': 'defaultCoinCount',
      'group': 'content',
      'type': 'select',
      'default': '2',
      'label': '默认投币数量',
      'labelKey': 'settingDefaultCoinCount',
      'options': [
        {'value': '1', 'label': '投 1 个硬币', 'labelKey': 'coinOne'},
        {'value': '2', 'label': '投 2 个硬币', 'labelKey': 'coinTwo'},
      ],
    },
    {
      'key': 'defaultCoinLike',
      'group': 'content',
      'type': 'boolean',
      'default': true,
      'label': '投币时默认同时点赞',
      'labelKey': 'settingDefaultCoinLike',
    },
    {
      'key': 'defaultDynamicFilter',
      'group': 'content',
      'type': 'select',
      'default': 'all',
      'label': '关注动态默认筛选',
      'labelKey': 'settingDefaultDynamicFilter',
      'options': [
        {'value': 'all', 'label': '全部', 'labelKey': 'dynamicAll'},
        {'value': 'images', 'label': '图文', 'labelKey': 'dynamicImages'},
      ],
    },
    {
      'key': 'defaultCommentSort',
      'group': 'content',
      'type': 'select',
      'default': 'hot',
      'label': '评论区默认排序',
      'labelKey': 'settingDefaultCommentSort',
      'options': [
        {'value': 'hot', 'label': '按热度', 'labelKey': 'commentSortHot'},
        {'value': 'latest', 'label': '按最新', 'labelKey': 'commentSortLatest'},
      ],
    },
    {
      'key': 'enableCommunitySegments',
      'group': 'content',
      'type': 'boolean',
      'default': false,
      'label': '启用社区空降段落（bsbsb.top）',
      'labelKey': 'settingEnableCommunitySegments',
      'hint': '默认关闭。开启后仅向第三方社区服务 bsbsb.top 发送视频 BV 号 SHA-256 前 4 位哈希桶，不发送 Cookie 或完整视频编号。',
      'hintKey': 'settingEnableCommunitySegmentsHint',
    },
  ],
  'notice': '搜索作者、视频、番剧和影视，支持 UID、BV、ep/ss 及原站链接；全站图文关键词请前往原站。',
  'noticeKey': 'searchScope',
};
Map biliLiveDescription(bool loggedIn) {
  final definition = biliDescription();
  return {
    ...definition,
    'commentEditor': {
      ...biliMap(definition['commentEditor']),
      'enabled': loggedIn,
    },
    'auth': {
      ...biliMap(definition['auth']),
      'statusLabel': pluginTextFallback(loggedIn ? 'signedIn' : 'signedOut'),
      'statusLabelKey': loggedIn ? 'signedIn' : 'signedOut',
    },
    'interactions': [
      for (final interaction in biliList(definition['interactions']))
        {
          ...biliMap(interaction),
          'enabled': loggedIn,
          if (!loggedIn)
            'disabledReason': pluginTextFallback('loginRequired'),
          if (!loggedIn) 'disabledReasonKey': 'loginRequired',
        },
    ],
  };
}

Future<dynamic> sourcePlugin(Map request) async {
  final operation = request['operation'];
  if (operation == 'describe' && request['validateOnly'] == true)
    return biliDescription();
  if (operation == 'beginAuth') {
    final method = biliString(biliMap(request['parameters'])['method']);
    if (method == 'qrcode') return await biliBeginQrAuth();
    if (method == 'cookie')
      return {
        'kind': 'form',
        'label': 'Cookie 登录',
        'labelKey': 'cookieLogin',
        'fields': [
          {
            'key': 'cookie',
            'label': 'Bilibili Cookie',
            'labelKey': 'cookieField',
            'secret': true,
          },
        ],
      };
    if (method.isNotEmpty && method != 'web')
      return biliError('queryError', 'query');
    return {
      'kind': 'webview',
      'url': 'https://passport.bilibili.com/login',
      'label': '登录 Bilibili',
      'labelKey': 'signIn',
      'captureCookies': true,
      'autoComplete': true,
      'skipNavigationOrigins': ['https://passport.biligame.com'],
      'cookieDomain': 'https://www.bilibili.com',
      'requiredCookies': ['SESSDATA', 'bili_jct'],
    };
  }
  if (operation == 'completeAuth') {
    final p = biliMap(request['parameters']);
    if (p['method'] == 'qrcode') return await biliCompleteQrAuth(p);
    if (p['cookie'] != null) return await biliCompleteCookieAuth(p);
    return await biliCompleteAuth(p);
  }
  if (['videoLike', 'videoCoin', 'videoTriple', 'seasonFollow', 'videoWatchLater', 'videoFavorite'].contains(operation)) {
    final session = await biliSession(prewriteRead: true);
    if (biliFailed(session)) return biliReadRejected(session);
    if (operation == 'seasonFollow')
      return await biliSeasonFollow(biliMap(request['parameters']), session);
    if (operation == 'videoWatchLater')
      return await biliVideoWatchLater(biliMap(request['parameters']), session);
    if (operation == 'videoFavorite')
      return await biliVideoFavorite(biliMap(request['parameters']), session);
    if (operation == 'videoCoin')
      return await biliVideoCoin(biliMap(request['parameters']), session);
    if (operation == 'videoTriple')
      return await biliVideoTriple(biliMap(request['parameters']), session);
    return await biliVideoLike(biliMap(request['parameters']), session);
  }
  if (['sendComment', 'likeComment', 'deleteComment'].contains(operation)) {
    final session = await biliRelationshipWriteSession();
    if (biliFailed(session)) return session;
    final p = biliMap(request['parameters']);
    return operation == 'sendComment'
        ? await biliSendVideoComment(p, session)
        : await biliCommentReaction(biliString(operation), p, session);
  }
  if (['setSpecialFollow', 'setFollowingGroups', 'saveFollowingGroup', 'deleteFollowingGroup'].contains(operation)) {
    final session = await biliRelationshipWriteSession();
    if (biliFailed(session)) return session;
    if (operation == 'saveFollowingGroup')
      return await biliSaveFollowingGroup(biliMap(request['parameters']), session);
    if (operation == 'deleteFollowingGroup')
      return await biliDeleteFollowingGroup(biliString(operation), biliMap(request['parameters']), session);
    return operation == 'setSpecialFollow'
        ? await biliSpecialFollow(biliString(operation), biliMap(request['parameters']), session)
        : await biliSetFollowingGroups(biliString(operation), biliMap(request['parameters']), session);
  }
  if (operation == 'videoCommunitySegments' &&
      biliMap(request['config'])['enableCommunitySegments'] != true) {
    return {
      'assetId': biliString(biliMap(request['parameters'])['assetId']),
      'segments': [],
    };
  }
  final session = await biliSession();
  if (biliFailed(session)) return session;
  session['_config'] = biliMap(request['config']);
  session['_domainSlots'] = biliMap(request['domainSlots']);
  _biliActiveMediaMirrors = [
    for (final host in biliList(biliMap(request['domainSlots'])['mediaMirrors']))
      if (host is String && host.trim().isNotEmpty) host.trim().toLowerCase(),
  ];
  final tracePlayback = operation == 'mediaFormats' &&
      request['_hostPlaybackTiming'] == true;
  if (tracePlayback) session['_wbiNavTiming'] = <String, dynamic>{};
  final loggedIn = biliString(biliMap(session['cookies'])['SESSDATA'])
      .isNotEmpty;
  final loadedDetail = operation == 'mediaFormats' &&
      request['_hostPlaybackDetail'] is Map
    ? biliMap(request['_hostPlaybackDetail']) : null;
  final reuseIdentity = loggedIn && loadedDetail != null &&
      request['_hostSkipPlaybackWbiReuse'] != true &&
      await biliClaimPlaybackIdentity(biliMap(request['parameters']), loadedDetail, session);
  if (loggedIn && !reuseIdentity) {
    final account = await biliAccount(session);
    if (biliFailed(account)) return account;
    if (operation == 'getWork' && request['_hostPreparePlaybackIdentity'] == true)
      session['_playbackIdentityCheckedAt'] = DateTime.now().millisecondsSinceEpoch;
  }
  if (operation == 'accountInfo') return await biliAccount(session);
  if (operation == 'seasonFollowInfo')
    return await biliSeasonFollowInfo(biliMap(request['parameters']), session);
  if (operation == 'confirmSeasonFollow')
    return await biliSeasonFollow(biliMap(request['parameters']), session, confirmOnly: true);
  if (operation == 'videoLikeInfo')
    return await biliVideoLikeInfo(biliMap(request['parameters']), session);
  if (operation == 'videoCoinInfo')
    return await biliVideoCoinInfo(biliMap(request['parameters']), session);
  if (operation == 'videoTripleInfo')
    return await biliVideoTripleInfo(biliMap(request['parameters']), session);
  if (operation == 'videoWatchLaterInfo')
    return await biliVideoWatchLaterInfo(biliMap(request['parameters']), session);
  if (operation == 'videoFavoriteInfo')
    return await biliVideoFavoriteInfo(biliMap(request['parameters']), session);
  if (operation == 'confirmVideoFavorite')
    return await biliVideoFavorite(biliMap(request['parameters']), session, confirmOnly: true);
  if (operation == 'confirmVideoWatchLater')
    return await biliVideoWatchLater(biliMap(request['parameters']), session, confirmOnly: true);
  if (operation == 'confirmVideoCoin')
    return await biliVideoCoin(biliMap(request['parameters']), session, confirmOnly: true);
  if (operation == 'confirmVideoTriple')
    return await biliVideoTriple(biliMap(request['parameters']), session, confirmOnly: true);
  if (operation == 'confirmVideoLike')
    return await biliVideoLike(biliMap(request['parameters']), session, confirmOnly: true);
  if (operation == 'likeInfo' || operation == 'bookmarkInfo') {
    final account = await biliAccount(session);
    if (biliFailed(account)) return account;
    final work = await biliGetWork(
      biliString(biliMap(request['parameters'])['id']),
      session,
    );
    return biliFailed(work)
        ? work
        : {
            if (work['isLiked'] is bool) 'isLiked': work['isLiked'],
            if (work['isBookmarked'] is bool)
              'isBookmarked': work['isBookmarked'],
            'stats': work['stats'],
          };
  }
  if (operation == 'followingUsers')
    return await biliFollowingUsers(biliMap(request['parameters']), session);
  if (operation == 'followingGroups')
    return await biliFollowingGroups(session);
  if (operation == 'imageFavoriteItems')
    return await biliBackupImageFavorites(biliMap(request['parameters']), session);
  if (operation == 'videoFavoriteFolders')
    return await biliBackupVideoFolders(session);
  if (operation == 'videoFavoriteFolderItems')
    return await biliBackupVideoFolderItems(biliMap(request['parameters']), session);
  if (operation == 'followingGroupForm')
    return await biliFollowingGroupForm(biliMap(request['parameters']), session);
  if (operation == 'followingGroupInfo')
    return await biliFollowingGroupInfo(biliMap(request['parameters']), session);
  if (operation == 'confirmFollowingGroup')
    return await biliConfirmFollowingGroup(biliMap(request['parameters']), session);
  if (operation == 'followingGroupDeletionInfo')
    return await biliFollowingGroupDeletionInfo(biliMap(request['parameters']), session);
  if (operation == 'confirmFollowingGroupDeletion')
    return await biliDeleteFollowingGroup(biliString(operation), biliMap(request['parameters']), session);
  if (operation == 'confirmFollowingGroups')
    return await biliSetFollowingGroups(biliString(operation), biliMap(request['parameters']), session);
  if (operation == 'followingGroupMembers')
    return await biliFollowingGroupMembers(biliMap(request['parameters']), session);
  if (['specialFollowInfo', 'setSpecialFollow', 'confirmSpecialFollow'].contains(operation))
    return await biliSpecialFollow(biliString(operation), biliMap(request['parameters']), session);
  if (operation == 'creatorFollowing')
    return await biliPublicRelations(biliMap(request['parameters']), session);
  if (operation == 'creatorFans')
    return await biliPublicRelations(
      biliMap(request['parameters']),
      session,
      fans: true,
    );
  if (operation == 'followInfo')
    return await biliFollowInfo(
      biliString(biliMap(request['parameters'])['id']),
      session,
    );
  if (operation == 'like' || operation == 'follow' || operation == 'bookmark')
    return await biliMutation(
      biliString(operation),
      biliMap(request['parameters']),
      session,
    );
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'recommendations')
    return await biliRecommendations(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'popular')
    return await biliPopularFeed(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'partition')
    return await biliPartitionFeed(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'bangumi')
    return await biliBangumiIndex(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'bangumiFollow')
    return await biliBangumiFollow(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      (biliMap(request['parameters'])['entry'] ?? 'following') == 'following')
    return await biliFollowing(biliMap(request['parameters']), session);
  if (operation == 'browse' && biliMap(request['parameters'])['entry'] == 'own')
    return await biliOwnWorks(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'favorites')
    return await biliFavorites(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'watchLater')
    return await biliWatchLaterFeed(biliMap(request['parameters']), session);
  if (operation == 'browse' &&
      biliMap(request['parameters'])['entry'] == 'siteHistory')
    return await biliSiteHistory(biliMap(request['parameters']), session);
  if (operation == 'describe') return biliLiveDescription(loggedIn);
  if (operation == 'creatorWorks')
    return await biliAuthorWorks(biliMap(request['parameters']), session);
  if (operation == 'creatorVideos')
    return await biliAuthorVideos(biliMap(request['parameters']), session);
  if (operation == 'search')
    return await biliSearch(biliMap(request['parameters']), session);
  if (operation == 'creator' || operation == 'resolveCreator') {
    final p = biliMap(request['parameters']);
    final creator = await biliCreatorInfo(
      biliString(p['url'] ?? p['input'] ?? p['id'] ?? p['query']),
      session,
    );
    if (biliFailed(creator)) return creator;
    return operation == 'resolveCreator' ? {'creator': creator} : creator;
  }
  if (operation == 'pgcSeason')
    return await biliSeasonPage(biliMap(request['parameters']), session);
  if (operation == 'series')
    return await biliUgcCollection(biliMap(request['parameters']), session);
  if (operation == 'getWork') {
    final parameters = biliMap(request['parameters']);
    final work = await biliWorkWithRoutePlayback(
      biliString(parameters['id']),
      parameters['includePlaybackDescription'] == true
        ? biliString(parameters['initialPlaybackAssetId']) : '',
      session,
    );
    if (biliFailed(work)) return work;
    if (session['_playbackIdentityCheckedAt'] != null)
      await biliRememberPlaybackIdentity(work, session);
    // The same guarded session supplied both the work and its live UI state.
    if (parameters['includePlaybackDescription'] == true)
      work['_playbackDescription'] = biliLiveDescription(loggedIn);
    return work;
  }
  if (operation == 'related')
    return await biliRelatedVideos(biliMap(request['parameters']), session);
  if (operation == 'videoCommunitySegments')
    return await biliVideoCommunitySegments(biliMap(request['parameters']), session);
  if (operation == 'comments')
    return await biliVideoComments(biliMap(request['parameters']), session);
  if (operation == 'commentReplies')
    return await biliVideoComments(biliMap(request['parameters']), session, nested: true);
  if (operation == 'commentEmotes')
    return await biliCommentEmotes(session);
  if (operation == 'commentMentions')
    return await biliCommentMentions(biliMap(request['parameters']), session);
  if (operation == 'commentState' || operation == 'commentExistence')
    return await biliCommentState(biliString(operation), biliMap(request['parameters']), session);
  if (operation == 'confirmComment') {
    final p = biliMap(request['parameters']);
    final id = biliString(p['createdId']), parent = biliString(p['parentId']);
    if (!biliId(id) || parent.isNotEmpty && !biliId(parent))
      return biliError('queryError', 'query');
    final subject = await biliCommentSubject(p['id'], session);
    if (biliFailed(subject)) return subject;
    final root = biliString(p['rootId']);
    return await biliConfirmVideoComment(
      subject, id, parent, biliId(root) ? root : parent, session,
    );
  }
  if (operation == 'videoDanmaku')
    return await biliVideoDanmaku(biliMap(request['parameters']), session);
  if (operation == 'videoSubtitles')
    return await biliVideoSubtitles(biliMap(request['parameters']), session);
  if (operation == 'resolveMedia')
    return await biliResolveMedia(biliMap(request['parameters']), session);
  if (operation == 'mediaFormats')
    return await biliMediaFormats(biliMap(request['parameters']), session,
      loadedDetail: loadedDetail,
      trace: tracePlayback,
      reuseSigningKey: request['_hostSkipPlaybackWbiReuse'] != true,
      preferDirectVideo: !tracePlayback || request['_hostKeepOriginalDashCdnOrder'] != true);
  if (operation == 'prepareVideoSave')
    return await biliResolveDash(biliMap(request['parameters']), session, forSaving: true);
  return biliError('unsupported', 'unsupported');
}
