<p align="center">
  <a href="https://github.com/MUSH2077/wowgallery-app"><img src="https://raw.githubusercontent.com/MUSH2077/wowgallery-app/v0.2.0/client/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="108" height="108" alt="WowGallery"></a>
</p>
<h1 align="center">WowGallery 站点插件</h1>
<p align="center">一个图站、七个搜图引擎。查看它们如何用 Dart 接入 WowGallery。</p>
<p align="center">
  <a href="PLUGIN_CONTRACT.md"><img alt="Dart" src="https://img.shields.io/badge/Plugin%20SDK-1.x-1464e5"></a>
  <a href="RELEASE.md"><img alt="Source only" src="https://img.shields.io/badge/Distribution-Source%20only-365288"></a>
  <a href="https://github.com/MUSH2077/wowgallery-plugins/actions/workflows/verify.yml"><img alt="Verify" src="https://img.shields.io/github/actions/workflow/status/MUSH2077/wowgallery-plugins/verify.yml?branch=main&amp;label=Verify"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache--2.0-2673c9"></a>
</p>
<p align="center"><a href="https://github.com/MUSH2077/wowgallery-app/releases/tag/v0.2.0"><strong>下载宿主</strong></a> &nbsp;·&nbsp; <a href="plugins/catalog.json"><strong>源码清单</strong></a> &nbsp;·&nbsp; <a href="PLUGIN_CONTRACT.md"><strong>接入规范</strong></a></p>
<p align="center"><b>简体中文</b> · <a href="README.en.md">English</a></p>

## 按用途找插件

想直接使用 Android 图库？[下载正式宿主](https://github.com/MUSH2077/wowgallery-app/releases/tag/v0.2.0)，内置本机图库、WebDAV 和 SMB。下表列出可供开发者查看的站点插件源码。

> [!NOTE]
> 团队签名目录尚未开放。本仓地址无法用于订阅。每个插件独立升版，源码公开、在线服务验收与签名分发分别审核。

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

搜图可能向外部服务发送所选图片，请先确认接收方和图片使用权限。TinEye 与 Lenso 在翻页时会再次提交图片。请勿将个人凭据写入源码或测试样例。

## 本地验证

使用 [.flutter-version](.flutter-version) 指定的 Flutter 所带 Dart SDK，从仓库根目录运行以下命令。本地检查使用测试数据，无需登录站点或提供签名私钥。

```sh
dart pub get --enforce-lockfile
dart scripts/build_source_plugins.dart
dart scripts/catalog_contract.dart
dart scripts/check_release.dart
dart scripts/check_admission.dart
dart analyze scripts
git diff --exit-code
```

## 审核与分发

修改插件前先确认必要权限、域名、SDK 范围、认证与数据流，修改生成输入后递增该插件版本。禁止在源码或产物中加入共享密钥。团队仓只分发经过复核的插件。用户可另行添加自建仓。搜图可能向所选服务发送图片，使用前核对内容限制、授权和隐私条款。

维护者请按[独立发布流程](RELEASE.md)完成签名和回读。原创部分采用 [Apache-2.0](LICENSE)。请查看[署名](NOTICE)、[贡献要求](CONTRIBUTING.md)与[安全说明](SECURITY.md)。

旧目录迁移保留签名代次、历史版本及回退包。缩减范围需另行批准，空清单不得签发。详见[迁移流程](RELEASE.md)。

团队分发逐一核对每种运行模式下的能力、权限和验收证据。未审核的自动回退、上传或写操作会阻止整个包进入签名目录。维护者可在隔离复核副本运行 `dart scripts/release_admission.dart --coverage` 查看缺项。详见[审核流程](RELEASE.md)。

同版本升级目录时会验签旧包，逐字节核对清单和入口源码后沿用原包。请保留上一代目录及回退包。

公开主线接受短分支 PR。源码合并、平台接入、团队分发和用户启用分别确认。参见[开发与发布边界](CONTRIBUTING.md)。

## Star 趋势

[![MUSH2077/wowgallery-plugins · GitHub Star History](https://api.star-history.com/svg?repos=MUSH2077/wowgallery-plugins&type=Date)](https://www.star-history.com/#MUSH2077/wowgallery-plugins&Date)
