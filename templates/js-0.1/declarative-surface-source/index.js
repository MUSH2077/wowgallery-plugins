const ORIGIN = 'https://api.example.com';

function toCard(item) {
  return {
    type: 'media_card',
    itemId: String(item.id),
    title: item.title,
    subtitle: item.authorName || '',
    cover: item.coverUrl ? { url: item.coverUrl, aspectRatio: item.aspectRatio || 0.75 } : undefined,
    badge: item.badge || undefined,
    onTap: { type: 'open_detail', itemId: String(item.id), mediaType: 'gallery', title: item.title },
  };
}

export default function createPlugin(host) {
  async function loadFeed(period = 'day', cursor = '1') {
    const res = await host.http.request({
      url: `${ORIGIN}/v1/discover?period=${encodeURIComponent(period)}&page=${encodeURIComponent(cursor)}`,
    });
    return JSON.parse(res.body);
  }

  return {
    async search({ query = '', cursor = '1' }) {
      const q = await host.charset.encodeComponent(query, 'utf-8');
      const res = await host.http.request({ url: `${ORIGIN}/v1/search?q=${q}&page=${cursor}` });
      const data = JSON.parse(res.body);
      return {
        items: (data.items || []).map((item) => ({
          id: String(item.id),
          title: item.title,
          subtitle: item.authorName,
          coverUrl: item.coverUrl,
          mediaType: 'gallery',
          tags: item.tags || [],
        })),
        nextCursor: data.nextCursor || null,
        hasMore: Boolean(data.nextCursor),
      };
    },

    async detail({ itemId }) {
      const res = await host.http.request({ url: `${ORIGIN}/v1/works/${encodeURIComponent(itemId)}` });
      const data = JSON.parse(res.body);
      return {
        id: String(data.id),
        title: data.title,
        description: data.description || '',
        author: data.author ? { id: String(data.author.id), name: data.author.name, surfaceId: 'creator' } : undefined,
        coverUrl: data.coverUrl,
        tags: data.tags || [],
      };
    },

    async renderSurface({ surfaceId, params = {}, state = {} }) {
      if (surfaceId === 'creator') {
        const creatorId = String(params.creatorId || 'author-1');
        const res = await host.http.request({ url: `${ORIGIN}/v1/creators/${encodeURIComponent(creatorId)}` });
        const creator = JSON.parse(res.body);
        return {
          schemaVersion: 1,
          title: creator.name,
          layout: {
            refreshable: true,
            body: [
              {
                type: 'hero_header',
                title: creator.name,
                subtitle: creator.bio,
                avatar: creator.avatarUrl ? { url: creator.avatarUrl } : undefined,
              },
              {
                type: 'stat_row',
                stats: [
                  { label: '作品', value: String(creator.workCount ?? 0) },
                  { label: '关注', value: String(creator.followers ?? 0), tone: 'accent' },
                ],
              },
              {
                id: 'creator_grid',
                type: 'masonry_grid',
                columns: 'auto',
                items: (creator.works || []).map(toCard),
              },
            ],
          },
        };
      }

      const period = String(state.period || params.period || 'day');
      const data = await loadFeed(period, '1');
      return {
        schemaVersion: 1,
        title: surfaceId === 'ranking' ? '热门榜单' : '精选发现',
        state: { period },
        layout: {
          refreshable: true,
          header: {
            id: 'period_filter',
            type: 'filter_bar',
            stateKey: 'period',
            selected: period,
            options: [
              { value: 'day', label: '日榜' },
              { value: 'week', label: '周榜' },
              { value: 'month', label: '月榜' },
            ],
            onChange: { type: 'dispatch', event: 'change_period' },
          },
          body: [
            {
              type: 'section',
              title: '编辑精选',
              moreLabel: '查看榜单',
              moreAction: { type: 'navigate_surface', surfaceId: 'ranking', params: { period } },
              child: {
                type: 'horizontal_rail',
                itemAspectRatio: 0.72,
                items: (data.featured || []).map(toCard),
              },
            },
            {
              id: 'discover_feed',
              type: 'masonry_grid',
              columns: 'auto',
              pagination: { cursor: data.nextCursor || null, hasMore: Boolean(data.nextCursor), event: 'load_more' },
              items: (data.items || []).map(toCard),
            },
          ],
        },
      };
    },

    async onAction({ surfaceId, event, payload = {}, state = {} }) {
      if (event === 'change_period') {
        const nextPeriod = String(payload.value || 'day');
        const view = await this.renderSurface({ surfaceId, state: { ...state, period: nextPeriod } });
        return { view, patchState: { period: nextPeriod } };
      }
      if (event === 'load_more') {
        const period = String(state.period || 'day');
        const cursor = String(payload.cursor || '2');
        const data = await loadFeed(period, cursor);
        return {
          appendItems: {
            targetId: 'discover_feed',
            items: (data.items || []).map(toCard),
            pagination: { cursor: data.nextCursor || null, hasMore: Boolean(data.nextCursor), event: 'load_more' },
          },
        };
      }
      return { action: { type: 'toast', message: `Unhandled event: ${event}`, tone: 'muted' } };
    },
  };
}
