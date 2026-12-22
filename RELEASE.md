# Independent publication / 站点插件独立发布

公开 main 是站点源码的唯一开发主线。需要复核时，从指定公开提交建立一次性隔离副本，仅在该副本加入受限的历史索引、准入记录和所需证据。禁止把私有分支、历史、审核记录或旧包整体转为公开。原有首发工具、锁与审批继续绑定旧输入，不得沿用到新提交。新投放需另行决定并满足[分级复核要求](CONTRIBUTING.md)。

Develop against public main. Build, analyze and test from a public checkout.
For a delivery review, start an isolated checkout at the exact public revision
and supply the required restricted evidence there. Never publish the evidence
or the checkout wholesale. Changes to the scaffold invalidate earlier
inventory approvals. A staged export is a verification input only. Keep the
previous first-delivery workflow frozen until its replacement is reviewed.

## Review and stage

Run the README checks. From the isolated review root run

```sh
dart scripts/release_admission.dart --inventory
dart scripts/release_admission.dart --coverage
dart scripts/release_admission.dart --plan
dart scripts/release_admission.dart --stage <new-outside-directory>
```

The inventory prints proposed hashes only. Review the actual changes, ownership, upstream revisions, reuse, licenses, service terms and privacy. Keep source notes under `provenance/<id>.md`. Review the shared file list and hash separately. Never promote a proposal automatically. Commit decisions to private `review/admission.json` under independent review. Never commit credentials, real samples or private correspondence.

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

Verify the previous distribution with `dart scripts/verify_repository.dart <distribution>` and compare its index hash with a trusted receipt. Use the team signing account only for an authorized release. Keep the signing workspace and private keys off CI. Choose a fresh path with an existing parent outside both checkouts.

```powershell
./scripts/distribution/publish_catalog.ps1 -Distribution $distribution -Stage $stage -Dart $dart -ExpectedIndex $previousDigest
$selected = "$stage.inputs/signing/plugins"
dart scripts/verify_repository.dart $stage --source-root $selected
dart scripts/plugin_release_lock.dart --source-root $selected --distribution $stage --proposal
```

The default command signs locally. It authenticates the baseline, stages the approved inputs at `<stage>.inputs`, checks removals before key access and binds signing to those bytes. Compare the proposal with the previous reviewed inventory. Independently approve generation, payload, identity, version, hashes, SDK bounds, permissions and domains in private `review/distribution.lock.json`. Recheck without `--proposal`. The full integration baseline continues to use `plugins/release.lock.json` and the existing `--source` comparison. Never substitute the full lock for the reviewed subset.

Exercise signed updates and rollback using the host loopback tests with the previous and candidate catalogs. Keep previous immutable packages and user instances. Only after explicit publication authorization, a fresh invocation with `-Publish` checks the expected remote and branch, uploads immutable packages, verifies anonymous readback, and finally advances the signed index. A failed readback or divergent branch stops the process. Reconcile before retrying. Never force-push.

## 旧目录兼容迁移 / Signed catalog continuity

私有的 `review/continuity.json` 固定上一份已核验索引的原始摘要、代次、发布者指纹及逐项版本与包摘要。团队站点发布者已有历史，禁止重新从第 1 代开始。更换 URL 不会重置客户端的代次记录。普通更新继续要求保留全部 ID。任何范围缩减都要单独审核，并且只能在独立的新目录中演练。P 为空时保留原目录，禁止签发空索引。

Keep every original signed snapshot and immutable package in restricted storage. Recheck each index and its referenced packages with `verify_repository.dart`, including earlier generations that cover rollback files. Compare against known receipts. Record subscribers, channel URLs, historical branches, release attachments, direct links, notification and recovery plans. If external history is unknown, freeze activation. Never point a public branch at a private checkout. Never reset client preferences, replace existing installs with stubs or change bytes under the same version.

Use these **read-only** checks from the isolated review checkout. The plan contains no approval. An empty P has no next generation and no archive operation.

```sh
dart scripts/catalog_transition.dart --plan <previous-directory>
```

With a nonempty P and a reduced listing, review the exact plan independently. A separate private `review/migration.json` must contain the unchanged plan in `transition`, decision `approved`, reviewer, reviewedOn, expiresOn, archiveReceipt, channelHistory, clientEvidence and notification. Use UTC calendar dates and verifiable references. Reconfirm package rights for every retained or reintroduced item. A change to the predecessor, policy, ordered package selection or archive list requires another decision. The tool checks structure and binding. The reviewer confirms the evidence.

Build the projections with `--stage`. Use the following preflight with a fresh, nonexistent candidate directory outside the source, previous repository and input projections. The migration path has no network or publish mode.

```powershell
$selected = "$inputs/signing/plugins"
dart scripts/catalog_transition.dart --check-migration $previous $selected $candidate
```

Only in a separately authorized signing session, use `sign_catalog.ps1` with `-Role sites -MigrationFrom $previous -Source $selected -Output $candidate -Dart $dart -Packages .dart_tool/package_config.json`. The signer checks the same decision, builds a sibling temporary directory, verifies it, then renames it. The candidate contains just the new signed index and selected packages. It contains no Git history, old index or unlisted packages. The old checkout remains intact. Review the distribution lock as for a normal upgrade.

```powershell
dart scripts/catalog_transition.dart --verify-migration $previous $selected $candidate
```

This command prints the **next private receipt proposal**. Use `--verify-upgrade` for an ordinary successor. The new signed payload includes an opaque digest of the cumulative version and package floors. The private receipt retains the full history of highest versions, even when IDs leave the listing. The existing schema and package format are unchanged. Compare the proposal independently. Advance the private receipt only after authorized activation and verified readback. Never reuse a generation for a different public listing. A failure after activation requires a forward generation.

Before activation, test the original and candidate snapshots on loopback. Check unchanged installs and grants, disabled items, retained rollback, user-selected subscription, replay rejection and new-install visibility separately. A listing change cannot revoke an installed package. Rights withdrawals or unsafe versions need separate user notice and remediation. A legacy URL must not silently opt users into another service. Switch only after an explicit channel decision, host acceptance, package readback and separate authorization. Never copy private history into the destination to make an upgrade work.

## Unchanged versions / 同版本包

A ZIP encoder update can change timestamps without changing the plugin. Keep the signed predecessor intact. For each unchanged version the tool verifies the indexed path, digest, publisher signature and two files against the normalized source snapshot. It retains the original archive in place, or copies its verified bytes during migration. Missing or damaged packages require the authentic predecessor. A payload change requires a new version and review. A removed entry remains subject to its historical version floor.

ZIP 编码器升级可能改变时间戳。请保留完整的上一代签名目录。同版本包须通过路径、摘要、发布者签名校验，清单和入口源码也须与规范化后的审核快照逐字节一致。原地升级会保留原包，迁移则复制已验证的原始字节。缺包或损坏时需恢复可信原件，内容变化时需升版重审。已撤下条目仍受历史版本下限约束。
