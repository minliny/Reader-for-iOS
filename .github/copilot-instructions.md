# Reader-for-iOS Copilot PR 审查规范

## 输出要求
- 全部审查意见和摘要使用**简洁中文**输出。
- 仅报告真实缺陷、内存/并发竞争（如 `@unchecked Sendable` / Swift 6 actor 隔离）、Core 状态越界、构建输入漂移或安全问题；忽略纯格式化与命名偏好。
- 每条问题必须给出：**精确文件路径 + 行号范围 + 触发调用链 + 最小安全修复建议**。

## iOS Host 核心红线
1. **Core / Host / UI 边界（`ARCHITECTURE.md`）**：
   - 本仓是链接 `Reader-Core`（C ABI 与 Swift wrapper）的 SwiftUI 轻量壳；严禁在 Swift 中复制书架、章节、目录、阅读进度、下载或同步状态机。
2. **多仓输入与协议绑定一致性**：
   - 核对生成的协议 DTO、C ABI 绑定与 `Reader-UI` 主题 Token/资产是否与其权威源一致；禁止在测试或生产代码绕过显式接收/ACK 语义。
3. **验证边界诚实记录**：
   - 区分纯 Swift/单元测试、Simulator UI/XCTest 证据与真机运行；跳过（`XCTSkip`）或未执行层必须维持 `NOT_RUN` / `OPEN`。
4. **安全与签名卫生**：
   - 严禁提交私有签名材料、Provisioning Profile、个人测试产物或硬编码本机路径。
   - 审查过程中不得无授权合并或发布。
