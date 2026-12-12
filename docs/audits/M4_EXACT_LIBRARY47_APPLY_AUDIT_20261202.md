# M4 exact Library47 apply 审计（2026-12-02，2026-12-03 更新）

**状态：RESOLVED_BY_CORE_PIN；exact47 自动化验收通过，发布合并仍 OPEN。M4 exact Library47 metadata apply 已在锁定 Core pin 下完成模拟器与 iPhone 真机八项实测；正式发布签名、真机听觉、公网服务和用户验收为 `NOT_RUN`。**

本文最初回答“在旧 Core pin 下是否存在合法的 iOS-only 修复”。结论是没有；问题属于 Core 的 metadata-apply 集成遗漏。Core 修复分支随后提供了最小范围修复，iOS 侧只升 pin、增加诊断和验收测试，没有绕过或改写认证包。

## 1. 输入与版本

| 输入 | 值 |
| --- | --- |
| iOS worktree | `/Users/minliny/Developer/Reader/.worktrees/rebuild-ios-baseline-20261201` |
| iOS branch | `rebuild/ios-baseline-20261201` |
| 执行起点 HEAD | `bd811f83ac2a23d392f5dd7341f04d5a4ddc5a55` |
| Core pin | `1090e866b3f8ef67e9fe20ba152f3d89469da4b2` |
| UI pin | `00797043d3f992946fe196b23e62ef1e1fc5bb3c` |
| HarmonyOS pin | `756a705881bb05725ff157491c3741c5d00417ec` |
| 专用模拟器 | `E36B1AEE-6BC1-425C-A635-8FC30FD0D25C`，iPhone 17 Pro，iOS 26.5，arm64 |
| 真机 | `00008120-001A15601A6BC01E`，iPhone 14 Pro Max，iOS 27.2.1 |
| 真机测试签名 | `Apple Development: wsf430mike@gmail.com (DMRSN7YSUX)`，Team `KHZ54TY45X` |

PR #46 在 `main` `31b9749d` 之上新增 3 个提交：

- `e932b7bb9eb2438c5fb14ff3cda2cb1df886fa0d`：在 exact Library47 上校验可重建的 `sourceGroups`。
- `0ede874a2159aea86f63f8e2cf4e2cd0bb832b0c`：物理备份 `hard_link` 被拒绝时回退到锁定 rename。
- `1090e866b3f8ef67e9fe20ba152f3d89469da4b2`：登记 Core 治理与验证证据。

截至 `2026-12-03T05:50Z` 查询，PR #46（`minliny/Reader-Core#46`）
仍为 `OPEN`，head 正是上列 `1090e866`，`mergeCommit` 为空且没有 PR
checks；当时 `main` 的 `31b9749d` 不包含该修复链。因此本轮按任务授权
锁定修复分支 head，没有改用未合并的 `main`。

iOS pin 并非只移动这 3 个提交：从旧 pin
`44f45c837c3670806444966f8d53dcc136a36203` 到 `1090e866` 共 40 个提交、
649 个文件、`+216325/-190136` 行，包含 `31b9749d` 的 Core 布局重构。
本文所述 exact47 修复只是该 pin 增量中的 3 个提交；iOS 全量回归用于覆盖
整段 pin 移动，而不是把 40 个提交描述成最小修复。

`Scripts/pins.json`、`Scripts/input-receipt.json` 与 `.build/core-build-identity.json` 均绑定该 Core commit。本任务只读取 Core 与 UI 的 Git 对象，没有修改 Core、UI、HarmonyOS、Android、iOS `main` 或其他 worktree。

## 2. 原阻塞根因

旧 pin `44f45c837c3670806444966f8d53dcc136a36203` 上：

- exact Library47 正确禁止创建 `source_group_metadata` 表，但允许 catalog 等于从 `sources` 行确定性派生的结果。
- 导出包始终携带 `configSnapshot2.sourceGroups`。
- metadata apply 在比较可派生 catalog 之前无条件调用 `source_groups::restore`。
- `source_groups::install` 对 exact Library47 直接返回 `sourceGroups.unsupportedByExactLibrary47`。
- 因此 exact47 → exact47 的 metadata restore 确定性失败，默认空分组也无法避免。

iOS Host 当时的失败关闭行为是正确的：验证物理回滚点、写 `.rolledBack` journal、原库不变。iOS-only 的包改写、schema 伪造、直接写 group 表、config apply、全量快照或物理备份都不能保持加密包和恢复语义，不能冒充 M4 metadata restore。

## 3. Core 修复

在 pin `1090e866` 的新 crate 布局中：

1. metadata apply 将布局布尔值传入选中行写入：
   `crates/reader-storage-sqlite/src/sqlite_backend/library_metadata_apply.rs:26-30`。
2. exact Library47 对 `sourceGroups` 调用可重建性校验，其他布局继续调用可写 `restore`：
   `library_metadata_apply.rs:52-57`。
3. 校验接受与 `derive(sources)` 完全相等的 catalog，否则返回 `sourceGroups.unsupportedByExactLibrary47`：
   `crates/reader-storage-sqlite/src/sqlite_backend/source_groups.rs:7-38,133-144`。
4. runtime 保留封闭诊断字段：
   `crates/reader-runtime-remote/src/remote/storage_bridge.rs:500-536`。
5. Core 回归覆盖成功读回与不可表示分组的原子回滚：
   `crates/reader-storage-sqlite/src/sqlite_backend/library_metadata_apply_tests.rs`。

该修复不会把独立空分组“变成可表示”。它只允许 exact47 能由 source rows 完整重建的 catalog；包含额外分组成员事实的包仍明确拒绝。

## 4. iOS 诊断与验收

iOS 桥接保留 Core 的 `storageReason`，Host 错误同时包含：

```text
INTERNAL / STORAGE_FAILURE /
SOURCE_GROUPS_UNSUPPORTED_BY_EXACT_LIBRARY47 /
storage operation failed
```

实现位于 `Sources/ReaderCoreBridge/CoreRuntimeActor.swift` 与
`Sources/ReaderHost/M4BackupServiceSupport.swift`。

`Tests/M4BackupExact47Tests.swift` 将验收拆成可独立冷启的配对阶段：

| 测试 | 实测结果 |
| --- | --- |
| `test10ExactLibrary47RestoreCompletesFourStages` | 含 1 个可重建非空 source group 的 exact47 导出、预检、错口令/损坏包拒绝、物理回滚点、apply `committedCurrent`、逐书资源阶段、缺原书如实保留 |
| `test11ExactLibrary47IndependentColdReadback` | 独立 PID 冷启读回书架、原书 SHA-256/长度、非空 source group、进度恢复状态与已收尾 journal |
| `test12ExactLibrary47PhysicalRollbackWriter` | 真实 `runtime.storage.backup.create/restore` 返回 `backup=true restored=true journal=closed` |
| `test13ExactLibrary47RollbackColdOriginalReadback` | 独立 PID 冷读回滚动前书架、进度与物理原书 |
| `test14ExactLibrary47LostAckWriterCheckpoint` | parent apply 已提交但 Host ACK 丢失；以产品可达阶段组合 parent `.prepared` + resource `.pending` 构造 journal |
| `test15ExactLibrary47IndependentColdResume` | 独立 PID 补写 parent `committedCurrent`，实际执行 parse → persist → finalize 并收尾 journal |
| `test16ExactLibrary47RejectsStandaloneGroupAndRollsBack` | 独立空分组经直连与 Host 路径均被拒绝，诊断保留 `SOURCE_GROUPS_UNSUPPORTED_BY_EXACT_LIBRARY47`，Host journal 为 `.rolledBack` |
| `test17ExactLibrary47RejectedApplyColdOriginalReadback` | 独立 PID 确认拒绝后 journal 仍为 `.rolledBack`，原库/原书不变 |

`inspection.counts.groups` 统计的是旧书架 `book_groups`，不是
`configSnapshot2.sourceGroups`；可重建 source group 的恢复结果由
`test10` 的 `sourceGroupCatalog` 读回和 `test11` 的独立冷启校验确认。

2026-12-03 13:44–13:49 当前源码在专用模拟器和 iPhone 14 Pro Max 上各执行一次，
合计 8 + 8 项，全部 `TEST EXECUTE SUCCEEDED`，0 failure、0 skip。证据目录：

- 模拟器：`.build/evidence/ios-pin1090-sim-current-20261203/`（`LOCAL_ONLY / NOT_VERSIONED`）
- 真机：`.build/evidence/ios-pin1090-device-current-20261203/`（`LOCAL_ONLY / NOT_VERSIONED`）
- 每个场景的 `*.log` 均在对应目录；模拟器 M3 TLS 另有 `m3-speech-tls.xcresult`。
- 模拟器 `.xctestrun` SHA-256：`4f5bb5128950aca8e0066eb5e27706f537f8edf36853dcd922074c49162f0177`。
- 真机 `.xctestrun` SHA-256：`5473b22be7e0a48d5fcbcd7e4fbb5dec4db27d31e6f4d5d74266c57979eba3b7`。
- 模拟器测试宿主 `ReaderApp` SHA-256：`08bc6c99e21bcb4f0252518f4e42366a1c66a670f1995706e3db4870e7212d8b`。
- 真机测试宿主 `ReaderApp` SHA-256：`638181731fdd5f9de491e67e023a79ad652a9e7ff71475934401ee773710186d`。
- 模拟器 `ReaderAppTests` SHA-256：`e1a6e88c2e14cb8a2b057c5d8b3ac4a4c912faeb98f80a233c0cebed8cd180df`。
- 真机 `ReaderAppTests` SHA-256：`07f83c087e2db20aa482cbe08cfc297d9a3ea68a173c71381797a9f122b06801`。

真机关键回执：

- `m4-exact47-write.log`：写入 PID `6659`，`committedCurrent`，2 资源，1 finalized，1 missingOriginal，`groups=1`。
- `m4-exact47-cold.log`：独立读取 PID `6661`，书架、原书 SHA-256 与进度恢复一致，journal finalized。
- `m4-exact47-rollback-write.log` / `m4-exact47-rollback-cold.log`：真实物理回滚 `backup=true restored=true journal=closed`，冷启仍是原库（PID `6663 -> 6665`）。
- `m4-lostack-write.log` / `m4-lostack-cold.log`：ACK 丢失后由 PID `6667 -> 6669` 只续办未完成阶段并最终 finalize。
- `m4-reject-write.log` / `m4-reject-cold.log`：独立空分组返回 `SOURCE_GROUPS_UNSUPPORTED_BY_EXACT_LIBRARY47`，journal 为 `.rolledBack`，PID `6671 -> 6673` 冷启确认原库不变。

13:29 的第一版真机成功路径曾因测试把 `counts.groups` 误写成 source group 数量
而失败（apply 已成功、随后 `sourceGroupCatalog` 已为 1）；修正为旧书架
`book_groups` 的 0 后，用同一当前 Runner 重跑通过。失败日志保留在
`.build/evidence/ios-pin1090-device-rerun-20261203/m4-exact47-write.log`，
不作为产品失败或通过回执。当前源码后续又在新的真机证据目录执行，回执见上。

非 exact47 M4 回归：

- 模拟器：`.build/evidence/ios-pin1090-sim-current-20261203/m4-base.log`
- 真机：`.build/evidence/ios-pin1090-device-current-20261203/m4-base.log`
- 两边各 11/11 通过，0 失败：`M4BackupTests` 基础 8 项、`M4BackupOriginalVerificationTests` 1 项、`M4BackupWireTests` 2 项。

真机补充回归：

- `device-local-safe-1.log`：M1 导入恢复、设计契约、M3 漫画恢复和 M2 产品回归合计 14/14。
- `clients-rpc-write.log` / `clients-rpc-cold.log`：真实 Core RPC 写读与已有 47 库冷启，PID `6592 -> 6594`。
- `import-recovery-write.log` / `import-recovery-cold.log`：导入中断恢复，PID `6596 -> 6598`，最终 `pending=0`。
- `ebook-write.log` / `ebook-cold.log`：EPUB 选区、重排与冷启锚点恢复，PID `6600 -> 6605`。
- `wave2-product-write.log` / `wave2-product-cold.log`：TXT、EPUB、MOBI 三格式产品旅程，PID `6574 -> 6584`。
- 旧真机 `.build/evidence/ios-pin1090-device-final/m3-speech-system.log` 为 `FAILED_ENVIRONMENT`：测试在进入语音逻辑前访问设备自身 `127.0.0.1:18765`，连接拒绝；该场景在真机上不适用，不记产品 PASS/FAIL。当前源码的 HTTP-TTS 可信回环证据见模拟器 `.build/evidence/ios-pin1090-sim-current-20261203/m3-speech-tls.log`（2/2，`trustedLoopbackTLSRequests=1`）。

## 5. 构建与输入绑定

- Core build identity：`bbd7c0bc21f612b2066bd7a691253c74a0b2305366c12062baa4df61b9b9ec44`
- Simulator static library SHA-256：`3c8b2cb4be2a95607884ba96ff560230efd6065dd9a63db8ba321c7034eea0c2`
- Device static library SHA-256：`971e457e982e84a24f965d280f12a01d6c5e2a614f2803f627257232a86c767e`
- 无签名生产 App executable SHA-256：`86bf39d62ce91055a9e334a59dff4a16991d6d70c7ae486b8e7c9e1cbc1190da`（`.build/app-derived/Build/Products/Debug-iphonesimulator/ReaderApp.app/ReaderApp`）
- App 内 Core dylib SHA-256：`b1555517411b607e4cf6d1cb7249f575cb41d3f8dc921f519a05be936f77432a`（同一 App 的 `Frameworks/ReaderCoreBridge.framework/ReaderCoreBridge`）
- Core 构建：`.build/evidence/ios-pin1090-device-final/build-core-device-and-sim.log`
- App 构建：`.build/evidence/ios-pin1090-final/build-app-unsigned.log`
- `Scripts/framework-receipt.py "$PWD" --check`：PASS
- 无签名 App 审计：0 测试夹具、0 黄金图、0 测试框架链接，`fixtureIsolation=true`

其余模拟器旅程：

- `m1-write.log` / `m1-cold.log`、`wave2-write.log` / `wave2-cold.log`、`m2-host.log`、`m2-write.log` / `m2-cold.log`、`m2-edit.log`、`m3-write.log` / `m3-cold.log` 全部通过。
- `.build/evidence/ios-pin1090-sim-current-20261203/m3-speech-tls.log`：2/2 通过，`trustedLoopbackTLSRequests=1`、原生 WAV 播放器、Core 队列结案。
- `m2ui-source.log` / `m2ui-online.log`：M2 原生 UI 1/1 + 1/1 通过。
- `m3ui-manga.log`：1/1，101.629s；真实预览、原位重试、章节、离线下载、冷启页码和换源均通过。
- `m3ui-speech.log`：1/1，73.026s；高亮、胶囊、面板关闭不中断和离页退休均通过。
- `goldens-verify.log`：M1/M2/M3 黄金图 20 + 9 + 5 = 34/34 通过。

## 6. 剩余发布边界

1. **Core 合并与发布 pin**：PR #46 仍为 `OPEN`；当前 pin 明确锁定已验证 head。合并后若要求改用 `main`，需重新核对合并 SHA、重编 xcframework 并重跑本矩阵，不能只改 pin 文本。
2. **正式发布签名与归档**：`NOT_RUN`。真机已用 Apple Development 调试测试签名安装并执行 XCTest，但这不是 App Store/企业发布签名或归档验收。
3. **公网真实书源、账号、HTTP-TTS 服务**：`NOT_RUN`。M2 与 M3 HTTP-TTS 仅验证本地回环。
4. **真机听觉、锁屏/耳机按键与用户验收**：`NOT_RUN`。真机自动化验证了朗读状态、Core 标量与原生 UI 持久化，但没有声学主观验收或锁屏/耳机按键人工操作记录。
5. **视觉像素精修**：`UI_POLISH_SLOT = DEFERRED_TO_UI_POLISH`；34 张黄金图只证明现有基线未回归，不证明精修完成。

## 7. 验证边界

- 源码审计：覆盖旧阻塞调用链、Core 修复 diff、iOS 诊断桥接与 Host 回滚路径。
- 自动化验证：绑定专用模拟器和 iPhone 真机的 XCTest 回执如上；没有把 diagnose-only、物理备份或 config restore 当作 M4 metadata restore。
- 构建验证：无签名 Simulator 生产包与 Apple Development 真机测试包分别留证；正式发布签名、归档和用户验收不由此推导。
