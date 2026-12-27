> 历史来源记录。该插件已退出源码目录。以下描述保留原版本的依据，不代表当前提供安装或维护。最后保留实现的主线提交为 `1aacfc1`。

# Danbooru Read 0.1.0

独立匿名候选，仅面向成年人。ID 为 `danbooru-read`，不会接管已安装的 `danbooru` 或导入它的账号与设置。默认只读一般级静态图，单个简单标签，按编号降序翻页，支持标签提示、作者标签和详情。作者来自作品的艺术家标签，不证明账号所有权。

- 入口只请求 HTTP 权限。API 仅向 safebooru.donmai.us 发送 GET，请求间隔至少一秒，拒绝重定向。字段固定，不透传配置、凭据、额外查询参数或自定义标头。作品只接受已通过状态和分级检查的 JPG / PNG 条目以及指定 CDN 的 JPEG 预览地址。没有原图下载、账号操作、远端写入或后台订阅声明。
- [API](https://safebooru.donmai.us/wiki_pages/help:api) 和 [站点条款](https://safebooru.donmai.us/terms_of_service) 于 2026-12-23 复核。匿名客户端使用独立标识，未虚构账号。一般级过滤不能证明内容绝对安全或用户具备访问资格。匿名客户端标识、年龄和地区要求、提示词内容、真实返回字段和媒体展示仍需验收。源码不附站点作品或账号。
- 对照 [Danbooru 服务源码](https://github.com/danbooru/danbooru/tree/b819df6635e6eb21bce131148019dbd174880f52)（BSD-2-Clause）、[Boorusama](https://github.com/khoadng/Boorusama/tree/5972548ecd6e32622b8476776490251d61d6a099)（GPL-3.0）和本仓 [完整版](danbooru.md)。这些固定参考版本覆盖账号与写入操作，本包只复用宿主协议，不引入外部代码、账号处理器或其他站点权限。维护和接口变化需在发布前复查。
- 在仓库根目录完成依赖安装后，运行 `dart scripts/build_source_plugins.dart --check` 检查生成文件，再用 `dart scripts/catalog_contract.dart` 核对目录声明。这两项检查不访问站点，也不能证明真实服务可用。

Separate anonymous, adult-only source candidate. Its HTTP-only manifest grants no account, secret or download access. The API uses GET on a fixed host, with a separate allowlist for preview media. No migration of full-plugin accounts. Live API and media compatibility, terms, eligibility, device acceptance and distribution approval are pending.

After installing dependencies, run `dart scripts/build_source_plugins.dart --check` and `dart scripts/catalog_contract.dart` from the repository root. These offline checks cover generated files and the catalog contract. They do not verify the live service.
