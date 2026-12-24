# Pixiv Web 0.1.0 · 源码来源与合规说明

`pixiv-web` 是全新独立实现的零硬编码密钥 Pixiv 网页版插件候选（当前默认 `distribution: hold`，需另行完成按模式实网核验与 L3 决定后方可签发投放）。

## 架构路线与安全边界（方案 P1）
- **零硬编码客户端密钥**：彻底放弃旧私有版中内嵌第三方 App `client_id` / `client_secret` / `X-Client-Hash` 的 OAuth 模拟方案；不伪装 `PixivAndroidApp` User-Agent，不内置任何默认账号或共享凭据。
- **独立 ID**：采用 `pixiv-web` 独立插件标识，不接管任何历史私有 `pixiv` 安装或凭据，且保持公开仓校验脚本对 `client_secret` 的严格封禁不变。
- **认证机制**：采用宿主标准 WebView 会话捕获（`auth.webviewCookies` + `auth.atomicSession` + `auth.navigationPolicy`）及可选手动 Cookie 导入，仅在本地加密凭据库保存白名单 Cookie 键（`PHPSESSID`、`device_token`、`p_ab_id`、`p_ab_id_2`）与会话 CSRF Token，严禁外泄至非 `www.pixiv.net` 域名。
- **公开与登录分离**：
  - 公开只读（免登录）：排行（`/ranking.php?format=json`）、作品详情与分页（`/ajax/illust/<id>`、`/pages`）、作者信息与作品列表（`/ajax/user/<uid>`）、搜索与补全、相关推荐。
  - 登录态（需用户自己的 `PHPSESSID` 会话）：推荐流、关注新作、个人收藏，以及带 `x-csrf-token` 的收藏/取消收藏与关注/取消关注。
- **严格域名与图片白名单**：仅允许 `www.pixiv.net`、`accounts.pixiv.net`、`*.pximg.net`；所有请求禁止重定向（`redirectPolicy: reject`）并设置最小间隔 `350ms`；所有图片 URL 严格校验为 `https://*.pximg.net`。

## 离线验证
- 根目录执行 `dart scripts/build_source_plugins.dart --check` 与 `dart scripts/catalog_contract.dart`。
- 将 `WOWGALLERY_EXAMPLE` 设为本插件目录绝对路径后，在宿主 `client/` 运行 `flutter test --no-pub <plugins-repo>/examples/pixiv_web_test.dart`（全部响应为合成夹具，不访问真实站点或个人账号）。
