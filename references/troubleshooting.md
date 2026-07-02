# browsermcp 诊断决策树（流程 B 详细版）

> 这份文档是 SKILL.md 路由"流程 B: 诊断已装但不工作"指向的详细步骤。Claude 读到这份文档时，应该先跑 `doctor.sh` 拿到自动诊断，然后按下面的决策树定位症状，再走对应修法。

## 第一步：跑自动诊断

```bash
./scripts/doctor.sh
```

它会自动检测 6 类常见症状并给出修法提示。如果它已经定位到问题，直接按它的建议走就行（比如 `./scripts/doctor.sh --fix-latest`）。

如果它没有发现问题但确实有故障，继续往下走人工决策树。

---

## 第二步：人工决策树

按用户描述的**症状**找对应分支。

### 分支 1: 用户说 "Client closed" / MCP 红色 / 工具不出现

**最高概率根因**：配置里带 `@latest`，启动超时。

**官方原文**：
> If you see the message Client closed and clicking reload doesn't fix it, try removing @latest from the MCP server config

**修法**：
```bash
./scripts/doctor.sh --fix-latest
```

修完**完全退出客户端再开**。

如果还不行：
- 看日志：`~/Library/Logs/Claude/mcp-server-browsermcp.log`
- 跑：`npm i -g @browsermcp/mcp` 预热包（如果还没装过）

---

### 分支 1b: Codex CLI 停在 `Starting MCP servers ... browsermcp`

**最高概率根因**：Codex 配置里 `browsermcp` 仍用 `npx @browsermcp/mcp`，启动时需要查 npm registry 或拉包。网络不稳时会卡在 MCP 启动阶段。

**修法**：
```bash
./scripts/install.sh --client codex
```

它会：
- 安装 `@browsermcp/mcp` 到 `~/.codex/browsermcp`
- 备份 `~/.codex/config.toml`
- 把 `[mcp_servers.browsermcp]` 改成直接启动本地 `mcp-server-browsermcp`

**注意**：Codex 启动时短暂显示 `codex_apps` 是正常的内置 Apps/Connectors 启动提示。不要在 `~/.codex/config.toml` 里手写 `[mcp_servers.codex_apps]`，否则可能触发 `invalid transport`。

---

### 分支 2: 用户说 spawn ENOENT / 错误信息含 "ENOENT"

**几乎只在 Windows 上出现**。

**根因**：Node.js spawn 不认 `.cmd`，所以直接调 `npx` 会失败。

**修法**：手动改配置，把 command 从 `"npx"` 改成 `"cmd"`，args 前加 `"/c"`：

**改前**：
```json
{
  "browsermcp": {
    "command": "npx",
    "args": ["@browsermcp/mcp"]
  }
}
```

**改后**：
```json
{
  "browsermcp": {
    "command": "cmd",
    "args": ["/c", "npx", "@browsermcp/mcp"]
  }
}
```

或者拷贝 `configs/claude-desktop.windows.json` 的内容。

---

### 分支 3: 改完配置 Claude 完全看不到 MCP（连红色都没有）

**最高概率根因**：JSON 语法挂了 / BOM / 改错文件。

**修法**：
```bash
./scripts/doctor.sh --check-config
```

它会同时检查：
- JSON 是否合法
- 是否带 BOM
- 文件是否在期望位置

按它的输出修。常见修复：

- **JSON 不合法**：用 https://jsonlint.com 定位错误（少了逗号？多了逗号？单引号？）
- **带 BOM**：用 VS Code 打开 → 右下角点编码 → "Save with Encoding" → 选 `UTF-8`（不带 BOM）
- **改错文件**：看 SKILL.md 里的"客户端配置文件位置"表，或在 Claude Desktop 里 Settings → Developer → Edit Config 让它自动开正确文件

---

### 分支 4: 工具列出来了但调用全部失败 / 卡住

**最高概率根因**：Chrome 扩展没点 Connect，或者 server 跟扩展的本地 WebSocket 没连上。

**修法**：
1. Chrome 打开 `chrome://extensions/`，确认 Browser MCP 扩展存在且启用
2. 点工具栏扩展图标（看不到先 pin 一下）
3. 弹窗里点 **Connect**，等到状态变绿
4. 回 Claude 重试

**注意**：扩展 connect 的是**当前激活标签页**。切到别的标签需要重新 Connect。

---

### 分支 5: Claude Desktop 启动时报错"MCP server started twice"

**官方原文**：
> Claude Desktop currently has a bug where MCP servers are started twice. This will cause Claude to show an error when using the Browser MCP server but it will still work.

**这是 Claude Desktop 自己的 bug，不是 browsermcp 问题。忽略报错，正常用就行。**

---

### 分支 6: 国内用户：npm install 卡死或超时

**修法**：
```bash
npm config set registry https://registry.npmmirror.com
npm i -g @browsermcp/mcp

# 如果目标是 Codex CLI，优先用本地 prefix
npm install --prefix ~/.codex/browsermcp @browsermcp/mcp
```

---

## 第三步：症状不在上面任何分支

去 `references/known-issues.md` 看完整踩坑库（10 类问题）。

如果还是不行，收集这两份信息发到官方 issue：

```bash
# 1. 全套诊断输出
./scripts/doctor.sh > diag.txt 2>&1

# 2. 最近的 MCP 日志（macOS）
tail -100 ~/Library/Logs/Claude/mcp-server-browsermcp.log > log.txt
```

官方 issue: https://github.com/BrowserMCP/mcp/issues

---

## 给 Claude 的额外提醒

- **不要凭直觉猜根因**。先跑 `doctor.sh`，再看日志，再定位。
- **不要直接跑修复脚本而不告诉用户**。修复会改配置文件——告诉用户脚本会做什么、有备份、可以恢复。
- **修完一定要让用户重启客户端**。MCP server 进程不重启不会重新读配置。
- **重启的姿势很重要**：⌘Q / 任务栏托盘退出，**不是关窗口**。这点新手最容易踩。
