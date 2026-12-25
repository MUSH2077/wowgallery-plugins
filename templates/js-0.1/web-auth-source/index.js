const ORIGIN = 'https://api.example.com';

export default function createPlugin(host) {
  return {
    async search({ query = '' }) {
      const cookie = await host.cookies.get(ORIGIN);
      const res = await host.http.request({
        url: `${ORIGIN}/v1/search?q=${encodeURIComponent(query)}`,
        headers: cookie ? { Cookie: cookie } : {},
      });
      const data = JSON.parse(res.body);
      return {
        items: (data.items || []).map((i) => ({
          id: String(i.id),
          title: i.title,
          mediaType: 'gallery',
        })),
        nextCursor: null,
        hasMore: false,
      };
    },

    async detail({ itemId }) {
      return { id: String(itemId), title: `Item ${itemId}` };
    },

    async renderSurface({ surfaceId }) {
      const cookie = await host.cookies.get(ORIGIN);
      const savedQuality = (await host.storage.get('preferredQuality')) || 'original';
      return {
        schemaVersion: 1,
        title: surfaceId === 'settings' ? '账号与偏好' : '状态',
        state: { preferredQuality: savedQuality },
        layout: {
          refreshable: false,
          body: [
            {
              type: 'notice_banner',
              title: cookie ? '已登录' : '未登录',
              message: cookie
                ? '已保存当前来源隔离会话 Cookie。'
                : '登录以解锁个人收藏与高画质原图。',
              tone: cookie ? 'accent' : 'muted',
              actionLabel: 'WebView 登录',
              onAction: {
                type: 'open_web_auth',
                url: `${ORIGIN}/login`,
                title: '登录 Example Source',
                cookieOrigins: [ORIGIN],
              },
            },
            {
              type: 'form',
              title: '浏览偏好',
              fields: [
                {
                  type: 'select',
                  stateKey: 'preferredQuality',
                  label: '默认画质',
                  value: savedQuality,
                  options: [
                    { value: 'original', label: '原图' },
                    { value: 'balanced', label: '均衡压缩' },
                  ],
                },
                {
                  type: 'submit_button',
                  label: '保存偏好',
                  tone: 'accent',
                  onTap: { type: 'dispatch', event: 'save_prefs' },
                },
              ],
            },
          ],
        },
      };
    },

    async onAction({ event, state = {} }) {
      if (event === 'save_prefs') {
        await host.storage.set('preferredQuality', String(state.preferredQuality || 'original'));
        return { action: { type: 'toast', message: '偏好已保存', tone: 'accent' } };
      }
      return {};
    },
  };
}
