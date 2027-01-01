<p align="center">
  <a href="https://github.com/MUSH2077/wowgallery-app"><img src="https://raw.githubusercontent.com/MUSH2077/wowgallery-app/main/client/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="96" height="96" alt="WowGallery"></a>
</p>
<h1 align="center">WowGallery 站点插件</h1>
<p align="center">浏览插画、视频与图站，或用图片查找出处。提供沙箱化站点协议适配、反向搜图引擎与 <code>js-0.1</code> / <code>d4rt</code> 双轨开发工具。</p>

<p align="center">
  <a href="PLUGIN_CONTRACT.md"><img alt="Plugin SDK 1.25.0" src="https://img.shields.io/badge/Plugin%20SDK-1.25.0-1464e5?style=flat-square"></a>
  <a href="docs/llms.txt"><img alt="Runtime d4rt + js-0.1" src="https://img.shields.io/badge/Runtime-d4rt%20%2B%20js--0.1-0d9488?style=flat-square"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugin-repo"><img alt="Signed catalog" src="https://img.shields.io/badge/Catalog-Signed-365288?style=flat-square"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugins/actions/workflows/verify.yml"><img alt="Verify" src="https://img.shields.io/github/actions/workflow/status/MUSH2077/wowgallery-plugins/verify.yml?branch=main&amp;style=flat-square&amp;label=Verify"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache--2.0-2673c9?style=flat-square"></a>
</p>

<p align="center">
  <a href="https://github.com/MUSH2077/wowgallery-app/releases/latest"><strong>下载最新正式版</strong></a> &nbsp;·&nbsp;
  <a href="plugins/catalog.json"><strong>源码清单</strong></a> &nbsp;·&nbsp;
  <a href="PLUGIN_CONTRACT.md"><strong>接入规范</strong></a> &nbsp;·&nbsp;
  <a href="docs/llms-full.txt"><strong>AI / JS-0.1 文档</strong></a>
</p>
<p align="center"><b>简体中文</b> · <a href="README.en.md">English</a></p>

<p align="center">
  <img src="docs/assets/plugins-hero-banner.svg" alt="WowGallery Plugins animated hero banner" width="100%">
</p>

## 插件能力全景与接入链路

<p align="center">
  <img src="docs/assets/plugin-pipeline-animation.svg" alt="WowGallery plugin lifecycle pipeline animation" width="100%">
</p>

| 插件形态 | 核心职责与宿主对接方式 |
| --- | --- |
| **在线内容源（`d4rt`）** | 负责站点认证、请求签名、限流节拍、媒体清晰度协商（DASH/MP4/Ugoira）、弹幕字幕伴随轨、确认式写操作、跨站作者映射及声明式导航/设置 |
| **以图搜图引擎（`imageSearch`）** | 独立角色，通过受限上传（`imageUpload.scoped`）与可选预检向所选服务发起反查，返回结构化结果与分级元数据 |
| **新一代 `js-0.1` + 2D Surface** | 运行在 QuickJS（Android，32 MiB 堆上限）/ JSC（iOS）沙箱，支持 `host.cache` 16 MiB LRU、国密 `sm3`、批量 `AES-CTR`、回环流代理 `proxy()` 及 Layer 2 声明式 2D 页面（`renderSurface` / `onAction`） |

> 完整单文件契约见 [docs/llms-full.txt](docs/llms-full.txt)，精简入口见 [docs/llms.txt](docs/llms.txt)，AI 开发技能见 [skills/wowgallery-plugin-dev/SKILL.md](skills/wowgallery-plugin-dev/SKILL.md)。

## 插件清单（按大类分组）

[下载最新 Android 正式版](https://github.com/MUSH2077/wowgallery-app/releases/latest)，在 **Assets（附件）** 中选择 `arm64-v8a` 或 `armeabi-v7a`（仅支持 32 位 ARM 的设备）。宿主内置本机图库、WebDAV 和 SMB。

在宿主设置的插件管理页主动启用[团队签名目录](https://github.com/MUSH2077/wowgallery-plugin-repo)，按需确认安装。下表对应[源码清单](plugins/catalog.json)，实际可安装的插件以签名目录为准。请勿用本仓地址订阅。

### 在线内容源（7 个）

| 插件 | 核心能力 | 审核资料 |
| --- | --- | --- |
| [Bilibili](plugins/bilibili/) | 视频浏览与播放（DASH / MP4 回退）、弹幕/字幕/空降、扫码与 WebView 登录、评论传图与互动、关注分组 | [声明](plugins/bilibili/manifest.json) · [来源](provenance/bilibili.md) |
| [Pixiv](plugins/pixiv/) | 插画/漫画浏览、WebView PKCE 登录、Ugoira 动图元数据、公开合集、系列追更、特辑与镜像域名槽位 | [声明](plugins/pixiv/manifest.json) · [来源](provenance/pixiv.md) |
| [Danbooru](plugins/danbooru/) | 标签查询、图池、父子作品、Wiki/注记、三态投票、引用回复、账号黑名单本地编译与跨站作者发现 | [声明](plugins/danbooru/manifest.json) · [来源](provenance/danbooru.md) |
| [JMComic](plugins/jmcomic/) | 漫画搜索、章节阅读与只读评论 | [声明](plugins/jmcomic/manifest.json) · [来源](provenance/jmcomic.md) |
| [PikaPika](plugins/pikapika/) | 漫画分类、章节阅读与只读评论。访问需要相应授权 | [声明](plugins/pikapika/manifest.json) · [来源](provenance/pikapika.md) |
| [E-Hentai](plugins/e-hentai/) | 画廊搜索、分页阅读与只读评论 | [声明](plugins/e-hentai/manifest.json) · [来源](provenance/e-hentai.md) |
| [Wallpaper Engine](plugins/wallpaper-engine/) | Steam 创意工坊浏览与搜索。下载需要支持 SDK 1.25.0 的宿主和拥有该产品的 Steam 账号 | [声明](plugins/wallpaper-engine/manifest.json) · [来源](provenance/wallpaper-engine.md) |

支持来源外观预设的宿主会在没有手动设置时采用插件的浏览建议。哔哩哔哩默认双列，显示标题、作者、播放量、弹幕数和视频时长。评论数和发布日期可在卡片编辑器开启。Pixiv 使用双列插画流，Danbooru 以图片为主，漫画优先展示完整封面和标题，壁纸显示预览和名称。旧版宿主会忽略不认识的外观选项。

### 以图搜图引擎（7 个）

| 插件 | 识别方向与特点 | 状态 | 审核资料 |
| --- | --- | --- | --- |
| [AnimeTrace](plugins/animetrace/) | 动漫角色与作品识别，支持模型选择与预检 | 已验证 | [声明](plugins/animetrace/manifest.json) · [来源](provenance/animetrace.md) |
| [trace.moe](plugins/tracemoe/) | 动画截帧定位集数与时间点，支持去黑边双查 | 已验证 | [声明](plugins/tracemoe/manifest.json) · [来源](provenance/tracemoe.md) |
| [SauceNAO](plugins/saucenao/) | 插画出处反查，可选网页或个人 API Key | 已验证 | [声明](plugins/saucenao/manifest.json) · [来源](provenance/saucenao.md) |
| [IQDB](plugins/iqdb/) | 网页表单相似图匹配（支持排队上传响应） | 待验收 | [声明](plugins/iqdb/manifest.json) · [来源](provenance/iqdb.md) |
| [TinEye](plugins/tineye/) | 个人 API Key 全网反查图片 | 待验收 | [声明](plugins/tineye/manifest.json) · [来源](provenance/tineye.md) |
| [Lenso](plugins/lenso/) | 查找重复、相似与相关图片（支持内联缩略图） | 待验收 | [声明](plugins/lenso/manifest.json) · [来源](provenance/lenso.md) |
| [Yandex](plugins/yandex/) | 个人云项目按图搜索（支持有界分页） | 待验收 | [声明](plugins/yandex/manifest.json) · [来源](provenance/yandex.md) |

搜图会向所选外部服务发送图片，提交前请确认接收方与使用权限；TinEye 与 Lenso 在翻页时会再次提交图片。请勿将个人凭据写入源码或测试样例。

## 快速开发你的第一个插件

### Track A · `js-0.1` 插件（QuickJS / JSC，零依赖 Node 20+ CLI）

使用 [tooling/js-sdk](tooling/js-sdk/) 与 [templates/js-0.1/](templates/js-0.1/) 官方模板（`data-only-gallery`、`declarative-surface-source`、`video-proxy-protocol`、`web-auth-source`）：

```sh
cd tooling/js-sdk
npm run create -- --template declarative-surface-source \
  --id org.example.mysrc --name "My Source" \
  --origin https://api.example.com --out ../../.tmp/my-src
npm run validate -- ../../.tmp/my-src
npm run smoke -- ../../.tmp/my-src --query=demo --surface=home
npm run pack -- ../../.tmp/my-src
```

### Track B · Dart 插件（`d4rt` 传统源码仓流程）

[从 Fork 到 PR](CONTRIBUTING.md#first-plugin) · [四个模板文件](examples/minimal/) · [在真实宿主中测试](CONTRIBUTING.md#host-smoke)

只需本仓和 [.flutter-version](.flutter-version) 指定的 Flutter 所带 Dart。在仓库根目录运行以下命令。首次获取依赖后，样例离线运行，不需要设备、账号或发布密钥。

```sh
dart pub get --enforce-lockfile
dart scripts/check_example.dart
```

看到 `Still water` 表示声明、列表、详情和错误路径通过。检查在临时目录运行。要开始写自己的内容插件，在短分支执行 `dart scripts/create_plugin.dart river-art`，把 `river-art` 换成未使用的 ID。命令会生成 `plugins/river-art/` 并登记到源码清单。样例本身不会出现在已发布插件中。

## 本地验证

修改输入后运行 `dart scripts/build_source_plugins.dart`，检查生成差异并提交预期文件。接着在干净的分支上运行以下检查。发布回归使用一次性测试密钥。

```sh
dart pub get --enforce-lockfile
python -I scripts/check_sdk_snapshot.py
dart scripts/check_example.dart
dart scripts/build_source_plugins.dart --check
dart scripts/catalog_contract.dart
dart scripts/check_release.dart
dart scripts/check_admission.dart
dart analyze scripts
git diff --exit-code
```

如修改了 `tooling/js-sdk/`、`schemas/`、`sdk/` 或 `templates/js-0.1/`，同时在 `tooling/js-sdk/` 下运行 `npm test`。

## 审核与分发

修改插件前先确认必要权限、域名、SDK 范围、认证与数据流，修改生成输入后递增该插件版本。禁止在源码或产物中加入共享密钥。团队仓只分发经过复核的插件，用户可另行添加自建仓。

> [!IMPORTANT]
> 每次插件目录、SDK 或运行时的重大更新时，须按需同步复核并更新 `README.md`、`README.en.md` 与 `docs/assets/` 可视化资源。详见[贡献指南](CONTRIBUTING.md)与[独立发布流程](RELEASE.md)。

<details>
<summary>展开维护者迁移、按模式审核与同版本复用规则</summary>

维护者请按[独立发布流程](RELEASE.md)完成签名和回读。

- 旧目录迁移保留签名代次、历史版本及回退包。缩减范围按 [L3](scripts/distribution/POLICY.md) 单独审核，由一名维护者核实迁移和恢复证据后决定。空清单不得签发。
- 团队分发逐一核对每种运行模式下的能力、权限和验收证据。未审核的自动回退、上传或写操作会阻止整个包进入签名目录。维护者可在隔离复核副本运行 `dart scripts/release_admission.dart --coverage` 查看缺项。
- 同版本升级目录时会验签旧包，逐字节核对清单和入口源码后沿用原包。请保留上一代目录及回退包。

</details>

原创部分采用 [Apache-2.0](LICENSE)。请查看[署名](NOTICE)、[贡献要求](CONTRIBUTING.md)与[安全说明](SECURITY.md)。公开主线接受短分支 PR，源码合并、平台接入、团队分发和用户启用分别确认。

## Star 趋势

[![MUSH2077/wowgallery-plugins · GitHub Star History](https://api.star-history.com/svg?repos=MUSH2077/wowgallery-plugins&type=Date)](https://www.star-history.com/#MUSH2077/wowgallery-plugins&Date)
