# Contributing

<a id="first-plugin"></a>
## 从 Fork 到第一个插件 / Your first plugin

在 GitHub 上 Fork 本仓，将 `YOUR_ACCOUNT` 替换成用户名。使用 [.flutter-version](.flutter-version) 中 Flutter 所带的 Dart 和 Python 3.11+。首次尝试只需要本仓。以下命令在个人分支创建零权限的离线内容源。

Fork this repository on GitHub. Replace `YOUR_ACCOUNT` below. Use Dart from the pinned Flutter SDK and Python 3.11+. This walkthrough creates a zero-permission content source on your branch. The host checkout is optional.

```sh
git clone https://github.com/YOUR_ACCOUNT/wowgallery-plugins.git
cd wowgallery-plugins
git remote add upstream https://github.com/MUSH2077/wowgallery-plugins.git
git fetch upstream main
git switch --no-track -c feat/river-art upstream/main
dart pub get --enforce-lockfile
dart scripts/check_example.dart
dart scripts/create_plugin.dart river-art
dart scripts/build_source_plugins.dart --check
dart scripts/catalog_contract.dart
git status --short
```

预期只有 `plugins/catalog.json` 和 `plugins/river-art/` 发生变化。使用以小写字母开头、最多 64 位的小写字母、数字和连字符作为 ID。重复 ID、保留名和已有目录会被拒绝。模板返回一条名为 `Still water` 的合成作品记录，不请求媒体。

Expect changes only in `plugins/catalog.json` and `plugins/river-art/`. Choose an unused ID of up to 64 lowercase letters, digits and hyphens, starting with a letter. The generator rejects reserved IDs and existing directories. The example returns one synthetic work named `Still water` without fetching media.

| File | 改动位置 / What you own |
| --- | --- |
| [manifest.json](examples/minimal/manifest.json) | 身份、版本、SDK 范围、权限和精确域名。Identity, SDK range, grants and exact domains. |
| [implementation.dart](examples/minimal/implementation.dart) | `describe` 声明入口和操作，`browse` 返回列表，`getWork` 按 ID 读取详情。Advertise only implemented operations. Return a null cursor on the last page. |
| [i18n.json](examples/minimal/i18n.json) | 中英文名称、栏目和错误信息。Keep both languages and stable message keys. |
| [build.json](examples/minimal/build.json) | 有序的同目录输入。Keep an ordered list of local parts. |
| `main.dart` | 由工具生成，连同清单中的 `i18n` 一起提交。Regenerate and commit both outputs. Never edit the entry manually. |

已有能力只改本站点源码。对照[协议](PLUGIN_CONTRACT.md)检查授权域名和声明。搜图引擎使用独立的 `imageSearch` 角色，参考 [AnimeTrace](plugins/animetrace/) 的声明和预检，避免把内容源直接改成上传服务。新增宿主能力先在[宿主仓](https://github.com/MUSH2077/wowgallery-app)讨论兼容方案。

Reuse the [existing contract](PLUGIN_CONTRACT.md) for site-only changes. For an image search provider, review the separate `imageSearch` role and preflight in [AnimeTrace](plugins/animetrace/). Discuss new host primitives upstream before changing SDK snapshots.

<a id="host-smoke"></a>
## 可选的宿主集成测试 / Optional host check

修改示例行为之前运行。将可信的公开宿主检出到同级 `wowgallery-app`，按[开发指南](https://github.com/MUSH2077/wowgallery-app/blob/main/docs/development.md)准备固定的 Flutter 工具链。从插件仓根目录开始，选择一个终端执行。宿主依赖已经准备好时跳过 `flutter pub get`。

Run before customizing the sample. Check out a trusted public host as a sibling named `wowgallery-app` and use the [host toolchain](https://github.com/MUSH2077/wowgallery-app/blob/main/REBUILD.md). Start in the plugin repository. Pick one shell and skip `flutter pub get` if the host is already prepared.

**PowerShell**

```powershell
python -I scripts/check_sdk_snapshot.py --peer ../wowgallery-app
$env:WOWGALLERY_EXAMPLE = (Resolve-Path ./plugins/river-art).Path
$testFile = (Resolve-Path ./examples/host_smoke_test.dart).Path
Push-Location ../wowgallery-app/client
try {
  flutter pub get --enforce-lockfile
  flutter test --no-pub --concurrency=1 "$testFile"
} finally {
  Pop-Location
}
```

**Bash**

```sh
python -I scripts/check_sdk_snapshot.py --peer ../wowgallery-app
export WOWGALLERY_EXAMPLE="$PWD/plugins/river-art"
test_file="$PWD/examples/host_smoke_test.dart"
(cd ../wowgallery-app/client && flutter pub get --enforce-lockfile && flutter test --no-pub --concurrency=1 "$test_file")
```

[宿主测试](examples/host_smoke_test.dart)在临时目录使用模拟偏好设置和内存中的包。它通过真实的 `PluginRuntime` 与 `SourceRegistry` 执行生成入口，检查中文栏目、列表、详情、缺失 ID 和角色越界。只对已审查的本地代码运行。无需修改宿主、连接手机、构建 APK 或签名。

The [host test](examples/host_smoke_test.dart) runs the generated entry through the actual interpreter and registry with mock preferences and an in-memory package. It covers Chinese labels, list, detail, unknown IDs and role rejection. Only run trusted test code. Signed installation, device UI and live services are outside this test.

## 提交前 / Before opening a PR

将示例替换为实际站点，补充合成测试及 `provenance/river-art.md` 中的接口来源、许可、认证和数据去向。修改输入后重新生成，已发布内容变化需升版。只练习时在自己的 Fork 停下，不向上游提交演示站点。

Replace the example with your implementation, add synthetic tests and document provenance, license, authentication and destinations in `provenance/river-art.md`. Bump the version when published content changes. Keep tutorial-only branches in your fork.

```sh
dart scripts/build_source_plugins.dart
git diff --check
git add plugins/catalog.json plugins/river-art provenance/river-art.md
git diff --cached --check
git diff --cached --stat
git commit -m "feat: add river-art content source"
```

检查并加入相应测试，按 [README](README.md) 完成本地验证。运行 `git push -u origin HEAD`，向本仓 `main` 提交 PR 并附脱敏结果。首次 CI 可能需要维护者放行。示例里的 `wowgallery.sites` 仅对应本仓源码审核。独立分发需使用自己的发布者身份、密钥和目录。

Include your tests in the commit. Run [local verification](README.en.md) and push with `git push -u origin HEAD`. Open a PR against upstream `main` with sanitized evidence. A maintainer may need to approve the first CI run. The starter uses `wowgallery.sites` for this source review channel. Independent publishers need their own identity, key and catalog.

## Review checklist

Use a short-lived branch from main and a focused pull request. Explain the user-visible change, affected permissions and compatibility. Add a failing regression test for defects, run the checks in the README, and attach a sanitized summary. Use only synthetic data. Never submit private settings, real accounts, extracted tokens, device captures or build caches.

Original contributions are submitted under Apache-2.0. Record provenance, upstream revision, modifications and licensing for third-party material. Keep copyright and license notices. Service-specific changes must identify their permitted use, hosts, authentication method and data flows. Undocumented credentials and bypasses are unacceptable.

Maintainers review SDK, permissions, signing and CI changes separately. Use the risk rules below for delivery. Untrusted PRs must run read-only without publishing credentials. Merge reviewed work by squash. Use the [security reporting process](SECURITY.md) for sensitive issues.

## 日常开发 / Routine development

从 `main` 开短分支。先验证本地候选。若要求本地人工验收，交付可操作的完整应用并等待确认。获得远端操作授权后再推送、提 PR、处理讨论、通过检查并 squash 合并。复核合入提交和主线 CI 后收尾。按源码协议递增受影响的插件版本。源码版本变化不触发签名、上传或订阅索引换代。每次插件目录、SDK 或运行时的重大更新须按需同步复核并更新 `README.md`、`README.en.md` 与 `docs/assets/` 可视化资源。只有项目所有者明确要求本次发行时，才进入[发行流程](RELEASE.md)。合并、构建、验收、紧急程度和历史授权都不能代替这次要求。

Verify locally first. When owner acceptance is requested, deliver the working application and wait for confirmation. Once authorized, push the short branch, review the PR, squash after checks pass and verify the resulting main commit and CI. Stop there by default. Bump affected plugin versions as required by the source contract. Signing, uploading packages and advancing the catalog remain separate operations. For major plugin catalog, SDK, or runtime updates, review and update `README.md`, `README.en.md`, and `docs/assets/` visuals as needed. Only an explicit request from the project owner for this delivery starts the release process.

## Review policy

Both source repositories use protected main branches. Use a PR, resolve
conversations, pass the up-to-date `verify` check and squash the reviewed
change. Force pushes and branch deletion are disabled. Do not submit
publisher keys or grant a PR access to release credentials.

While there is one maintainer, required GitHub approvals are zero. CODEOWNERS
routes review requests. The [multi-maintainer template](.github/rulesets/stable-main.json)
requires one independent approval and code-owner review. Apply it only when
a second eligible reviewer can approve the affected paths, including changes
authored by the maintainer. Check the live rules after any visibility change.
A source merge never authorizes a release. Each delivery requires verification of its exact inputs and explicit approval.

For an outside contribution, inspect workflow changes before allowing a run.
Verify that the token is read-only, credentials are not persisted and no
publication step can run on a pull request. A third-party action upgrade must
be reviewed against its upstream commit and allowed by full SHA first.

## 开发与发布边界 / Development and release scope

宿主和基础插件在 `wowgallery-app/main` 开发。站点源码在 `wowgallery-plugins/main` 开发。短分支从对应的公开主线创建。私有验证环境只补充受限夹具和复核材料，产品修复回到公开 PR。公开源码、平台接入许可、团队分发、用户启用和每次外发分别决定。源码合并不触发签发、上传、改可见性或自动订阅。

The two public main branches own source development. Work on the host and bundled
plugins in wowgallery-app, and on site plugins in wowgallery-plugins. Apply
restricted fixtures and evidence only to disposable validation checkouts.
Bring product fixes back through a public PR. Source acceptance, platform access,
catalog admission, user activation and delivery each have their own scope.

| 变更 / Change | 所需证据 / Required evidence |
| --- | --- |
| 常规源码 / Routine PR | 单人维护期可自审，检查最终差异、兼容性及持续集成结果。Self-review the final diff, resolve discussions, pass the current verify check and squash. |
| 同权限修复、预览或稳定包 / Routine delivery | 由所有者逐项明确决定，先验证精确输入，再核对输出。Explicit owner approval per operation, with automated validation and a receipt. |
| 新站点、上传、账号写入、扩大权限 / New access or data flow | 逐项核对平台依据、数据去向、用户授权、撤回和测试。Review each integration, consent flow, destination and stop condition separately. |
| 发行流程变更 / Release process changes | 所有者明确决定，AI 复审最终差异，自动验证和演练通过。Owner decision, recorded AI technical review and passing automated checks on the exact revision. |
| 换钥、变更信任根、扩大发布权限、不可逆操作 / Keys, trust roots, broader privileges or irreversible actions | 单独决定并专项复核。Require a separate decision and dedicated review. |

发布记录须绑定仓库、提交、渠道、版本、签名身份、输入摘要、预期附件、期限和失败处置。逐项列出允许的签发、标签、草稿、公开与可见性操作，未列出即停止。输入变化须重审。旧请求不能套用新规则，不得用另一账号冒充第二名审核人。旧授权与新申请分离。按[单维护者分级规则](scripts/distribution/POLICY.md)逐步核对，历史约束只用于历史记录。

Record the repository, commit, channel, version, signing identity, input digests,
expected outputs, expiry, approved actions and recovery plan. Recheck signed
outputs and the destination. Stop on drift, missing evidence or unlisted
actions. Follow the [tiered release procedure](scripts/distribution/POLICY.md).
Do not transfer old approvals. Identify AI reviews accurately. Never manufacture a GitHub approval.

## SDK 1.25.0

The host owns the SDK. Run `python -I scripts/check_sdk_snapshot.py` in
either checkout, optionally adding `--peer PATH` for a local comparison.
CI reads the other public repository at a reviewed commit without executing
its code. Review the SDK package, plugin templates and contract together.
Update the minimum version, capability declarations, compatibility tests,
snapshot fingerprint and pinned peer in coordinated PRs. Stage an approved
peer branch for a protocol change before moving the pin to its merged revision.
Retain earlier compatible packages. Reject unknown required capabilities,
a newer minimum SDK or an invalid signature before activation. New domains
require confirmation and publisher trust remains separate.

宿主维护协议，插件仓锁定版本与摘要。两边 CI 读取固定的对方提交，不运行对方代码。变更时同步检查兼容下限和必需能力，先在宿主验证旧包与新能力拒绝路径，再更新插件仓和固定提交。禁止为通过校验而单独刷新摘要。


<a id="local-retention"></a>
## 复用检查与本地收尾 / Reuse and local retention

每次新增功能先核对现有界面、调用方、测试、共享能力、插件契约、相邻站点及本地在研工作树。在变更说明中列出复用路径，确需新增时说明现有实现不适用的原因。权限、凭据和登录界面归宿主，站点插件只表达协议与业务差异。

```sh
dart ../wowgallery-app/scripts/dev_execution.dart disk-preview --retention .
```

在配置好共享队列的本地工作站运行。报告包含本地路径，只保存在本机。预览检查工作树与本地 main 的历史文件树、索引和工作区状态、占用、链接和构建大小。它不检查全部忽略文件的用途、不删除文件、也不证明验收已经结束。

1. 合并和验收均完成后，交付者核对本地 main 已包含有效改动。squash 可比对整棵树或逐项核对差异。复核实际路径、目录联接、文件归属、用户修改和所有忽略文件。队列暂停、运行、排队、中断或无法核实的通道继续保留。
2. 日常安装包保留当前成功验证版和上一可回滚版。另保留正式备份、固定包、复验基线、未验收包、回执、原始日志、用户数据、密钥和共享缓存。按修订、包名、路径和 SHA-256 核对后记录旧产物退役。对仅由冻结通道持有的提交先建本地归档引用。
3. 只清理本任务已完成的短分支、普通任务工作树、冻结通道和可重建中间产物。保护其他分支、主工作树和在研变更。最后复核工作树登记、可用空间和留存原因。不得据此删除远端分支。

Before adding features, inspect both repositories, tests, SDK and local work in progress. Document reuse and any necessary duplication. The local preview reports historical tree matches and potential blockers. Keep its output private. After merge and acceptance, verify ownership, changes including ignored files, leases, links and rollback evidence. Archive any unique frozen commits locally. Retain current and previous working builds, pins, pending acceptance, backups and receipts. Remove only task-owned, completed branches, worktrees and disposable builds. Recheck registration and space, and record exceptions. Never infer remote deletion authority.
