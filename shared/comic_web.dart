Map describeComic() => comicDescription(
  authSpec(),
  browseSpecs: comicBrowseSpecs(),
  presentation: comicPresentation(),
  extraOperations: comicExtraOperations(),
  extraEntries: comicExtraEntries(),
  commentFeed: comicCommentFeed(),
  extraActions: comicExtraActions(),
);
Map authSpec() => {
  'kind': 'webview',
  'credentialKeys': ['userId', 'accountName', 'authToken', 'clientId'],
};
Map beginLogin(String method) => method.isNotEmpty
    ? fail('unsupported', 'unsupported')
    : {
        'kind': 'webview',
        'url': loginPage,
        'labelKey': 'signIn',
        'label': pluginTextFallback('signIn'),
        'captureCookies': true,
        'cookieDomain': site,
      };

String selectedCookies(dynamic input) {
  final jar = obj(input);
  final pairs = <String>[];
  for (final key in cookieNames) {
    final value = str(jar[key]);
    if (value.isNotEmpty &&
        value.length <= 4096 &&
        !RegExp(r'[\x00-\x20\x7f;,]').hasMatch(value)) {
      pairs.add('$key=$value');
    }
  }
  return pairs.join('; ');
}

Future<Map> finishLogin(Map parameters) async {
  final cookie = selectedCookies(parameters['cookies']);
  if (cookie.isEmpty) return fail('auth', 'auth');
  final credentials = {'authToken': cookie, 'clientId': site};
  final identity = await accountInfo(credentials);
  if (failed(identity)) return identity;
  return await saveAccount(identity['id'], identity['name'], credentials);
}

// Only site-relative paths are constructed by callers. No session reaches a CDN.
Future<Map> web(String path, Map credentials, {Map query = const {}}) async {
  if (!path.startsWith('/') || path.startsWith('//'))
    return fail('query', 'query');
  final cookie = str(credentials['authToken']);
  // A site change requires an explicit sign-in on the new origin.
  if (cookie.isNotEmpty && credentials['clientId'] != site)
    return fail('auth', 'auth');
  final res = obj(
    await hostCall('http', {
      'url': '$site$path',
      'method': 'GET',
      'responseType': 'text',
      'query': query,
      'redirectPolicy': 'reject',
      'allowHttpErrors': true,
      'minimumIntervalMs': 350,
      'headers': {'Referer': '$site/', if (cookie.isNotEmpty) 'Cookie': cookie},
    }),
  );
  final status = number(res['status']);
  if (status != 200) return problem(status);
  final body = str(res['data']);
  // A normal page can include a passive challenge-platform script. Require
  // the actual interstitial, not a substring of an unrelated script URL.
  if (body.contains('window._cf_chl_opt') ||
      body.contains('id="challenge-form"') ||
      body.contains('<title>Just a moment...</title>')) {
    return fail('challenge', 'verification_required');
  }
  if (body.isEmpty) return fail('content', 'content');
  return {'body': body};
}

Map field(String key, String selector, [String attribute = '']) => {
  'key': key,
  'selector': selector,
  if (attribute.isNotEmpty) 'attribute': attribute,
};
Map group(String key, String selector, List fields) => {
  'key': key,
  'selector': selector,
  'fields': fields,
};
Future<Map> parse(Map response, List groups) async =>
    obj(await hostCall('html', {'html': response['body'], 'groups': groups}));
Map first(Map data, String key) {
  final list = rows(data[key]);
  return list.isEmpty ? {} : obj(list.first);
}

String match(String text, String pattern) {
  final found = RegExp(pattern).firstMatch(text);
  return found == null ? '' : str(found.group(1));
}
