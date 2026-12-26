<p align="center">
  <a href="https://github.com/MUSH2077/wowgallery-app"><img src="https://raw.githubusercontent.com/MUSH2077/wowgallery-app/main/client/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="108" height="108" alt="WowGallery"></a>
</p>
<h1 align="center">WowGallery 站点插件</h1>
<p align="center">浏览插画、视频与图站，或用图片查找出处。这里提供站点插件源码和开发工具。</p>
<p align="center">
  <a href="PLUGIN_CONTRACT.md"><img alt="Dart" src="https://img.shields.io/badge/Plugin%20SDK-1.x-1464e5"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugin-repo"><img alt="Signed catalog" src="https://img.shields.io/badge/Catalog-Signed-365288"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugins/actions/workflows/verify.yml"><img alt="Verify" src="https://img.shields.io/github/actions/workflow/status/MUSH2077/wowgallery-plugins/verify.yml?branch=main&amp;label=Verify"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache--2.0-2673c9"></a>
</p>
<p align="center"><a href="https://github.com/MUSH2077/wowgallery-app/releases/latest"><strong>下载最新正式版</strong></a> &nbsp;·&nbsp; <a href="plugins/catalog.json"><strong>源码清单</strong></a> &nbsp;·&nbsp; <a href="PLUGIN_CONTRACT.md"><strong>接入规范</strong></a></p>
<p align="center"><b>简体中文</b> · <a href="README.en.md">English</a></p>

## 按用途找插件

[下载最新 Android 正式版](https://github.com/MUSH2077/wowgallery-app/releases/latest)，在 **Assets（附件）** 中选择 `arm64-v8a` 或 `armeabi-v7a`（仅支持 32 位 ARM 的设备）。宿主内置本机图库、WebDAV 和 SMB。

在宿主设置的插件管理页主动启用[团队签名目录](https://github.com/MUSH2077/wowgallery-plugin-repo)，按需确认安装。下表是[源码清单](plugins/catalog.json)，实际可安装的插件以签名目录为准。请勿用本仓地址订阅。

| 插件 | 能力 | 审核资料 |
| --- | --- | --- |
| [Danbooru](plugins/danbooru/) | 图站浏览、标签、收藏和下载 | [声明](plugins/danbooru/manifest.json) · [来源](provenance/danbooru.md) |
| [AnimeTrace](plugins/animetrace/) | 识别角色与作品，支持选择模型 | [声明](plugins/animetrace/manifest.json) · [来源](provenance/animetrace.md) |
| [trace.moe](plugins/tracemoe/) | 从动画截图定位集数和时间点 | [声明](plugins/tracemoe/manifest.json) · [来源](provenance/tracemoe.md) |
| [SauceNAO](plugins/saucenao/) | 查找图片出处，可选网页或个人 API | [声明](plugins/saucenao/manifest.json) · [来源](provenance/saucenao.md) |
| [IQDB](plugins/iqdb/) | 通过网页表单匹配相似图片 | [声明](plugins/iqdb/manifest.json) · [来源](provenance/iqdb.md) |
| [TinEye](plugins/tineye/) | 使用个人 API 密钥反查图片 | [声明](plugins/tineye/manifest.json) · [来源](provenance/tineye.md) |
| [Lenso](plugins/lenso/) | 查找重复、相似和相关图片 | [声明](plugins/lenso/manifest.json) · [来源](provenance/lenso.md) |
| [Yandex](plugins/yandex/) | 使用个人云项目按图搜索 | [声明](plugins/yandex/manifest.json) · [来源](provenance/yandex.md) |
| [Danbooru Read](plugins/danbooru-read/) | 只读浏览公开图像 | [声明](plugins/danbooru-read/manifest.json) · [来源](provenance/danbooru-read.md) |
| [Pixiv Web](plugins/pixiv-web/) | 通过网页浏览插画、排行和作者 | [声明](plugins/pixiv-web/manifest.json) · [来源](provenance/pixiv-web.md) |
| [Pixiv](plugins/pixiv/) | 浏览插画与作者作品 | [声明](plugins/pixiv/manifest.json) · [来源](provenance/pixiv.md) |
| [Bilibili](plugins/bilibili/) | 浏览与播放视频 | [声明](plugins/bilibili/manifest.json) · [来源](provenance/bilibili.md) |

搜图可能向外部服务发送所选图片，请先确认接收方和图片使用权限。TinEye 与 Lenso 在翻页时会再次提交图片。请勿将个人凭据写入源码或测试样例。

## 第一个插件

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

## 审核与分发

修改插件前先确认必要权限、域名、SDK 范围、认证与数据流，修改生成输入后递增该插件版本。禁止在源码或产物中加入共享密钥。团队仓只分发经过复核的插件。用户可另行添加自建仓。搜图可能向所选服务发送图片，使用前核对内容限制、授权和隐私条款。

维护者请按[独立发布流程](RELEASE.md)完成签名和回读。原创部分采用 [Apache-2.0](LICENSE)。请查看[署名](NOTICE)、[贡献要求](CONTRIBUTING.md)与[安全说明](SECURITY.md)。

旧目录迁移保留签名代次、历史版本及回退包。缩减范围按 [L3](scripts/distribution/POLICY.md) 单独审核，由一名维护者核实迁移和恢复证据后决定。空清单不得签发。详见[迁移流程](RELEASE.md)。

团队分发逐一核对每种运行模式下的能力、权限和验收证据。未审核的自动回退、上传或写操作会阻止整个包进入签名目录。维护者可在隔离复核副本运行 `dart scripts/release_admission.dart --coverage` 查看缺项。详见[审核流程](RELEASE.md)。

同版本升级目录时会验签旧包，逐字节核对清单和入口源码后沿用原包。请保留上一代目录及回退包。

公开主线接受短分支 PR。源码合并、平台接入、团队分发和用户启用分别确认。参见[开发与发布边界](CONTRIBUTING.md)。

## Star 趋势

[![MUSH2077/wowgallery-plugins · GitHub Star History](https://api.star-history.com/svg?repos=MUSH2077/wowgallery-plugins&type=Date)](https://www.star-history.com/#MUSH2077/wowgallery-plugins&Date)
