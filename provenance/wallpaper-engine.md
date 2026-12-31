# Wallpaper Engine 0.1.0 · 源码来源与合规说明

本插件面向 Steam AppID `431960`（《Wallpaper Engine：壁纸引擎》）创意工坊，提供公开浏览/搜索、Steam 扫码与账号密码登录以及原生 Depot 下载管线接入。

## 协议与参考来源
- Steam CM 协议认证、工坊查询、CDN 节点调度、Depot 分块解密解压与校验思路参考自开源项目 [feiniaonn/WallForge](https://github.com/feiniaonn/WallForge)（MIT 许可）及其上游 JavaSteam（MIT）。
- 未内置任何共享 Steam 账号、第三方破解代理或私密凭据；下载功能仅面向已合法拥有 AppID `431960` 的 Steam 账号。

## 权限、域名与隐私边界
- **权限**：`http`、`auth`、`secrets`、`download`、`steamWorkshop`（依赖 SDK `1.25.0` 及宿主能力 `steam.workshopClient`、`media.wallpaperPackage`）。
- **域名**：`steamcommunity.com`、`api.steampowered.com`、`*.steamusercontent.com`、`*.akamaihd.net`、`*.steamstatic.com`。
- **凭据安全**：密码与 Steam Guard 验证码仅当次认证使用不落盘；`username`、`refreshToken` 与 `userId` 由宿主 `SourceSecrets` 安全存储。
- **作品交付**：
  - Video → 宿主 `wowpaper-workshop/video/<id>/`，可直接播放并通过 `WallpaperAction` 设为动态壁纸；
  - Web → 宿主 `wowpaper-web/<id>/`，由隔离 `VirtualDisplay` + `WebView` 引擎运行；
  - Scene → 宿主 `wowpaper-scene/<id>/`，支持本地纯 Kotlin `.pkg` → `.mpkg` 转换与导入/导出。

## 离线验证
- 根目录执行 `dart scripts/build_source_plugins.dart --check` 与 `dart scripts/catalog_contract.dart`。
