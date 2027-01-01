Map weDescription() => {
  'presentation': {
    'browse': {
      'layoutPreset': 'editorial_masonry',
      'layoutConfig': {
        'layout': 'masonry', 'columns': 2, 'columnsLandscape': 4,
        'cardStyle': 'standard', 'spacingDp': 6, 'tileRadius': 10,
        'showTitle': true, 'showCreator': false,
        'showSourceBadge': false, 'showTime': false,
      },
    },
  },
  'operations': [
    'browse',
    'search',
    'getWork',
    'resolveMedia',
    'downloadWorkshop',
    'deleteLocal',
    'beginAuth',
    'completeAuth',
    'accountInfo',
    'signOut',
  ],
  'playback': {
    'containers': ['video/mp4', 'video/webm', 'video/x-matroska'],
    'resolveOperation': 'resolveMedia',
    'detailPresentation': 'video',
  },
  'navigation': {
    'sections': [
      {'id': 'browse', 'label': '发现', 'labelKey': 'title', 'icon': 'explore'},
      {'id': 'local', 'label': '本地', 'labelKey': 'localHistory', 'icon': 'history'},
    ],
    'destinations': [
      {
        'id': 'all',
        'section': 'browse',
        'scope': 'remote',
        'label': '全部',
        'labelKey': 'browseAll',
        'icon': 'explore',
        'entries': ['all'],
      },
      {
        'id': 'video',
        'section': 'browse',
        'scope': 'remote',
        'label': '视频',
        'labelKey': 'browseVideo',
        'icon': 'gallery',
        'entries': ['video'],
      },
      {
        'id': 'web',
        'section': 'browse',
        'scope': 'remote',
        'label': '网页',
        'labelKey': 'browseWeb',
        'icon': 'explore',
        'entries': ['web'],
      },
      {
        'id': 'scene',
        'section': 'browse',
        'scope': 'remote',
        'label': '场景',
        'labelKey': 'browseScene',
        'icon': 'gallery',
        'entries': ['scene'],
      },
      {
        'id': 'history',
        'section': 'local',
        'scope': 'local',
        'kind': 'history',
        'label': '本地历史',
        'labelKey': 'localHistory',
        'icon': 'history',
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
    'kind': 'qr',
    'label': '登录 Steam',
    'labelKey': 'signIn',
    'requiredFields': ['username', 'refreshToken'],
    'credentialKeys': ['username', 'refreshToken', 'accountName', 'userId'],
    'identityOperation': 'accountInfo',
    'identityCredential': 'userId',
    'methods': [
      {
        'id': 'qr',
        'label': 'Steam 扫码登录',
        'labelKey': 'qrLogin',
        'icon': 'qrcode',
      },
      {
        'id': 'password',
        'label': '账号密码登录',
        'labelKey': 'passwordLogin',
        'icon': 'key',
      },
    ],
  },
  'search': {
    'scope': '浏览、搜索并下载 Wallpaper Engine 创意工坊（AppID 431960）作品；下载需登录已合法拥有该应用的 Steam 账号。',
    'scopeKey': 'searchScope',
    'targets': [
      {
        'id': 'works',
        'label': '工坊作品',
        'labelKey': 'searchWorks',
        'parameters': {'resultType': 'works'},
      },
    ],
  },
  'settings': [
    {
      'key': 'defaultSort',
      'group': 'search',
      'type': 'select',
      'default': 'trend',
      'label': '排序',
      'labelKey': 'sort',
      'options': [
        {'value': 'trend', 'label': '热门趋势', 'labelKey': 'sortTrend'},
        {'value': 'toprated', 'label': '最高评分', 'labelKey': 'sortTopRated'},
        {'value': 'mostrecent', 'label': '最新发布', 'labelKey': 'sortMostRecent'},
        {'value': 'mostupvotes', 'label': '最多点赞', 'labelKey': 'sortMostUpvotes'},
        {'value': 'totaluniquesubscribers', 'label': '最多订阅', 'labelKey': 'sortSubscribers'},
      ],
    },
    {
      'key': 'mobileOnly',
      'group': 'search',
      'type': 'boolean',
      'default': false,
      'label': '仅移动兼容',
      'labelKey': 'mobileOnly',
      'hint': '仅通过 Steam 原生连接支持该筛选条件。',
      'hintKey': 'mobileOnlyHint',
    },
  ],
  'notice': '浏览、搜索并下载 Wallpaper Engine 创意工坊（AppID 431960）作品；下载需登录已合法拥有该应用的 Steam 账号。',
  'noticeKey': 'searchScope',
};

Future<dynamic> sourcePlugin(Map request) async {
  final operation = weStr(request['operation']);
  if (operation == 'describe') return weDescription();
  final params = weMap(request['parameters']);
  final config = weMap(request['config']);
  if (operation == 'beginAuth') {
    final method = weStr(params['method']);
    if (method == 'password') {
      return {
        'kind': 'form',
        'label': pluginTextFallback('passwordLogin'),
        'labelKey': 'passwordLogin',
        'fields': [
          {'key': 'username', 'label': pluginTextFallback('usernameField'), 'labelKey': 'usernameField'},
          {'key': 'password', 'label': pluginTextFallback('passwordField'), 'labelKey': 'passwordField', 'secret': true},
          {'key': 'guardCode', 'label': pluginTextFallback('guardCodeField'), 'labelKey': 'guardCodeField'},
        ],
      };
    }
    return await weBeginQrAuth();
  }
  if (operation == 'completeAuth') return await weCompleteAuth(params);
  if (operation == 'accountInfo') return await weAccountInfo();
  if (operation == 'signOut') return await weSignOut();
  if (operation == 'browse') return await weBrowse(params, config, isSearch: false);
  if (operation == 'search') return await weBrowse(params, config, isSearch: true);
  if (operation == 'getWork') return await weGetWork(weStr(params['id']));
  if (operation == 'downloadWorkshop') return await weDownload(params);
  if (operation == 'deleteLocal') {
    final id = weStr(params['id']);
    if (!weValidId(id)) return weError('queryError', 'query');
    final ok = await hostCall('steamWorkshop', {'action': 'deleteLocal', 'id': id});
    return {'ok': ok == true};
  }
  if (operation == 'resolveMedia') {
    final id = weStr(params['workId']).isNotEmpty
        ? weStr(params['workId'])
        : weStr(params['id']);
    if (!weValidId(id)) return weError('queryError', 'query');
    final downloaded = await weDownload({'id': id, 'kind': weStr(params['kind'])});
    if (weFailed(downloaded)) return downloaded;
    final path = weStr(downloaded['filePath']);
    if (path.isNotEmpty) {
      return {
        'kind': 'file',
        'locator': path,
        'mimeType': weStr(downloaded['mimeType']).isNotEmpty
            ? weStr(downloaded['mimeType'])
            : 'video/mp4',
      };
    }
    return downloaded;
  }
  return weError('queryError', 'unsupported');
}
