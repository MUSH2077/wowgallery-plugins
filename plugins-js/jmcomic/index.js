const SITE = 'https://18comic.ink';
const VALID_SORTS = new Set(['mr', 'mv', 'mp', 'tf']);

export default function createPlugin(host) {
  function describe() {
    const sorts = [
      { value: 'mr', label: '最新', labelKey: 'sortLatest' },
      { value: 'mv', label: '最多观看', labelKey: 'sortViews' },
      { value: 'mp', label: '最多图片', labelKey: 'sortPictures' },
      { value: 'tf', label: '最多收藏', labelKey: 'sortFavorites' },
    ];
    return {
      operations: ['browse', 'search', 'getWork', 'resolveMedia', 'beginAuth', 'completeAuth', 'accountInfo'],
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

  async function listing(params = {}) {
    const sort = VALID_SORTS.has(String(params.sort || '')) ? String(params.sort) : 'mr';
    const page = Number((params.cursor && params.cursor.page) || 1);
    const query = String(params.query || '').trim();
    const qs = query
      ? `page=${page}&search_query=${encodeURIComponent(query)}&main_tag=0&o=${sort}`
      : `page=${page}&o=${sort}`;
    const path = query ? '/search/photos' : '/albums';
    const res = await host.http.request({
      url: `${SITE}${path}?${qs}`,
      method: 'GET',
      headers: { Referer: `${SITE}/` },
      followRedirects: false,
    });
    return { items: [], sort, status: res.status };
  }

  async function getWork({ id = '' } = {}) {
    const match = /^[1-9]\d{0,10}:photo:([1-9]\d{0,10})$/.exec(String(id));
    if (!match) return { id, type: 'manga', assets: [] };
    const chapterId = Number(match[1]);
    const res = await host.http.request({
      url: `${SITE}/photo/${chapterId}`,
      method: 'GET',
      headers: { Referer: `${SITE}/` },
      followRedirects: false,
    });
    const html = String(res.body || '');
    const scrambleMatch = /\bscramble_id\s*=\s*(\d+)/.exec(html);
    const boundary = scrambleMatch ? Number(scrambleMatch[1]) : 0;
    const tiled = boundary > 0 && chapterId >= boundary;
    const arrMatch = /\bpage_arr\s*=\s*(\[[^\]]+\])/.exec(html);
    const names = arrMatch ? JSON.parse(arrMatch[1]) : [];
    const assets = names.map((file, idx) => ({
      id: `p${idx + 1}`,
      kind: 'image',
      file: String(file),
    }));
    if (tiled && assets.length > 0) {
      if (chapterId < 268850) {
        for (const a of assets) a.extensions = { verticalBands: 10 };
      } else {
        const inputs = assets.map((a) => `${chapterId}${a.file.replace(/\.[^.]+$/, '')}`);
        const digests = await host.crypto.md5Batch(inputs);
        const divisor = chapterId >= 421926 ? 8 : 10;
        for (let i = 0; i < assets.length; i += 1) {
          const hex = String(digests[i] || '');
          const count = 2 * (1 + (hex.charCodeAt(31) % divisor));
          assets[i].extensions = { verticalBands: count };
        }
      }
    }
    return {
      id: String(id),
      type: 'manga',
      mediaComplete: true,
      pageCount: assets.length,
      assets,
    };
  }

  return {
    describe,
    browse: listing,
    search: listing,
    getWork,
  };
}
