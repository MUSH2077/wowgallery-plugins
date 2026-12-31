const SITE = 'https://e-hentai.org';
const IMAGE_HOSTS = ['ehgt.org', 'hath.network', 'e-hentai.org'];
const VALID_CATS = new Set(['1021', '1019', '1015', '991', '767']);

const CATEGORY_CARDS = [
  { id: '1021', title: '同人志', subtitle: 'Doujinshi', badge: 'f_cats=1021' },
  { id: '1019', title: '漫画', subtitle: 'Manga', badge: 'f_cats=1019' },
  { id: '1015', title: '画师 CG', subtitle: 'Artist CG', badge: 'f_cats=1015' },
  { id: '991', title: '非 H', subtitle: 'Non-H', badge: 'f_cats=991' },
  { id: '767', title: '图集', subtitle: 'Image Set', badge: 'f_cats=767' },
];

function safeMedia(raw) {
  let text = String(raw || '').trim();
  if (text.startsWith('//')) text = `https:${text}`;
  const m = /^https:\/\/([^/:?#]+)(?::(\d+))?(\/[^#]*)?$/.exec(text);
  if (!m || (m[2] && m[2] !== '443')) return '';
  const host = m[1].toLowerCase();
  if (!IMAGE_HOSTS.some((h) => host === h || host.endsWith(`.${h}`))) return '';
  return text;
}

function buildGuideSurface(state = {}) {
  const selected = VALID_CATS.has(String(state.category || '')) ? String(state.category) : '0';
  const visible = selected === '0'
    ? CATEGORY_CARDS
    : CATEGORY_CARDS.filter((c) => c.id === selected);
  return {
    schemaVersion: 1,
    title: '分类导览',
    state: { category: selected },
    layout: {
      refreshable: false,
      header: {
        id: 'eh_cat_filter',
        type: 'filter_bar',
        stateKey: 'category',
        selected,
        options: [
          { value: '0', label: '全部' },
          { value: '1021', label: '同人志' },
          { value: '1019', label: '漫画' },
          { value: '1015', label: '画师 CG' },
          { value: '991', label: '非 H' },
          { value: '767', label: '图集' },
        ],
        onChange: { type: 'dispatch', event: 'select_category' },
      },
      body: [
        {
          type: 'hero_header',
          title: 'E-Hentai 浏览指南',
          subtitle: '普通站按时间倒序索引，支持按分类筛选与按页读取（仅限标准 HTTPS 443 节点）。',
        },
        {
          type: 'notice_banner',
          title: '只读预览模式',
          subtitle: '本页面仅展示分类过滤说明，不会执行任何账号写入操作。',
          tone: 'muted',
        },
        {
          type: 'section',
          title: '支持分类',
          child: {
            type: 'list',
            items: visible.map((c) => ({
              type: 'media_card',
              itemId: `cat_${c.id}`,
              title: c.title,
              subtitle: c.subtitle,
              badge: c.badge,
              onTap: {
                type: 'toast',
                message: `筛选参数：f_cats=${c.id}`,
              },
            })),
          },
        },
      ],
    },
  };
}

export default function createPlugin(host) {
  function describe() {
    const filters = [
      {
        key: 'category',
        label: '分类',
        labelKey: 'filterCategory',
        type: 'select',
        default: '0',
        options: [
          { value: '0', label: '全部', labelKey: 'catAll' },
          { value: '1021', label: '同人志', labelKey: 'catDoujinshi' },
          { value: '1019', label: '漫画', labelKey: 'catManga' },
          { value: '1015', label: '画师 CG', labelKey: 'catArtistCg' },
          { value: '991', label: '非 H', labelKey: 'catNonH' },
          { value: '767', label: '图集', labelKey: 'catImageSet' },
        ],
      },
    ];
    return {
      operations: ['browse', 'search', 'getWork', 'resolveMedia', 'beginAuth', 'completeAuth', 'accountInfo', 'renderSurface', 'onAction', 'comments'],
      commentFeed: { readOnly: true },
      actions: [
        { id: 'comments', page: true, placement: 'body', readOnly: true, label: '评论', labelKey: 'comments' },
      ],
      entries: [
        { id: 'home', labelKey: 'latest', label: '最新漫画', layoutPreset: 'album_grid' },
        { id: 'guide', labelKey: 'guideTitle', label: '分类导览', surfaceId: 'eh_guide' },
      ],
      browseSpecs: [
        { entry: 'home', filters },
        { operation: 'search', filters },
      ],
      presentation: {
        presets: ['album_grid', 'grid'],
        chrome: { headerStyle: 'compact' },
        surfaces: { guide: 'eh_guide' },
      },
    };
  }

  async function browse(params = {}) {
    const filters = params.filters || {};
    const rawCat = String(filters.category || '');
    const cat = VALID_CATS.has(rawCat) ? rawCat : '';
    const qs = [];
    if (cat) qs.push(`f_cats=${cat}`);
    if (params.query) qs.push(`f_search=${encodeURIComponent(String(params.query))}`);
    if (params.cursor && params.cursor.next) qs.push(`next=${encodeURIComponent(String(params.cursor.next))}`);
    const url = `${SITE}/${qs.length ? `?${qs.join('&')}` : ''}`;
    const res = await host.http.request({ url, method: 'GET', followRedirects: false });
    const body = String(res.body || '');
    const items = [];
    const seen = new Set();
    const re = /href="https:\/\/e-hentai\.org\/g\/(\d+)\/([a-zA-Z0-9]{10})\/"[\s\S]*?class="glink">([^<]+)<\/div>[\s\S]*?<img[^>]+src="([^"]+)"/g;
    let match;
    while ((match = re.exec(body)) !== null) {
      const id = `${match[1]}:${match[2]}`;
      if (seen.has(id)) continue;
      seen.add(id);
      const cover = safeMedia(match[4]);
      items.push({
        id,
        title: match[3].trim(),
        type: 'manga',
        rating: 'r18',
        mediaComplete: false,
        pageUrl: `${SITE}/g/${match[1]}/${match[2]}/`,
        assets: cover ? [{ id: 'cover', kind: 'image', thumbnailResource: { kind: 'http', locator: cover } }] : [],
      });
    }
    const nextMatch = /[?&]next=(\d+)/.exec(body);
    return {
      items,
      ...(items.length > 0 && nextMatch ? { cursor: { next: nextMatch[1] } } : {}),
    };
  }

  async function comments({ id = '' } = {}) {
    const raw = String(id).replace(/:pages$/, '');
    const m = /^([1-9]\d{0,10}):([0-9a-zA-Z]{10})$/.exec(raw);
    if (!m) return { _error: '无效的漫画或章节引用', code: 'query' };
    const res = await host.http.request({
      url: `${SITE}/g/${m[1]}/${m[2]}/`,
      method: 'GET',
      followRedirects: false,
    });
    const body = String(res.body || '');
    const list = [];
    const chunks = body.split('<div class="c1">').slice(1);
    for (let i = 0; i < chunks.length; i += 1) {
      const chunk = chunks[i];
      const anchor = /name="(c\d+)"/.exec(chunk);
      const author = /class="c3"[\s\S]*?<a[^>]*>([^<]+)<\/a>/.exec(chunk);
      const date = /Posted on\s+([^,<]+(?:,\s*\d{2}:\d{2})?)/.exec(chunk);
      const textMatch = /class="c6"[^>]*>([\s\S]*?)<\/div>/.exec(chunk);
      const text = textMatch ? textMatch[1].replace(/<[^>]+>/g, '').trim() : '';
      if (!text) continue;
      const authorName = author ? author[1].trim() : 'Anonymous';
      list.push({
        id: anchor ? anchor[1] : `eh-${i + 1}`,
        text,
        ...(date ? { postedAt: date[1].trim() } : {}),
        author: { id: authorName, name: authorName },
      });
    }
    return { comments: list };
  }

  return {
    describe,
    browse,
    search: (params = {}) => browse(params),
    comments,
    async renderSurface({ surfaceId, state = {} } = {}) {
      if (surfaceId !== 'eh_guide') {
        return { _error: 'Unknown surface', code: 'unsupported' };
      }
      return buildGuideSurface(state);
    },
    async onAction({ surfaceId, event, payload = {}, state = {} } = {}) {
      if (surfaceId !== 'eh_guide') {
        return { _error: 'Unknown surface', code: 'unsupported' };
      }
      if (event === 'select_category') {
        const nextCat = String(payload.value ?? state.category ?? '0');
        return {
          ok: true,
          state: { category: VALID_CATS.has(nextCat) ? nextCat : '0' },
          view: buildGuideSurface({ category: nextCat }),
        };
      }
      return { ok: true, toast: '仅只读预览，无写入操作' };
    },
  };
}
