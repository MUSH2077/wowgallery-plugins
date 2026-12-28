# Pixiv 1.6.4 · 源码来源与内置 WebView PKCE 登录说明

1.6.4 将关注用户移至个人分区，直接生成列表字段，作者预览只携带首图。声明只读请求合并、静态描述复用、图片预览和作者首屏优化。保留 App API、权限、鉴权和详情及保存路径。

1.6.3 获取动图静态资源、合并收藏标签时只读取作品详情。完整详情和动画资源仍按需读取帧表及压缩包地址。授权、域名和写入内容保持不变。复用现有适配器，未引入外部代码。

1.6.2 作者资料按同一份有序字段表生成标签、翻译键和链接，保留 Pawoo 的公开性检查。未改变权限、域名或登录方式。

`pixiv` 基于 WowGallery 原生 `PixivRemoteAdapter`（`app-api.pixiv.net`）迁移至公开插件仓，并接入 **SDK 1.24.0 `mediaMirrors` 自定义图片镜像槽位**；在 `1.6.1` 中恢复与 PixEz / 历史私有版一致的**一键内置 WebView PKCE 登录**体验。

## 认证与安全边界

- **内置 WebView 登录优先**：遵循 WowGallery 站点插件登录基线（有账号体系的站点插件，其主要登录方式中必须包含开箱即用的内置 WebView 登录）。点击「登录 Pixiv」即直接拉起宿主内置 `SourceLogin` WebView 完成 PKCE（`S256`）授权，并在 WebView 内拦截 `pixiv://account?code=...` 回调换取 `accessToken` 与 `refreshToken`，原子写入宿主加密存储；同时保留账号设置中的 `Refresh Token（高级恢复）` 供高级用户恢复会话。
- **公开协议常量窄白名单**：换票接口使用 Pixiv Android 公开 PKCE 客户端协议参数（与 PixEz-Flutter、PixivPy、gallery-dl 等开源客户端一致，非 WowGallery 私有密钥）；`catalog_contract.dart`、`verify_repository.dart`、`sign_catalog.ps1` 与 `check_leaks.py` 仅针对 `plugins/pixiv` 内该精确 SHA-256 指纹放行，对其他任何密钥、凭据或任意插件中的 `client_secret` 仍维持严格拦截。
- **公开只读隔离**：合集（`creatorCollections`、`collection`、合集 URL 搜索）与 Pixivision 特辑正文严格不携带账号凭据。
- **声明式图片镜像槽位**：`mediaMirrors` 槽位强制 `allowCredentials: false`，仅重写 `i.pximg.net` 静态媒体主机，绝不发送任何账号 Authorization 头或凭据。

## 验证命令

- `dart scripts/build_source_plugins.dart --check`
- `dart scripts/check_release.dart`
- `python scripts/check_leaks.py --repo`
- `python scripts/test_check_leaks.py`
- 在宿主 `client/` 设置 `WOWGALLERY_EXAMPLE=<plugins-repo>/plugins/pixiv` 后运行 `flutter test --no-pub <plugins-repo>/examples/pixiv_plugin_test.dart`
