# JMComic 0.1.6 · 漫画来源

0.1.6 新增只读评论子页声明（`operations: ['comments']`、`commentFeed: {readOnly: true}`、`actions` 评论入口）并解析作品页评论块，同步更新 `plugins-js/jmcomic` `0.1.6`。未改变权限、域名或登录方式。

0.1.5 将分片页 MD5 校验合并为单次 `md5Batch` RPC（兼容旧宿主逐页回退），并补齐顶层 `sorts`（最新 / 最多观看 / 最多图片 / 最多收藏）与完整 `presentation` 声明。未改变权限、域名或登录方式。

本插件以 [JMComic 网页](https://18comic.ink/) 的公开目录、检索和作品页为输入。未确认面向第三方的官方 SDK。参考仍在更新的 [JMComic-Crawler-Python 网页客户端](https://github.com/hect0x7/JMComic-Crawler-Python/blob/8bbd5cc1de4901f9e5fcd7df65bba799abfb9b65/src/jmcomic/jm_client_impl.py) 和 [页面字段](https://github.com/hect0x7/JMComic-Crawler-Python/blob/8bbd5cc1de4901f9e5fcd7df65bba799abfb9b65/src/jmcomic/jm_toolkit.py)，版本为 2026-12-23 的 8bbd5cc，MIT。只核对行为和数据格式，独立编写 Dart 适配。未引入上游代码、客户端凭据或作品。

- 允许在有权访问时浏览、按关键词检索、查看详情及阅读章节。对比 [Mihon 扩展的域名声明](https://github.com/keiyoushi/extensions-source/blob/8ca05b73ada878e8619bd9ed342171bffda107f4/src/zh/jinmantiantang/build.gradle.kts) 和 [页图布局](https://github.com/keiyoushi/extensions-source/blob/8ca05b73ada878e8619bd9ed342171bffda107f4/src/zh/jinmantiantang/src/eu/kanade/tachiyomi/extension/zh/jinmantiantang/ScrambledImageInterceptor.kt)，按网页的章节号和页名声明横向分段数。需搭配支持 verticalBands 的漫画阅读器，GIF 保持原样。遇到站点校验、访问限制和超出桥接容量的目录时不自动重试或切换镜像。
- 用户可在宿主 WebView 登录。会话只对原先的站点地址有效，升级后旧会话需重新登录。仅选择列明的会话 Cookie 发至同一 HTTPS 主站，使用直接响应的 /albums 核验账号菜单中的非空身份。游客只有空的 /user/ 链接，页面其他用户链接不能单独作为登录证明。主页有重定向，不对其发送凭据。图床只收到图片请求与来源地址。注销由宿主管理。
- 共享的 comic 和 comic_web 模块负责声明、引用、权限收敛和网页请求。站点模块维护选择器、站点域名与分章规则。作品和章节分开，入库只记录书目和封面。无上传、站点写入或原图下载权限。
- 需在服务允许的网络与账号条件下复核当前页面、Cookie 名及长篇目录。源码开发不授予平台接入和分发许可。
