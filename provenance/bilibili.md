# Bilibili 1.6.22 · 源码来源与合规说明

1.6.22 将视频搜索排序从 `filters.searchOrder` 提升为顶层 `sorts`（兼容旧 `searchOrder` 读取），恢复浏览选项中的独立「排序」标签页。未改变权限、域名或登录方式。

1.6.21 在视频详情声明中隐藏独立“一键三连”按钮（保留长按点赞触发三连），并将创作者页“TA的关注”与“TA的粉丝”标记为 `placement: profile`，归入“资料”子页。未改变权限、域名或登录方式。

1.6.20 将未带等号的 `os` 视为空标记，与 `os=` 一样保留在备用队列。补充普通投稿 DASH 选址回归，覆盖混合、重复和无效标记、原有签名参数及备用顺序。

1.6.19 恢复分轨播放直连地址的筛选规则。原有 UPOS 地址只有在未指定 `os` 或所有 `os` 值均为 `upos` 时才优先使用。未知或混合标记的地址仍可备用。保留原始签名查询串，未新增请求、域名或权限。

1.6.18 热门、每周必看、入站必刷和排行榜共用视频去重与格式检查，各入口保留原始行数上限和分页规则。未改变权限、域名或登录方式。

1.6.17 为普通投稿的 DASH 播放优先选用接口原有直连资源。参考 [PiliPlus 的 CDN 选址策略](https://github.com/bggRGjQaUbCoE/PiliPlus/blob/217fb54f5/lib/utils/video_utils.dart)，独立实现固定同轨镜像选择。仅从播放接口返回的符合格式且未过期的分轨路径构造已有授权内的 HTTPS 镜像地址，原样保留路径和查询串。不会把跳转响应作为镜像输入，不会请求清单外的节点或非标准端口。音频和视频分别选址，不更换轨道。保存、番剧、受限内容及单文件地址不参与镜像转换。

1.6.16 支持宿主在自动选轨启动时报告某一分轨的全部地址均重定向到未获授权的目标。宿主先尝试现有备用地址，再最多发起一次重新解析。插件重新核对原分 P、选轨和普通投稿资格，沿用 1.6.15 的单文件回退约束。不会访问被拒绝的跳转目标，没有新增域名或权限。

1.6.15 在自动播放时支持单文件 MP4 回退。宿主和插件必须同时启用，旧宿主仍按原分轨协议工作。只有普通非预览、无 DRM 的用户投稿在所选分轨缺少许可范围内的地址时，才对同一作品和分 P 再请求一次已有的播放接口。使用原会话和已有域名，按宿主上限请求 720p 或 360p，核对时长与实际档位。手动选轨、保存、番剧和鉴权错误均不回退。未增加域名、权限或内容分发授权。

本插件作为 `wowgallery.sites` 公开源码候选迁入（当前默认 `distribution: hold`，需另行完成按模式实网核验与 L3 决定后方可签发投放）。版本 `1.6.13` 严格高于历史站点连续性下限 `1.6.12`。

## 协议与参考来源
- 公开 Web / 移动端接口协议参考社区开源文档 [SocialSisterYi/bilibili-API-collect](https://github.com/SocialSisterYi/bilibili-API-collect)（仅参考公开接口字段、WBI 签名与错误码约定，未打包任何第三方代码、私密凭据或默认账号）。
- 全部请求构造、WBI 签名计算、状态确认写前读校验与媒体解析逻辑均由本仓 Dart 源码独立实现。

## 权限、域名与隐私边界
- **权限**：`http`、`auth`、`secrets`、`download`、`commentUpload`（均为声明式宿主受限桥接，无硬编码密钥或内置账号）。
- **官方域名**：`api.bilibili.com`、`comment.bilibili.com`、`www.bilibili.com`、`t.bilibili.com`、`space.bilibili.com`、`passport.bilibili.com`、`account.bilibili.com`、`*.hdslb.com`、`*.biliimg.com`、`*.bilivideo.com`、`*.bilivideo.cn`。
- **历史精简**：`1.6.13` 已移除私有版中 5 个源码零引用的历史 PCDN 边缘域名（`txl3/5/6.nexitech.cn`、`zz12/13.yirujs.com`），后续将在宿主与 SDK 声明化改造中探索由用户自主配置的域名/镜像能力。
- **社区空降段落（`bsbsb.top`）**：通过插件设置 `enableCommunitySegments` 控制，**默认关闭（`false`）**；仅当用户显式开启后，才向 `https://bsbsb.top/api/skipSegments/<sha256前4位>` 发起无 Cookie、禁重定向的 GET 哈希桶查询，不外传用户 Cookie 或完整 BV/CID。
- **认证与写操作**：支持扫码登录、WebView Cookie 登录与手动 Cookie 粘贴（仅保留白名单键 `SESSDATA`、`bili_jct`、`buvid3`、`buvid4`、`b_nut`、`DedeUserID`、`DedeUserID__ckMd5`）；点赞、投币、收藏、三连、稍后再看、关注与评论均采用写前读 + CSRF 核对 + 写后确认状态机。

## 离线验证
- 根目录执行 `dart scripts/build_source_plugins.dart --check` 与 `dart scripts/catalog_contract.dart`。
- 将 `WOWGALLERY_EXAMPLE` 设为本插件目录绝对路径后，在宿主 `client/` 运行 `flutter test --no-pub <plugins-repo>/examples/bilibili_plugin_test.dart`（全部响应为合成夹具，不访问真实站点或个人账号）。
