const API = 'https://picaapi.picacomic.com/';
const VALID_SORTS = new Set(['dd', 'da', 'ld', 'vd']);

export default function createPlugin(host) {
  function describe() {
    const sorts = [
      { value: 'dd', label: '新到旧', labelKey: 'sortNewest' },
      { value: 'da', label: '旧到新', labelKey: 'sortOldest' },
      { value: 'ld', label: '最多点赞', labelKey: 'sortLikes' },
      { value: 'vd', label: '最多观看', labelKey: 'sortViews' },
    ];
    return {
      operations: ['browse', 'search', 'getWork', 'resolveMedia', 'beginAuth', 'completeAuth', 'accountInfo', 'comments', 'commentReplies'],
      commentFeed: { readOnly: true, threads: true, repliesOperation: 'commentReplies' },
      actions: [
        { id: 'comments', page: true, placement: 'body', readOnly: true, label: '评论', labelKey: 'comments' },
      ],
      entries: [{ id: 'home', labelKey: 'latest', label: '最新漫画', layoutPreset: 'album_grid' }],
      browseSpecs: [
        { entry: 'home', sorts },
        { operation: 'search', sorts },
      ],
      presentation: {
        presets: ['album_grid', 'grid'],
        chrome: { headerStyle: 'compact' },
      },
    };
  }

  async function requestApi(path, creds, body) {
    const method = body ? 'POST' : 'GET';
    const nonce = await host.crypto.randomHex(16);
    const time = Math.floor(Date.now() / 1000);
    const apiKey = String(creds.apiKey || '');
    const secret = String(creds.clientSecret || '');
    const msg = `${path}${time}${nonce}${method}${apiKey}`.toLowerCase();
    const signature = await host.crypto.hmacSha256(secret, msg);
    const res = await host.http.request({
      url: `${API}${path}`,
      method,
      followRedirects: false,
      headers: {
        accept: 'application/vnd.picacomic.com.v1+json',
        'api-key': apiKey,
        time: String(time),
        nonce,
        signature,
        ...(creds.authToken ? { authorization: String(creds.authToken) } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    });
    const envelope = JSON.parse(String(res.body || '{}'));
    return envelope.data || {};
  }

  async function listing(params = {}) {
    const creds = await host.credentials();
    const sort = VALID_SORTS.has(String(params.sort || '')) ? String(params.sort) : 'dd';
    const page = Number((params.cursor && params.cursor.page) || 1);
    const query = String(params.query || '').trim();
    const data = query
      ? await requestApi(`comics/advanced-search?page=${page}`, creds, { keyword: query, categories: [], s: sort })
      : await requestApi(`comics?page=${page}&s=${sort}`, creds);
    const comics = data.comics || { docs: [], pages: 1 };
    const items = (comics.docs || []).map((doc) => ({ id: String(doc._id), title: String(doc.title || ''), type: 'manga' }));
    return {
      items,
      sort,
      ...(items.length > 0 && Number(comics.pages) > page ? { cursor: { page: page + 1 } } : {}),
    };
  }

  async function getWork({ id = '' } = {}) {
    const creds = await host.credentials();
    const first = await requestApi(`comics/${id}/eps?page=1`, creds);
    const firstEps = first.eps || { docs: [], pages: 1 };
    const total = Number(firstEps.pages || 1);
    const responses = [firstEps];
    for (let start = 2; start <= total; start += 4) {
      const stop = Math.min(start + 3, total);
      const batch = [];
      for (let p = start; p <= stop; p += 1) {
        batch.push(requestApi(`comics/${id}/eps?page=${p}`, creds));
      }
      const settled = await Promise.all(batch);
      for (const s of settled) responses.push(s.eps || { docs: [] });
    }
    const chapters = [];
    for (const r of responses) {
      for (const row of r.docs || []) {
        chapters.push({ id: `${id}:${row.order}`, order: Number(row.order), title: String(row.title || `#${row.order}`) });
      }
    }
    chapters.sort((a, b) => a.order - b.order);
    return { id: String(id), type: 'manga', extensions: { chapters } };
  }

  function mapComment(row = {}) {
    const user = row._user || row.user || {};
    const likes = Number(row.likesCount || 0);
    const replies = Number(row.commentsCount || 0);
    return {
      id: String(row._id || ''),
      text: String(row.content || ''),
      ...(row.created_at ? { postedAt: String(row.created_at) } : {}),
      author: { id: String(user._id || ''), name: String(user.name || '') },
      ...(likes > 0 || replies > 0
        ? { stats: { ...(likes > 0 ? { likes } : {}), ...(replies > 0 ? { replies } : {}) } }
        : {}),
    };
  }

  async function comments({ id = '', cursor = {} } = {}) {
    const creds = await host.credentials();
    const key = String(id).replace(/^web:/, '').split(':')[0];
    const page = Number((cursor && cursor.page) || 1);
    const data = await requestApi(`comics/${key}/comments?page=${page}`, creds);
    const block = data.comments || { docs: [], pages: 1 };
    const list = (block.docs || []).map(mapComment).filter((c) => c.id);
    return {
      comments: list,
      ...(list.length > 0 && Number(block.pages) > page ? { cursor: { page: page + 1 } } : {}),
    };
  }

  async function commentReplies({ id = '', cursor = {} } = {}) {
    const creds = await host.credentials();
    const page = Number((cursor && cursor.page) || 1);
    const data = await requestApi(`comments/${id}/childrens?page=${page}`, creds);
    const block = data.comments || { docs: [], pages: 1 };
    const list = (block.docs || []).map(mapComment).filter((c) => c.id);
    return {
      comments: list,
      ...(list.length > 0 && Number(block.pages) > page ? { cursor: { page: page + 1 } } : {}),
    };
  }

  return {
    describe,
    browse: listing,
    search: listing,
    getWork,
    comments,
    commentReplies,
  };
}
