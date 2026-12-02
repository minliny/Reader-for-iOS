# M4 exact Library47 apply 阻塞审计（2026-12-02）

**状态：OPEN / BLOCKED。M4 exact Library47 metadata apply 未闭环，不计完成。**

本审计回答两个问题：在锁定的三仓 pin 下是否存在合法的 iOS-only 修复；如果没有，阻塞证据和剩余项是什么。结论是：**没有**。这是 pinned Core 的 metadata-apply 集成遗漏，不是 exact Library47 的既定限制，也不是 iOS Host 可以绕过的产品边界。

## 1. 输入与工作树

| 输入 | 值 |
| --- | --- |
| iOS worktree | `/Users/minliny/Developer/Reader/.worktrees/rebuild-ios-baseline-20261201` |
| iOS branch | `rebuild/ios-baseline-20261201` |
| 审计起点 HEAD | `e632094bfa2b7946cee5b73de86627752fc328e0` |
| Core pin | `44f45c837c3670806444966f8d53dcc136a36203` |
| UI pin | `00797043d3f992946fe196b23e62ef1e1fc5bb3c` |
| HarmonyOS pin | `756a705881bb05725ff157491c3741c5d00417ec` |
| 专用模拟器 | `E36B1AEE-6BC1-425C-A635-8FC30FD0D25C`，iOS 26.5，arm64 |

`Scripts/pins.json` 与 `.build/core-build-identity.json` 均绑定上列 Core commit。本审计未修改 Core、UI 或 HarmonyOS 工作树。

## 2. 结论

- exact Library47 正确禁止创建 `source_group_metadata` 表，但 Core 明确允许一种 catalog：它与从 `sources` 行确定性派生的 catalog 完全相等。
- metadata apply 在检查这种可重建性之前就无条件调用 `source_groups::restore`，随后 `install` 因 exact47 且表不存在而拒绝。
- 当前导出器始终把 `configSnapshot2.sourceGroups` 写进包，因此 exact47 → exact47 的 metadata restore 是确定性失败，默认空分组也无法避免。
- iOS Host 当前行为正确：失败关闭、验证物理回滚点、写 `.rolledBack` journal。它不能把失败变成合法成功。

## 3. 失败调用链

所有 Core 行号均对应 pin `44f45c83`。

1. iOS 新库强制使用 `library47`：`Sources/ReaderHost/LibraryHost.swift:26`。
2. exact47 布局被识别为不支持专用分组写入：`Sources/ReaderHost/LibraryHost.swift:32-39`；`supportsDedicatedSourceGroups == false`。
3. Host 原样提交包，只附加 operation ID、密码、哈希和 quarantine 标志：`Sources/ReaderHost/M4BackupService.swift:370-377`。
4. Core 导出始终选择 `sourceGroups`：`crates/reader-storage/src/sqlite_backend/snapshot_io.rs:96-98`；库包捕获带有 capture budget，见 `crates/reader-storage/src/sqlite_backend/library_export_capture.rs:230`。
5. metadata apply 无条件恢复分组：`crates/reader-storage/src/sqlite_backend/library_metadata_apply.rs:48`。
6. `restore` 第一行调用 `install`：`crates/reader-storage/src/sqlite_backend/source_groups.rs:90-95`。
7. `install` 在 exact47 且表不存在时直接返回拒绝：`crates/reader-storage/src/sqlite_backend/source_groups.rs:40-42`，字段为 `sourceGroups.unsupportedByExactLibrary47`。
8. 拒绝发生在 `derive` 和 `validate_remote_layout_catalog` 之前，因此没有机会比较 catalog。
9. 存储错误被桥接层折叠为 `INTERNAL` / `STORAGE_FAILURE` / `storage operation failed`，见 `Reader-Core/crates/reader-runtime-remote/src/remote.rs:2720` 的映射。

## 4. 可重建性

catalog 本身是可重建的：

- `source_groups::derive` 从 source rows 确定性生成分组和成员关系：`crates/reader-storage/src/sqlite_backend/source_groups.rs:7-21`。
- 表不存在时，读取路径已经回退到 `derive`：`source_groups.rs:23-24`。
- exact47 的预期例外已经实现：incoming catalog 等于派生 catalog 时接受，否则拒绝：`source_groups.rs:83-88`。
- 全量快照恢复使用该例外：`crates/reader-storage/src/sqlite_backend/snapshot_io.rs:1216-1224`。
- config restore 使用该例外：`crates/reader-storage/src/sqlite_backend/config_restore.rs:110-113`。

导出包中的 catalog 正是 `source_groups::read(conn)` 的结果；exact47 上该读取回退到 `derive(conn)`。metadata apply 写入同一批 sources 后，派生结果应当相等。当前失败是 false negative。

全量快照测试已经覆盖“可重建成功 / 不可表示失败”的区分：`crates/reader-storage/src/sqlite_backend/logical_snapshot_tests.rs:209`。pin 上没有等价的 exact47 metadata-apply 回归。

## 5. 为什么 iOS-only 无法合法修复

| 选项 | 结果 |
| --- | --- |
| 删除或改写包内 `sourceGroups` | 包体由压缩 + AES-GCM 保护；改写会改变 package SHA、operation identity，并丢弃分组事实，不是合法恢复。 |
| 伪造 schema-2 包跳过字段 | 当前导出器不能生成该形状；手工构造属于伪造认证包，不能作为产品路径。 |
| `quarantineRestoredRules` | 只影响规则隔离标志，不移除或改写 `sourceGroups`。 |
| `library.package.inspect` | 只读校验；不提供元数据提取或包变换。 |
| `config.apply` | 只恢复配置，不恢复书架、canonical 进度、历史、书签、高亮、身份或原书，不能冒充 M4 metadata restore。 |
| 物理备份/恢复 | 只接受 Core 签发的本地备份 ID 和摘要，要求同一 exact47 镜像；是回滚点，不是跨包元数据导入。 |
| `runtime.storage.apply` / 快照 | 使用 `StorageSnapshot` 和不同覆盖合同，不是加密 M4 包；legacy 快照还缺 portable state 和位置归档。 |
| 逐条 RPC 重建 | 改变包身份，无法保留原原子元数据、身份、别名和章节绑定语义，不是等价恢复。 |
| 修改或绕过 pin | 违反锁定三仓 pin 和验收范围，不能作为修复。 |

因此，在 pin 不动的条件下，iOS 侧唯一诚实的行为就是当前行为：失败关闭并回滚。

## 6. 候选 Core 修复

最小修复位于 `library_metadata_apply.rs:48`：

```rust
if let Some(groups) = &rows.config.source_groups {
    if is_exact_remote47(conn)? {
        source_groups::validate_remote_layout_catalog(conn, groups)?;
    } else {
        source_groups::restore(conn, groups, &rows.config.sources)?;
    }
}
```

该修复只接受可由 sources 重建的 catalog；包含 standalone empty group 等不可表示事实的包仍必须明确拒绝。

Core 至少需要新增以下回归：

1. exact47 → exact47 metadata apply，incoming catalog 等于 `derive(sources)`：成功，读回 shelf、progress、resources。
2. incoming catalog 含不可由 sources 派生的独立空分组：明确拒绝 `sourceGroups.unsupportedByExactLibrary47`，事务回滚，物理库不变。
3. 非 exact 布局仍走 `restore`，专用分组行为不回归。
4. 错误映射至少保留可诊断字段，避免只剩 `storage operation failed`。

## 7. 证据

### 既有回执（修改测试前）

- 日志：`/private/tmp/reader-final-candidate-20261202/evidence-v18/m4-final.log`
- 结果：12 项执行，11 通过，1 个 `XCTSkip`，0 失败。
- skip 项：`M4BackupTests/test10ExactLibrary47ParentApplyBlockedByPinnedCoreRollsBack`，原始日志明确记录 `sourceGroups.unsupportedByExactLibrary47` 和 Host 的 `.rolledBack` 回滚。
- 该回执绑定旧 xctestrun，不覆盖本轮边界测试改动。

### 本轮边界测试

`Tests/M4BackupTests.swift:589-681` 的测试已从 `XCTSkip` 改为阻塞断言，验证：

- exact47 目标收到 `STORAGE_FAILURE` / `storage operation failed`；
- journal 父阶段为 `.rolledBack`；
- 物理库前后快照相等；
- 同一包在 dedicated library 控制路径可以 `committedCurrent`。

本轮在当前源码上重新 build-for-testing 并执行 M4 三类测试：

- 构建：`/private/tmp/reader-m4-exact47-evidence-20261202/build.log`，`TEST BUILD SUCCEEDED`。
- 测试：`/private/tmp/reader-m4-exact47-evidence-20261202/m4.log`，`test10` 通过；12 项执行，12 通过，0 skip，0 失败。
- xcresult：`/private/tmp/reader-m4-exact47-evidence-20261202/m4.xcresult`，绑定模拟器 `E36B1AEE-6BC1-425C-A635-8FC30FD0D25C`（iPhone 17 Pro，iOS 26.5，23F77，arm64）。

该测试通过只证明 Host 失败关闭，不证明 M4 exact apply 产品成功。Core 修复并升 pin 后，必须把该测试改成成功路径 + 独立冷启读回。

## 8. 剩余项

1. **Core**：实现第 6 节候选修复，补 3 个回归，跑对应 storage/runtime 测试。
2. **Pin**：Core 修复提交后由用户批准升 pin；不得在 iOS 侧绕过。
3. **iOS 四阶段 M4**：升 pin 后重跑导出、预检/坏包拒绝、物理回滚点、metadata apply → `committedCurrent`、逐书 resource restore/parse/persist/finalize、丢失回执冷启续办、物理回滚恢复、独立进程读回书架/原书哈希/进度。
4. **错误可诊断性**：至少让 Host journal 保留 `sourceGroups.unsupportedByExactLibrary47` 或等价字段，避免只显示通用存储失败。
5. **待办登记**：根 `DEVELOPMENT_BACKLOG.md` 由 `Reader-Core/governance/workspace/DEVELOPMENT_BACKLOG.md` 生成；本轮未触碰独立 Core 工作树，待用户在 Core 侧登记后再同步根文件。本文件为 iOS 仓内的完整阻塞登记。

## 9. 验证边界

- 源码审计：本文件与两个子审计覆盖 Core 调用链、iOS 公开 RPC 面、历史提交。
- 单元/集成测试：本轮只重跑 M4 边界与既有 M4 套件；Core 修复不存在，因此没有成功路径回执。
- 构建、安装、真机、用户验收：`NOT_RUN`，不跨层替代。
