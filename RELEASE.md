# Independent publication / 站点插件独立发布

公开 main 是站点源码的唯一开发主线。需要复核时，从指定公开提交建立一次性隔离副本，仅在该副本加入受限的历史索引、准入记录和所需证据。禁止把私有分支、历史、审核记录或旧包整体转为公开。原有首发工具、锁与审批继续绑定旧输入，不得沿用到新提交。新投放需另行决定并满足[分级复核要求](CONTRIBUTING.md)。

Develop against public main. Build, analyze and test from a public checkout.
For a delivery review, start an isolated checkout at the exact public revision
and supply the required restricted evidence there. Never publish the evidence
or the checkout wholesale. Changes to the scaffold invalidate earlier
inventory approvals. A staged export is a verification input only. Keep retired requests and ledgers frozen. Never reuse a prior approval.
See the [tiered delivery policy](scripts/distribution/POLICY.md).

## 何时投放 / When to distribute

日常插件开发按源码契约更新版本、推送和合并，复核主线 CI 后收尾。仅在所有者明确要求本批插件投放后，按[审核规则](scripts/distribution/POLICY.md)逐项确认签名和发布。独立按需更新，无须随宿主发版。每次推送包或索引前，工具使用 GitHub CLI 只读核对每项准入记录的公开 `sourceCommit` 已通过主线验证。私有复核提交不作为公开 CI 的查询依据。投放后核对索引、可下载包和两仓双语说明。每次插件目录、SDK 或运行时的重大更新时，须按需复核并更新 `README.md` 与 `README.en.md`（插件清单、SDK/运行时亮点、`docs/assets/` 可视化资源与订阅说明）。

Stop after verifying the source merge. Distribute plugins independently and only when the project owner explicitly requests the selected delivery. Keep the owner request private. Before pushing packages or the index, the tool checks the main push for every reviewed public source commit. After activation, verify the index, packages and both projects' download and subscription instructions. For major plugin catalog, SDK, or runtime updates, review and update both `README.md` and `README.en.md` (plugin inventory, SDK/runtime highlights, `docs/assets/` visuals, and subscription guidance) as needed.

## Review and stage

Run the README checks. From the isolated review root run

```sh
dart scripts/release_admission.dart --inventory
dart scripts/release_admission.dart --coverage
dart scripts/release_admission.dart --plan
dart scripts/release_admission.dart --stage <new-outside-directory>
```

The inventory prints proposed hashes only. Review the actual changes, ownership, upstream revisions, reuse, licenses, service terms and privacy. Keep source notes under `provenance/<id>.md`. Review the shared file list and hash separately. Never promote a proposal automatically. A maintainer records the technical selection in private `review/admission.json`. Use L3 for new services, sensitive capabilities and reductions. L4 release-process changes require the owner's decision, AI technical review and automated verification. Selection grants no permission to sign or publish. Never commit credentials, real samples or private correspondence.

Schema 2 uses channel `wowgallery.sites`, a `scaffoldSha256` for common files and an array called `plugins`. Each row has an id, source and distribution decision. Valid decisions are approved, hold and paused. Missing rows default to hold. An approved source needs version, ordered files, inputsSha256 from the inventory, provenance, reviewer, reviewedOn (UTC calendar date), and revision (full Git hash of the reviewed implementation). The fingerprint covers file paths and bytes, including generated files, the optional source note and used helper modules. Keep shared approval and plugin approval separate.

### 按模式审核 / Mode review

用 `--coverage` 查看各模式的已审能力、缺项和服务状态。任何模式缺证据都不能签发整个包。源码审核可以先通过，局部审核不会禁用运行分支或自动放行。把无密钥、有密钥、自动选择、网页回退和有不同上传或计费行为的参数组合分别列出。若要分发精简版，必须另建只含所选功能的版本，验证旧配置也无法触发已排除的路径，重新审查源码、权限、版本与升级兼容性。

1. Capture each reachable operation and data path against the exact entry and manifest in a controlled interpreter. Include credential states, automatic fallbacks, configuration branches, extra recipients, retry behavior and billable pagination. Review the resulting list against the source. A declaration cannot prove dynamic branch coverage by itself.
2. Keep `review/surfaces/<id>.json` private. Its schema 1 contains `id`, `version`, `inputsSha256`, the exact manifest arrays `domains`, `permissions`, `requiredHostCapabilities` and nonempty `modes`. Each mode has a unique `id`, a human-readable `condition`, boolean `requiresLive` and unique `capabilities` including all executable operations and separately audited effects. Each image service mode must include `imageSearch`. Use exact names, never a wildcard. Bind the SHA-256 of this file as `surfaceSha256` on the plugin row. Do not store a credential, user file, raw request or account identifier in this evidence.
3. For each approved subset within **one** mode, write a private schema 1 JSON receipt. Include `channel`, `id`, `version`, `inputsSha256`, `scaffoldSha256`, `surfaceSha256`, `implementationRevision` matching the private source review and `sourceCommit` identifying the independent source revision. Check the exported source against that revision. Include `mode`, a nonempty `capabilities` array, `decision` set to `approved`, `outcome` set to `passed`, `verification` set to `live` or `offline`, `reviewer`, UTC dates `reviewedOn` and `expiresOn`, plus references in `terms`, `privacy` and `tests`. Check usage limits, age, fees, retention, consent, withdrawal and failure paths as applicable. Image services require a verified manifest with a valid past or current date and live evidence for every mode. A queued result, offline replay or rate limit does not qualify. Other modes marked `requiresLive` also require live evidence.
4. Store each receipt as `review/evidence/<sha256>.json` using the lowercase digest of its exact file bytes. Reference these digests in the plugin row's `modeReceipts` array. Missing, duplicate, expired, changed or unknown grants prevent selection. All grants must name the same independent revision. Held reviews do not ship. Correct invalid evidence reported by `--coverage` before requesting approval.
5. A distribution decision of `approved` additionally requires a `release` object. Bind it to `channel`, `inputsSha256`, `scaffoldSha256`, `surfaceSha256`, `sourceCommit`, `reviewer`, `reviewedOn`, `expiresOn`, `terms`, `privacy`, `tests` and `receiptsSha256`. The last field hashes the UTF-8 bytes of Dart's `jsonEncode(modeReceipts)` in review order. No receipt may postdate the final review or expire before the release approval. A former free-text `modes` field is rejected. Schema 1 admission policies can export reviewed source only. The checker validates scopes, dates and file digests. Reviewers verify the underlying evidence, source identity and current service rules.

A changed package requires a fresh check before the protected signer reads any team key. Publication remains a separate decision. Never put the private policy, evidence or integration history into the source checkout.

Compare `source/` against the reviewed public revision before staging. Rebuild it with the locked SDK and dependencies. Verify the file inventory and notices before considering a separate publication. Do not upload the enclosing directory, private Git history or review records. Keep the local decision report private. A non-empty distribution yields `signing/plugins/` with only the ordered catalog and per-ID manifest, generated script and localization. It contains no key, lock or index. An empty distribution produces no signing directory and stops the release flow. A missing approval never authorizes removal from a previous channel.

## Release a reviewed upgrade

请先阅读[单维护者发行规则](scripts/distribution/POLICY.md)。站点仓仅操作站点身份。常规更新按 L2 确认，首次公开、目录迁移、用户数据外发和授权变化须按 L3 逐项复核。发行工具变更由所有者决定，经 AI 技术复审和自动验证。换钥、扩权和不可逆操作单独决定。任何历史放行决定均不能用于新的输入。

Verify the previous distribution with `dart scripts/verify_repository.dart <distribution>` and compare the raw index digest with the trusted continuity record. Keep the vault and evidence off CI. For a normal successor use a fresh staging path outside both repositories.

```powershell
$preflight = @{
  Distribution = $distribution
  Stage = $stage
  Dart = $dart
  ExpectedIndex = $previousDigest
}
./scripts/distribution/publish_catalog.ps1 @preflight -Review $signingReview
# Only after a decision for sign-sites, repeat with the confirmed digest
./scripts/distribution/publish_catalog.ps1 @preflight -Review $signingReview -ConfirmRequest $signRequest
$selected = "$stage.inputs/signing/plugins"
dart scripts/verify_repository.dart $stage --source-root $selected
dart scripts/plugin_release_lock.dart --source-root $selected --distribution $stage --proposal
```

The default run stages the predecessor, its frozen copy at `<stage>.before` and the reviewed projection at `<stage>.inputs`. It only previews the signing request. Confirm the exact sign-sites request to sign locally once. Compare the proposal with the previous inventory. Review generation, payload, publisher, SDK limits, permissions, versions, domains and digests. Commit the exact approved subset lock in the private review checkout and recheck without `--proposal`. Keep the full integration lock separate. Do not change the signed stage.

Exercise updates, user decisions, failure and rollback on loopback. Use the same paths with `-Publish -Review $deliveryReview` to preview a separate publish-sites request. Only after the owner approves that request, add `-ConfirmRequest $publishRequest`. Publication uses the staged signed bytes, never the signing key. The tool checks the remote, sends only immutable packages, verifies anonymous readback, then advances the index and rechecks the result. Stop on any failure and reconcile before requesting a new decision. Never force-push or automatically repeat signing.

The publication preview pins the distribution head. Use an isolated checkout without custom push hooks. An ephemeral pre-push check requires the exact parent advertised by the remote, a single fast-forward step and an unexpired decision. Keep the review window within the earliest applicable evidence deadline. On drift or withdrawal, stop and reconcile before preparing a new decision.

## 旧目录兼容迁移 / Signed catalog continuity

私有的 `review/continuity.json` 固定上一份已核验索引的原始摘要、代次、发布者指纹及逐项版本与包摘要。团队站点发布者已有历史，禁止重新从第 1 代开始。更换 URL 不会重置客户端的代次记录。普通更新继续要求保留全部 ID。任何范围缩减都要单独审核，并且只能在独立的新目录中演练。P 为空时保留原目录，禁止签发空索引。

Keep every original signed snapshot and immutable package in restricted storage. Recheck each index and its referenced packages with `verify_repository.dart`, including earlier generations that cover rollback files. Compare against known receipts. Record subscribers, channel URLs, historical branches, release attachments, direct links, notification and recovery plans. If external history is unknown, freeze activation. Never point a public branch at a private checkout. Never reset client preferences, replace existing installs with stubs or change bytes under the same version.

Use these **read-only** checks from the isolated review checkout. The plan contains no approval. An empty P has no next generation and no archive operation.

```sh
dart scripts/catalog_transition.dart --plan <previous-directory>
```

With a nonempty P and a reduced listing, record a separate L3 decision on the exact migration plan. A separate private `review/migration.json` must contain the unchanged plan in `transition`, decision `approved`, reviewer, reviewedOn, expiresOn, archiveReceipt, channelHistory, clientEvidence and notification. Use UTC calendar dates and verifiable references. Reconfirm package rights for every retained or reintroduced item. A change to the predecessor, policy, ordered package selection or archive list requires another decision. The tool checks structure and binding. The reviewer confirms the evidence.

Build the projections with `--stage`. Use the following preflight with a fresh, nonexistent candidate directory outside the source, previous repository and input projections. The migration path has no network or publish mode.

```powershell
$selected = "$inputs/signing/plugins"
dart scripts/catalog_transition.dart --check-migration $previous $selected $candidate
```

Only in a separately authorized signing session, use `sign_catalog.ps1` with `-Role sites -MigrationFrom $previous -Source $selected -Output $candidate -Dart $dart -Packages .dart_tool/package_config.json -Review $migrationReview` for a preview. Add `-ConfirmRequest` with the approved migrate-sites digest only after checking the plan. The signer checks the same decision, builds a sibling temporary directory, verifies it, then renames it. The candidate contains just the new signed index and selected packages. It contains no Git history, old index or unlisted packages. The old checkout remains intact. Review the distribution lock as for a normal upgrade.

```powershell
dart scripts/catalog_transition.dart --verify-migration $previous $selected $candidate
```

This command prints the **next private receipt proposal**. Use `--verify-upgrade` for an ordinary successor. The new signed payload includes an opaque digest of the cumulative version and package floors. The private receipt retains the full history of highest versions, even when IDs leave the listing. The existing schema and package format are unchanged. Compare the proposal independently. Advance the private receipt only after authorized activation and verified readback. Never reuse a generation for a different public listing. A failure after activation requires a forward generation.

Before activation, test the original and candidate snapshots on loopback. Check unchanged installs and grants, disabled items, retained rollback, user-selected subscription, replay rejection and new-install visibility separately. A listing change cannot revoke an installed package. Rights withdrawals or unsafe versions need separate user notice and remediation. A legacy URL must not silently opt users into another service. Switch only after an explicit channel decision, host acceptance, package readback and separate authorization. Never copy private history into the destination to make an upgrade work.

## Unchanged versions / 同版本包

A ZIP encoder update can change timestamps without changing the plugin. Keep the signed predecessor intact. For each unchanged version the tool verifies the indexed path, digest, publisher signature and two files against the normalized source snapshot. It retains the original archive in place, or copies its verified bytes during migration. Missing or damaged packages require the authentic predecessor. A payload change requires a new version and review. A removed entry remains subject to its historical version floor.

ZIP 编码器升级可能改变时间戳。请保留完整的上一代签名目录。同版本包须通过路径、摘要、发布者签名校验，清单和入口源码也须与规范化后的审核快照逐字节一致。原地升级会保留原包，迁移则复制已验证的原始字节。缺包或损坏时需恢复可信原件，内容变化时需升版重审。已撤下条目仍受历史版本下限约束。


## First activation / 首次开放

The normal publisher requires a verified existing main and index. It cannot bootstrap a channel or change visibility. For a fresh destination, use the separately reviewed controlled first-delivery procedure. Treat opening visibility, exposing the package and activating the index as explicit steps in the L3 request. Bind the repository ID, empty starting state, immutable package and index, generation, publisher, host, exact commits, execution window and recovery plan. Check the window and withdrawal before each step. A new decision is required after interruption. Never infer delivery consent from an issue, a signing receipt or a successful rehearsal.

首次开放使用独立受控入口，常规更新不能代替。L3 要求所有者在专项证据完整时决定明确列出的操作。公开仓库、写入包和激活目录均须事先列明。先匿名直读核对包，再写索引并回读验签。读到新代次的客户端不能靠退订回到旧镜像。失败立即停止，先核对真实进度。保留历史下限，另审后续记录。首发不授予以后更新权限。
