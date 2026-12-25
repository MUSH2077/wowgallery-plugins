const ORIGIN = 'https://api.example.com';
const DEMO_KEY_HEX = '00112233445566778899aabbccddeeff';
const DEMO_IV_HEX = '0102030405060708090a0b0c0d0e0f10';

export default function createPlugin(host) {
  return {
    async search({ query = '' }) {
      const res = await host.http.request({
        url: `${ORIGIN}/v1/videos?q=${encodeURIComponent(query)}`,
      });
      const data = JSON.parse(res.body);
      return {
        items: (data.items || []).map((v) => ({
          id: String(v.id),
          title: v.title,
          coverUrl: v.coverUrl,
          mediaType: 'video',
        })),
        nextCursor: null,
        hasMore: false,
      };
    },

    async detail({ itemId }) {
      return {
        id: String(itemId),
        title: `Encrypted Stream ${itemId}`,
        chapters: [{ id: 'ep-1', title: 'Episode 1', index: 0 }],
      };
    },

    async resolve({ itemId }) {
      return {
        kind: 'video',
        sources: [
          {
            label: '1080p Proxy',
            mimeType: 'video/mp4',
            proxy: { streamPath: `/stream/${encodeURIComponent(itemId)}.mp4` },
          },
        ],
      };
    },

    async proxy(req) {
      const streamPath = req.params?.streamPath || req.path;
      const res = await host.http.request({
        url: `${ORIGIN}${streamPath}`,
        headers: req.range ? { Range: req.range } : {},
        responseCacheKey: 'raw:seg',
        responseCacheTtlMs: 60000,
      });
      const digest = await host.crypto.sm3({ cacheKey: 'raw:seg' });
      const out = await host.crypto.aesCtrDecryptBatch({
        key: DEMO_KEY_HEX,
        keyEncoding: 'hex',
        cacheKey: 'raw:seg',
        outputCacheKey: 'plain:seg',
        segments: [{ offset: 0, length: res.byteLength, iv: DEMO_IV_HEX, skipBytes: 0 }],
      });
      await host.cache.remove('raw:seg');
      return {
        status: req.range ? 206 : 200,
        contentType: 'video/mp4',
        headers: {
          'accept-ranges': 'bytes',
          'x-sm3': digest,
        },
        bodyCacheKey: out.cacheKey,
        length: out.byteLength,
        releaseAfterSend: true,
      };
    },
  };
}
