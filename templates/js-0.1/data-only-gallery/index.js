const ORIGIN = 'https://api.example.com';

export default function createPlugin(host) {
  return {
    async search({ query = '', cursor = '1' }) {
      const q = await host.charset.encodeComponent(query, 'utf-8');
      const res = await host.http.request({
        url: `${ORIGIN}/v1/works?q=${q}&page=${cursor}`,
      });
      const data = JSON.parse(res.body);
      return {
        items: (data.items || []).map((item) => ({
          id: String(item.id),
          title: item.title,
          subtitle: item.author,
          coverUrl: item.coverUrl,
          mediaType: 'gallery',
          tags: item.tags || [],
        })),
        nextCursor: data.nextPage ? String(data.nextPage) : null,
        hasMore: Boolean(data.nextPage),
      };
    },

    async detail({ itemId }) {
      const res = await host.http.request({
        url: `${ORIGIN}/v1/works/${encodeURIComponent(itemId)}`,
      });
      const data = JSON.parse(res.body);
      return {
        id: String(data.id),
        title: data.title,
        description: data.description || '',
        author: data.author ? { id: String(data.author.id), name: data.author.name } : undefined,
        coverUrl: data.coverUrl,
        tags: data.tags || [],
        chapters: [{ id: 'pages', title: 'Gallery', index: 0 }],
      };
    },

    async read({ itemId }) {
      const res = await host.http.request({
        url: `${ORIGIN}/v1/works/${encodeURIComponent(itemId)}/pages`,
      });
      const data = JSON.parse(res.body);
      return {
        kind: 'gallery',
        pages: (data.pages || []).map((p, idx) => ({
          index: idx,
          url: p.url,
          width: p.width,
          height: p.height,
        })),
      };
    },
  };
}
