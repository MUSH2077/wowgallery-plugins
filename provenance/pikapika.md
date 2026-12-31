# PikaPika 0.1.7 · 哔咔漫画来源

0.1.7 新增只读评论与楼中楼子页声明（`operations: ['comments', 'commentReplies']`、`commentFeed: {readOnly: true, threads: true, repliesOperation: 'commentReplies'}`），使用原生 API `comics/{id}/comments` 与 `comments/{id}/childrens` 读取评论并同步更新 `plugins-js/pikapika` `0.1.7`。未改变权限、域名或登录方式。

0.1.6 改用宿主 `randomHex` 与 `hmacSha256`（兼容旧宿主回退，不再调用 `pkce`），将多页 `eps`/`pages` 改为首页探顶后有界并发拉取，并补齐顶层 `sorts`（新到旧 / 旧到新 / 最多点赞 / 最多观看）与完整 `presentation` 声明。未改变权限、域名或登录方式。

按哔咔服务开发。参考 [picacomic-api 请求模型](https://github.com/l2studio/picacomic-api/blob/e601fee0bf77f8ce7fa757adf186f79b342d0b2b/src/api.ts) 和 [类型定义](https://github.com/l2studio/picacomic-api/blob/e601fee0bf77f8ce7fa757adf186f79b342d0b2b/src/type.ts)，Apache-2.0，e601fee，2023-04-23。该参考较旧，未确认服务方公开 SDK 或当前第三方接入许可。独立编写数据映射，未纳入上游代码、应用密钥或用户账号。

登录、搜索、章节和图片使用原生界面，不启动 WebView。粘贴公开作品链接或重开历史网页书目时，仍用原书目标识。未配置应用授权时引导进入连接设置，未登录时引导进入账号设置。会话有效时直接加载站内元数据和章节。原站链接仅供用户主动打开，不用来登录或继续阅读。

原生 API 方式参照 [Mihon 扩展](https://github.com/keiyoushi/extensions-source/blob/8ca05b73ada878e8619bd9ed342171bffda107f4/src/zh/picacomic/src/eu/kanade/tachiyomi/extension/zh/picacomic/Picacomic.kt) 核对请求格式。扩展的两项账号输入和每次请求的应用签名是两个独立步骤。没有引用其应用凭据，也没有发现站方公开的网页会话换取第三方应用授权流程。

在来源的「连接与目录」中保存获授权的 API Key 和签名密钥。两个字段都使用宿主的保密存储，仅对当前来源实例有效。没有可用配置时，点「用户名和密码登录」会先提示配置，不收集账号或密码。配置就绪后，在「账号与授权」中使用原生表单填写用户名或邮箱和密码，无须打开 WebView。用户输入只用于向 picaapi.picacomic.com 登录，不保留密码。校验返回令牌及个人身份后，通过宿主的原子会话保存令牌、用户标识、名称及后续请求所需的应用凭据。密钥仅用于本地计算标准 HMAC-SHA-256，使用合成输入与独立实现比对。凭据不发给图床。账号退出会删除用户会话，连接配置保留供下次登录。要停用应用授权，请先退出账号，再在「连接与目录」清空两个字段并保存，或移除此来源实例。会话失效时由用户重新登录，不自动重放密码。

使用原生账号打开以前保存的网页书目时，保留 web: 书目标识，重新请求同一作品的原生目录。API 返回错误时明确提示，不在后台切换到网页。网页入口和原生搜索使用相同的原生章节标识，在同一实例、同一原生账号下可从上次阅读的页码继续。不会从网站导入旧页码或回写网站进度。退出后保留本地书目，再次阅读需要重新登录。

列表和作品、章节、图页使用 GET。高级搜索接口使用 POST，受实例只读策略约束。没有收藏写入、上传和下载权限。客户端将书目入库并基于稳定的分章作品 ID 续读。真实账号、有效应用授权、服务版本和媒体主机仍需复核。未通过这些检查前不应宣称账号可用或发布。

合成回归见 [原生登录与书目测试](../examples/pikapika_plugin_test.dart)。在宿主 client 目录将 WOWGALLERY_EXAMPLE 指向本仓 plugins/pikapika 的绝对路径，用 Flutter 测试运行器执行该文件。测试不需要站点账号、真实密钥或网络连接。
