# WowGallery 站点插件

[English](README.en.md)

**当前仅提供源码，团队签名目录尚未开放。** 本仓不能直接作为订阅地址。请使用测试数据运行本地检查，无需站点账号或签名私钥。

本仓由 WowGallery 团队维护。当前检出的源码范围见 [catalog.json](plugins/catalog.json)，各插件独立升版。基础插件随宿主交付。公开源码和团队签名分发分别审核，源码目录中的插件可能尚未分发或通过在线验收。已审版本的出处见 [provenance](provenance/)。

## 本地验证

使用 `.flutter-version` 指定的 Flutter 所带 Dart SDK，从仓库根目录运行以下命令。

```sh
dart pub get --enforce-lockfile
dart scripts/build_source_plugins.dart
dart scripts/catalog_contract.dart
dart scripts/check_release.dart
dart scripts/check_admission.dart
dart analyze scripts
git diff --exit-code
```

修改插件前先确认必要权限、域名、SDK 范围、认证与数据流，修改生成输入后递增该插件版本。禁止在源码或产物中加入共享密钥。团队仓只分发经过复核的插件。用户可另行添加自建仓。搜图可能向所选服务发送图片，使用前核对内容限制、授权和隐私条款。

维护者请按[独立发布流程](RELEASE.md)完成签名和回读。原创部分采用 [Apache-2.0](LICENSE)。请查看[署名](NOTICE)、[贡献要求](CONTRIBUTING.md)与[安全说明](SECURITY.md)。

新增插件和升级前请查阅[声明式接入与版本兼容](PLUGIN_CONTRACT.md)。

旧目录迁移保留签名代次、历史版本及回退包。缩减范围需另行批准，空清单不得签发。详见[迁移流程](RELEASE.md)。

团队分发逐一核对每种运行模式下的能力、权限和验收证据。未审核的自动回退、上传或写操作会阻止整个包进入签名目录。维护者可在私有集成副本运行 `dart scripts/release_admission.dart --coverage` 查看缺项。详见[审核流程](RELEASE.md)。

同版本升级目录时会验签旧包，逐字节核对清单和入口源码后沿用原包。请保留上一代目录及回退包。
