# Pixiv 1.6.0 · 源码来源与零硬编码密钥说明

`pixiv` 基于 WowGallery 原生 `PixivRemoteAdapter`（`app-api.pixiv.net`）迁移至公开插件仓，并完成**零硬编码第三方 OAuth 密钥改造**与 **SDK 1.24.0 `mediaMirrors` 自定义图片镜像槽位接入**，在官方目录 G7 中正式取代临时过渡的 `pixiv-web`。

## 安全与合规边界

- **100% 零硬编码客户端密钥**：插件源码与构建产物中**完全不包含**任何硬编码的 OAuth `client_id`、`client_secret` 或 `X-Client-Hash` 盐值；均通过宿主加密存储（`secret: true` 设置项或登录表单 `OAuth 配置 JSON` 一键导入）由用户本地自行提供。
- **双模式认证流程**：
  - **PKCE 网页登录**：读取用户加密存储中的 OAuth 客户端参数后，走标准 PKCE（`S256`）WebView 授权回调（`pixiv://account?code=...`），将 `accessToken` / `refreshToken` / `expiresAt` 原子写入宿主加密存储。
  - **配置 OAuth 参数 / Token**：支持粘贴 JSON（`{"client_id":...,"client_secret":...,"hash_secret":...,"refresh_token":...}`）或逐项填写；若附带 `refresh_token`，立即完成换票登录。
- **公开只读隔离**：合集（`creatorCollections`、`collection`、合集 URL 搜索）与 Pixivision 特辑正文严格不携带账号凭据。
- **声明式图片镜像槽位**：`mediaMirrors` 槽位强制 `allowCredentials: false`，仅重写 `i.pximg.net` 静态媒体主机，绝不发送任何账号 Authorization 头或凭据。

## 验证命令

- `dart scripts/build_source_plugins.dart --check`
- `dart scripts/check_release.dart`
- `python scripts/check_leaks.py`
- 在宿主 `client/` 设置 `WOWGALLERY_EXAMPLE=<plugins-repo>/plugins/pixiv` 后运行 `flutter test --no-pub <plugins-repo>/examples/pixiv_plugin_test.dart`
