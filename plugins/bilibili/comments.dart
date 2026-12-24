Future<Map> biliCommentSubject(dynamic input, Map session) async {
  final work = biliString(input);
  if (!work.startsWith('video:') || !biliBvid(work.substring(6)))
    return biliError('queryError', 'query');
  final bvid = work.substring(6);
  final subject = await biliUgcView(bvid, session);
  if (biliFailed(subject)) return subject;
  final aid = biliString(subject['aid']);
  if (subject['bvid'] != bvid || !biliId(aid))
    return biliError('protocolError', 'plugin');
  return {'aid': aid, 'referer': 'https://www.bilibili.com/video/$bvid/'};
}

String biliCommentId(Map row, String field) =>
    biliString(row[field + '_str'] ?? row[field]);

String biliCommentImageUrl(dynamic raw) {
  final url = biliUrl(raw);
  if (url.isNotEmpty) return url;
  final value = biliString(raw);
  final uri = Uri.tryParse(value.startsWith('//') ? 'https:$value' : value);
  return uri != null && uri.scheme == 'https' && uri.port == 443 &&
      uri.userInfo.isEmpty && uri.host.endsWith('.biliimg.com') ? uri.toString() : '';
}

Map biliCommentImageResource(String url) {
  final path = Uri.parse(url).path.toLowerCase();
  return {
    'kind': 'http', 'locator': url,
    'mimeType': path.endsWith('.gif') ? 'image/gif'
        : path.endsWith('.png') ? 'image/png'
        : path.endsWith('.webp') ? 'image/webp' : 'image/jpeg',
  };
}

Map biliCommentEmoji(String token, Map raw) {
  final url = biliCommentImageUrl(raw['url']);
  if (url.isEmpty || token.isEmpty || token.length > 80) return {};
  return {'id': token, 'token': token, 'resource': biliCommentImageResource(url)};
}

Map biliCommentLink(String label, String address) {
  if (label.isEmpty || label.length > 128) return {};
  final uri = Uri.tryParse(address.startsWith('//') ? 'https:$address' : address);
  if (uri == null || uri.scheme != 'https' || uri.port != 443 ||
      uri.userInfo.isNotEmpty ||
      !(uri.host == 'www.bilibili.com' ||
        uri.host == 'space.bilibili.com' || uri.host == 'b23.tv')) return {};
  return {'token': label, 'url': uri.toString()};
}

Map biliCommentRow(Map row, {bool pinned = false, bool preview = false, String account = ''}) {
  final id = biliCommentId(row, 'rpid'), root = biliCommentId(row, 'root');
  final content = biliMap(row['content']), member = biliMap(row['member']);
  final message = content['message'];
  if (!biliId(id) || message is! String || message.length > 10000) return {};
  final author = biliCreator({
    'mid': member['mid'] ?? row['mid'], 'name': member['uname'], 'face': member['avatar'],
  });
  final level = biliMap(member['level_info'])['current_level'];
  final count = row['rcount'] ?? row['count'];
  final location = biliString(biliMap(row['reply_control'])['location']).trim();
  final assets = <Map>[], emojis = <Map>[], links = <Map>[], replies = <Map>[];
  for (final raw in biliList(content['pictures']).take(9)) {
    final url = biliCommentImageUrl(biliMap(raw)['img_src']);
    if (url.isNotEmpty) assets.add({
      'id': '$id-picture-${assets.length}', 'thumbnailUrl': url, 'previewUrl': url,
      'thumbnailResource': biliCommentImageResource(url),
      'previewResource': biliCommentImageResource(url),
    });
  }
  for (final entry in biliMap(content['emote']).entries.take(48)) {
    final emoji = biliCommentEmoji(biliString(entry.key), biliMap(entry.value));
    if (emoji.isNotEmpty) emojis.add(emoji);
  }
  for (final raw in biliList(content['members']).take(48)) {
    final user = biliMap(raw);
    final mid = biliString(user['mid']), name = biliString(user['uname']);
    if (biliId(mid) && name.isNotEmpty) links.add({
      'token': '@$name', 'url': 'https://space.bilibili.com/$mid',
    });
  }
  for (final field in ['at_name_to_mid_str', 'at_name_to_mid']) {
    for (final entry in biliMap(content[field]).entries.take(48)) {
      final mid = biliString(entry.value), name = biliString(entry.key);
      if (biliId(mid) && name.isNotEmpty) links.add({
        'token': '@$name', 'url': 'https://space.bilibili.com/$mid',
      });
    }
  }
  for (final entry in biliMap(content['jump_url']).entries.take(48)) {
    final token = biliString(entry.key), jump = biliMap(entry.value);
    final link = biliCommentLink(token, biliString(jump['pc_url'] ?? entry.key));
    if (link.isNotEmpty) links.add(link);
  }
  for (final match in RegExp(r'\b(?:BV[0-9A-Za-z]{10}|av[0-9]{1,20})\b').allMatches(message).take(12)) {
    final token = match[0]!;
    if (!links.any((entry) => entry['token'] == token))
      links.add({'token': token, 'url': 'https://www.bilibili.com/video/$token/'});
  }
  if (!preview && !biliId(root)) {
    for (final raw in biliList(row['replies']).take(3)) {
      final reply = biliCommentRow(biliMap(raw), preview: true, account: account);
      if (reply.isNotEmpty && reply['rootId'] == id) replies.add(reply);
    }
  }
  return {
    'id': id, 'text': message,
    if (biliId(root)) 'rootId': root,
    if (account.isNotEmpty && author['id'] == account) 'canDelete': true,
    'author': {...author, if (level is int && level >= 0 && level <= 6) 'level': level},
    'postedAt': biliPublished(row['ctime']),
    if (location.isNotEmpty && location.length <= 80) 'location': location,
    if (pinned) 'pinned': true,
    if (biliMap(row['up_action'])['like'] == true) 'likedByCreator': true,
    if (row['like'] is int && row['like'] >= 0) 'likes': row['like'],
    if (row['action'] is int) 'isLiked': row['action'] == 1,
    if (count is int && count >= 0) 'replyCount': count,
    'hasReplies': !biliId(root) && (replies.isNotEmpty || count is int && count > 0),
    'replies': replies, 'assets': assets, 'emojis': emojis, 'links': links,
  };
}

Future<Map> biliVideoComments(Map p, Map session, {bool nested = false}) async {
  final cursor = biliMap(p['cursor']);
  final root = nested ? biliString(p['id']) : '';
  final defaultSort = biliString(
    biliMap(session['_config'])['defaultCommentSort'],
  );
  final sort = p['sort'] ??
      (['hot', 'latest'].contains(defaultSort) ? defaultSort : 'hot');
  final offset = cursor['offset'] ?? '';
  final page = cursor['page'] ?? 1;
  if (nested
      ? !biliId(root) || page is! int || page < 1 || page > 1000 ||
          (p['cursor'] != null && cursor['root'] != root)
      : !['hot', 'latest'].contains(sort) || offset is! String ||
          offset.length > 4096 ||
          (p['cursor'] != null && (cursor['sort'] != sort || offset.isEmpty)))
    return biliError('queryError', 'query');
  final subject = await biliCommentSubject(nested ? p['workId'] : p['id'], session);
  if (biliFailed(subject)) return subject;
  final aid = biliString(subject['aid']);
  if (p['cursor'] != null && cursor['aid'] != aid)
    return biliError('queryError', 'query');
  final referer = biliString(subject['referer']);
  final account = biliString(biliMap(session['credentials'])['userId']);
  final common = {'oid': aid, 'type': 1, 'ps': 20};
  final query = nested ? {...common, 'root': root, 'pn': page}
      : await biliSignedQuery({
          ...common, 'mode': sort == 'hot' ? 3 : 2, 'plat': 1,
          'web_location': 1315875, 'pagination_str': jsonEncode({'offset': offset}),
        }, session);
  if (biliFailed(query)) return query;
  final result = await biliRequest(nested ? '/x/v2/reply/reply' : '/x/v2/reply/wbi/main',
    session, query: query, referer: referer);
  if (biliFailed(result)) return result;
  final comments = <Map>[], seen = <String>{};
  void add(dynamic raw, bool pinned) {
    final row = biliMap(raw);
    final oid = biliCommentId(row, 'oid');
    if (oid.isNotEmpty && oid != aid) return;
    final item = biliCommentRow(row, pinned: pinned, account: account);
    if (item.isNotEmpty && (nested ? item['rootId'] == root : item['rootId'] == null) &&
        seen.add(biliString(item['id']))) {
      comments.add({...item, if (nested) 'threadPage': page});
    }
  }
  if (!nested && offset == '') {
    for (final raw in biliList(result['top_replies']).take(8)) {
      add(raw, true);
    }
    add(result['top'], true);
    final top = biliMap(result['top']);
    add(top['upper'], true);
    add(top['admin'], true);
    add(top['vote'], true);
  }
  for (final raw in biliList(result['replies']).take(50)) {
    add(raw, false);
  }
  if (nested) {
    final parent = biliCommentRow(biliMap(result['root']), account: account);
    if (parent['id'] != root || parent['rootId'] != null)
      return biliError('contentError', 'content');
    final paging = biliMap(result['page']);
    final total = paging['count'], size = paging['size'] ?? 20;
    final more = total is int && size is int
        ? (page as int) * size < total : biliList(result['replies']).length == 20;
    return {
      'parent': parent, 'comments': comments,
      if (more && (page as int) < 1000 && comments.isNotEmpty)
        'cursor': {'aid': aid, 'root': root, 'page': page + 1},
    };
  }
  final paging = biliMap(result['cursor']);
  final next = biliMap(paging['pagination_reply'])['next_offset'];
  return {
    'comments': comments,
    if (paging['is_end'] == false && next is String &&
        next.isNotEmpty && next != offset && next.length <= 4096)
      'cursor': {'aid': aid, 'sort': sort, 'offset': next},
  };
}

// Read the exact comment rather than inferring success from its presence on
// the current hot page. A missing row in a page is not proof of deletion.
Future<Map> biliLocateComment(Map subject, String id, Map session, {
  String root = '', int threadPage = 0, bool newest = false,
}) async {
  final aid = subject['aid'], referer = biliString(subject['referer']);
  final query = {'oid': aid, 'type': 1};
  final jump = await biliRequest('/x/v2/reply/jump', session,
    query: {...query, 'rpid': id}, referer: referer, raw: true,
    acceptedCodes: [12006, 12022]);
  if (biliFailed(jump)) return jump;
  if (jump['code'] == 12006 || jump['code'] == 12022) return {'present': false};
  final data = biliMap(jump['data']);
  bool belongs(Map row) => biliCommentId(row, 'oid') == aid && row['type'] == 1;
  final nested = biliId(root) && root != id;
  if (!nested) {
    for (final raw in biliList(data['replies']).take(100)) {
      final row = biliMap(raw);
      if (belongs(row) && biliCommentId(row, 'rpid') == id &&
          !biliId(biliCommentId(row, 'root'))) return {'present': true, 'row': row};
    }
  }
  // Jump may return a whole page with the requested thread far from its first
  // row. Resolve the known root directly and check each returned row's target.
  final jumpPage = biliMap(data['page'])['rt_num'];
  final pages = <int>[
    if (nested && threadPage > 0 && threadPage <= 1000) threadPage,
    if (nested && jumpPage is int && jumpPage >= 1 && jumpPage <= 2000)
      (jumpPage - 1) ~/ 2 + 1,
    1,
  ].toSet().toList();
  final targetRoot = nested ? root : id;
  for (var i = 0; i < pages.length && i < 4; i++) {
    final thread = await biliRequest('/x/v2/reply/reply', session, query: {
      ...query, 'root': targetRoot, 'pn': pages[i], 'ps': 20,
    }, referer: referer);
    if (biliFailed(thread)) return thread;
    final parent = biliMap(thread['root']);
    if (!nested && belongs(parent) && biliCommentId(parent, 'rpid') == id &&
        !biliId(biliCommentId(parent, 'root'))) return {'present': true, 'row': parent};
    if (!nested) break;
    for (final value in biliList(thread['replies']).take(50)) {
      final reply = biliMap(value);
      if (belongs(reply) && biliCommentId(reply, 'rpid') == id &&
          biliCommentId(reply, 'root') == targetRoot) return {'present': true, 'row': reply};
    }
    if (newest) {
      final count = biliMap(thread['page'])['count'] ?? parent['rcount'];
      if (count is int && count > 0 && count <= 20000) {
        final last = (count - 1) ~/ 20 + 1;
        if (!pages.contains(last)) pages.add(last);
      }
    }
  }
  return biliError('unconfirmed', 'protocol');
}

String biliCommentAuthor(Map row) =>
    biliString(row['mid_str'] ?? biliMap(row['member'])['mid'] ?? row['mid']);

Future<Map> biliCommentState(String operation, Map p, Map session) async {
  final key = biliString(p['id']);
  if (!key.startsWith('comment:') || !biliId(key.substring(8)))
    return biliError('queryError', 'query');
  final subject = await biliCommentSubject(p['workId'], session);
  if (biliFailed(subject)) return subject;
  final page = p['threadPage'];
  final row = await biliLocateComment(subject, key.substring(8), session,
    root: biliString(p['rootId']), threadPage: page is int ? page : 0);
  if (biliFailed(row)) return row;
  final item = biliCommentRow(biliMap(row['row']));
  return {
    if (operation == 'commentExistence') 'present': row['present'],
    if (operation == 'commentState' && item['isLiked'] is bool) 'isLiked': item['isLiked'],
    if (item['likes'] is int) 'likes': item['likes'],
  };
}

Future<Map> biliCommentReaction(String operation, Map p, Map session) async {
  final key = biliString(p['id']);
  final csrf = biliWriteCsrf(session);
  final deleting = operation == 'deleteComment';
  final value = p['value'];
  final root = biliString(p['rootId']), page = p['threadPage'];
  if (!key.startsWith('comment:') || !biliId(key.substring(8)) ||
      csrf.isEmpty || (deleting ? value != false : value is! bool))
    return biliError('queryError', 'write_rejected');
  final id = key.substring(8);
  Map subject, before;
  try {
    subject = await biliCommentSubject(p['workId'], session);
    if (biliFailed(subject)) return biliReadRejected(subject);
    before = await biliLocateComment(subject, id, session,
      root: root, threadPage: page is int ? page : 0);
    if (biliFailed(before)) return biliReadRejected(before);
  } catch (_) {
    return biliError('networkError', 'write_rejected');
  }
  final row = biliMap(before['row']);
  final account = await biliAccount(session);
  if (biliFailed(account)) return biliReadRejected(account);
  if (deleting && before['present'] == false) return {'confirmed': true, 'present': false};
  if (before['present'] != true ||
      (deleting && biliCommentAuthor(row) != account['id']) ||
      (!deleting && row['action'] is! int))
    return biliError('contentError', 'write_rejected');
  if (!deleting && (row['action'] == 1) == value)
    return {'confirmed': true, 'isLiked': value, 'likes': row['like']};
  final receipt = await biliRequest(deleting ? '/x/v2/reply/del' : '/x/v2/reply/action',
    session, referer: biliString(subject['referer']), data: {
      'oid': subject['aid'], 'type': 1, 'rpid': id, 'csrf': csrf,
      if (!deleting) 'action': value == true ? 1 : 0,
    });
  if (biliFailed(receipt)) return receipt;
  final after = await biliLocateComment(subject, id, session,
    root: root, threadPage: page is int ? page : 0);
  if (deleting) {
    return {'confirmed': after['present'] == false, 'present': after['present']};
  }
  final updated = biliCommentRow(biliMap(after['row']));
  return {
    'confirmed': updated['isLiked'] == value, 'isLiked': updated['isLiked'],
    'likes': updated['likes'],
  };
}

Future<Map> biliCommentEmotes(Map session) async {
  final data = await biliRequest('/x/emote/user/panel/web', session, query: {'business': 'reply'});
  if (biliFailed(data)) return data;
  final items = <Map>[], packages = <Map>[], seen = <String>{};
  for (final group in biliList(data['packages']).take(30)) {
    final pkg = biliMap(group);
    final pkgId = biliString(pkg['id']);
    final pkgName = biliString(pkg['text']).trim();
    final pkgUrl = biliCommentImageUrl(pkg['url']);
    final pkgMeta = biliMap(pkg['meta']);
    final pkgSize = pkgMeta['size'] is int ? pkgMeta['size'] : 1;
    final pkgEmojis = <Map>[];
    for (final raw in biliList(pkg['emote']).take(80)) {
      final value = biliMap(raw), token = biliString(biliMap(raw)['text']);
      if (token.isEmpty || token.length > 80 || !seen.add(token)) continue;
      final emoji = biliCommentEmoji(token, value);
      final meta = biliMap(value['meta']);
      final alias = biliString(meta['alias']).trim();
      final row = emoji.isEmpty
          ? {'id': token, 'token': token}
          : {...emoji, if (alias.isNotEmpty && alias.length <= 40) 'label': alias};
      pkgEmojis.add(row);
      if (items.length < 320) items.add(row);
    }
    if (pkgEmojis.isNotEmpty) {
      packages.add({
        'id': pkgId.isEmpty ? '${packages.length}' : pkgId,
        'name': pkgName.isEmpty ? '${packages.length + 1}' : pkgName,
        'size': pkgSize,
        if (pkgUrl.isNotEmpty) 'resource': biliCommentImageResource(pkgUrl),
        'emojis': pkgEmojis,
      });
    }
  }
  return {'emojis': items, if (packages.isNotEmpty) 'packages': packages};
}

Future<Map> biliCommentMentions(Map p, Map session) async {
  final keyword = biliString(p['query']).trim();
  if (keyword.length > 50) return biliError('queryError', 'query');
  final result = await biliRequest('/x/polymer/web-dynamic/v1/mention/search', session,
    query: {'keyword': keyword});
  if (biliFailed(result)) return result;
  final items = <Map>[], seen = <String>{};
  for (final group in biliList(result['groups']).take(20)) {
    for (final raw in biliList(biliMap(group)['items']).take(30)) {
      final value = biliMap(raw);
      final id = biliString(value['uid']), name = biliString(value['name']);
      if (biliId(id) && name.isNotEmpty && name.length <= 80 && seen.add(id)) {
        items.add({'id': id, 'name': name});
        if (items.length == 40) return {'items': items};
      }
    }
  }
  return {'items': items};
}

Future<Map> biliConfirmVideoComment(
  Map subject, String id, String parent, String rootId, Map session,
) async {
  final account = await biliAccount(session);
  if (biliFailed(account)) return {'confirmed': false, 'createdId': id};
  try {
    final state = await biliLocateComment(subject, id, session, root: rootId, newest: true);
    final row = biliMap(state['row']);
    final root = biliCommentId(row, 'root'), actualParent = biliCommentId(row, 'parent');
    final matches = parent.isEmpty ? !biliId(root) && !biliId(actualParent)
        : biliId(root) && (actualParent == parent || !biliId(actualParent) && root == parent);
    return {'confirmed': state['present'] == true && matches &&
        biliCommentAuthor(row) == account['id'], 'createdId': id};
  } catch (_) {
    // Preserve the acknowledgement ID for explicit readback after a timeout.
    return {'confirmed': false, 'createdId': id};
  }
}

Future<Map> biliSendVideoComment(Map p, Map session) async {
  final text = biliString(p['text']).trim(), parent = biliString(p['parentId']);
  final rootHint = biliString(p['rootId']), page = p['threadPage'];
  final csrf = biliWriteCsrf(session), mentions = biliMap(p['mentions']);
  final handles = biliList(p['_commentUploadHandles']);
  if ((text.isEmpty && handles.isEmpty) || text.length > 1000 || csrf.isEmpty ||
      handles.length > 9 || (parent.isNotEmpty && (!biliId(parent) || handles.isNotEmpty)) ||
      mentions.length > 20)
    return biliError('queryError', 'write_rejected');
  final mentionIds = <String, int>{};
  for (final entry in mentions.entries) {
    final name = biliString(entry.key), id = int.tryParse(biliString(entry.value));
    if (name.isNotEmpty && name.length <= 80 && text.contains('@$name') &&
        id != null && id > 0 && id <= 9007199254740991) mentionIds[name] = id;
  }
  Map subject;
  String root = '';
  final pictures = <Map>[];
  try {
    subject = await biliCommentSubject(p['id'], session);
    if (biliFailed(subject)) return biliReadRejected(subject);
    if (parent.isNotEmpty) {
      final state = await biliLocateComment(subject, parent, session,
        root: rootHint, threadPage: page is int ? page : 0);
      if (biliFailed(state) || state['present'] != true)
        return biliError('contentError', 'write_rejected');
      final upstreamRoot = biliCommentId(biliMap(state['row']), 'root');
      root = biliId(upstreamRoot) ? upstreamRoot : parent;
    }
    for (final handle in handles) {
      final result = biliMap(await hostCall('commentImageUpload', {
        'handle': handle, 'csrf': csrf,
        'cookie': biliMap(session['cookies']).entries.map((v) => '${v.key}=${v.value}').join('; '),
      }));
      final data = biliMap(biliMap(result['data'])['data']);
      final url = biliCommentImageUrl(data['image_url']);
      final width = data['image_width'], height = data['image_height'], size = result['bytes'];
      if (result['status'] != 200 || biliMap(result['data'])['code'] != 0 ||
          url.isEmpty || Uri.parse(url).hasQuery || Uri.parse(url).hasFragment ||
          width is! int || height is! int || width <= 0 || height <= 0 ||
          width > 4096 || height > 4096 || size is! int || size <= 0)
        return biliError('protocolError', 'write_rejected');
      pictures.add({'img_src': url, 'img_width': width, 'img_height': height, 'img_size': size / 1024});
    }
  } catch (_) {
    // Preparation/upload failures cannot have submitted the comment itself.
    return biliError('networkError', 'write_rejected');
  }
  final result = await biliRequest('/x/v2/reply/add', session,
    referer: biliString(subject['referer']), data: {
      'oid': subject['aid'], 'type': 1, 'message': text, 'csrf': csrf,
      'root': root.isEmpty ? '0' : root, 'parent': parent.isEmpty ? '0' : parent,
      if (mentionIds.isNotEmpty) 'at_name_to_mid': jsonEncode(mentionIds),
      if (pictures.isNotEmpty) 'pictures': jsonEncode(pictures),
    });
  if (biliFailed(result)) return result;
  final rowId = biliCommentId(biliMap(result['reply']), 'rpid');
  final id = biliId(rowId) ? rowId : biliCommentId(result, 'rpid');
  if (!biliId(id)) return {'confirmed': false};
  return await biliConfirmVideoComment(subject, id, parent, root, session);
}
