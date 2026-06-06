# browsermcp 完整踩坑库

> 当 `references/troubleshooting.md` 的决策树不够用时，到这里查更全的症状清单。

## 目录

1. [Client closed（最高频）](#1-client-closed最高频)
2. [Windows: spawn npx ENOENT](#2-windows-spawn-npx-enoent)
3. [配置改了但 Claude 完全看不到](#3-配置改了但-claude-完全看不到)
4. [工具列出来了但调用没反应](#4-工具列出来了但调用没反应)
5. [Claude Desktop "MCP server started twice" 报错](#5-claude-desktop-mcp-server-started-twice-报错)
6. [国内网络下 npm install 卡死 / 超时](#6-国内网络下-npm-install-卡死--超时)
7. [Windows 用户名含中文导致路径解析失败](#7-windows-用户名含中文导致路径解析失败)
8. [Codex CLI 配置不生效](#8-codex-cli-配置不生效)
9. [扩展显示 "Connected" 但 AI 拿不到工具](#9-扩展显示-connected-但-ai-拿不到工具)
10. [Microsoft Store 装的 Claude Desktop 找不到配置](#10-microsoft-store-装的-claude-desktop-找不到配置)

---

## 1. Client closed（最高频）

**症状**：MCP 列表里 browsermcp 显示红色，鼠标悬停提示 "Client closed"。点 reload 按钮没反应，重启客户端也没用。

**根因**：配置里用了 `@browsermcp/mcp@latest`。每次启动时 npx 都会向 npm registry 查最新版本，国内网络下经常超时 5-10 秒。MCP 客户端有启动超时限制（通常 5-10 秒），超时后 server 进程被杀，客户端报 Client closed。

**官方原文**（来自 https://docs.browsermcp.io/troubleshooting）：

> If you see the message `Client closed` and clicking reload doesn't fix it, try removing `@latest` from the MCP server config so that you are using the package as `@browsermcp/mcp` instead of `@browsermcp/mcp@latest`.

**修法**：
- 自动：`./scripts/doctor.sh --fix-latest`
- 手动：把配置里 `@browsermcp/mcp@latest` 改成 `@browsermcp/mcp`，重启客户端

**配套**：跑一次 `npm i -g @browsermcp/mcp` 把包预下载到本地缓存，启动就是秒开。

---

## 2. Windows: spawn npx ENOENT

**症状**（仅 Windows）：MCP server 启动失败，日志里有：

```
Error: spawn npx ENOENT
```

或者 MCP 列表显示红色但报错不是 "Client closed"。

**根因**：Node.js 的 `child_process.spawn()` 在 Windows 上**不会**通过 `PATHEXT` 解析 `.cmd` / `.bat`，只认 `.exe`。`npx` 在 Windows 上其实是 `npx.cmd`（批处理脚本），不是 `.exe`，所以 spawn 找不到它。

**修法**：把 command 从 `npx` 改成 `cmd`，args 前面加 `/c`：

```json
{
  "mcpServers": {
    "browsermcp": {
      "command": "cmd",
      "args": ["/c", "npx", "@browsermcp/mcp"]
    }
  }
}
```

或者用绝对路径：

```json
{
  "command": "C:\\Program Files\\nodejs\\npx.cmd",
  "args": ["@browsermcp/mcp"]
}
```

（注意双反斜杠 `\\`，如果是 nvm-windows，路径要改成实际的 node 目录）

---

## 3. 配置改了但 Claude 完全看不到

**症状**：改完 `claude_desktop_config.json` 后重启 Claude，MCP 列表里 **完全没有** browsermcp（不是红色，就是根本不出现），甚至**其他原本有的 MCP 也消失了**。

**根因**（按概率排）：

### 3a. JSON 语法错误（80% 是这个）

Claude Desktop 是**整体解析**配置文件——只要有一处语法错误，整个 mcpServers 全部失效。最常见：

- 漏逗号：`{"a": 1, "b": 2}` ✓ vs `{"a": 1 "b": 2}` ✗
- 多逗号：`[1, 2, 3,]` 在某些解析器里也挂
- 单引号：JSON 必须用双引号
- 注释：JSON 不支持 `//` 或 `/* */` 注释

**自检**：把内容贴到 https://jsonlint.com，或本地跑：

```bash
python3 -c "import json; json.load(open('$HOME/Library/Application Support/Claude/claude_desktop_config.json'))"
```

报错就是 JSON 挂了。或者直接：`./scripts/doctor.sh --check-config`

### 3b. 文件带 BOM（Windows 记事本特有）

Windows 记事本"另存为"默认是 **UTF-8 with BOM**，文件开头有 3 个不可见字节 `EF BB BF`。Claude Desktop 的解析器看到就报错，整个配置废掉。

**自检**：
```bash
head -c 3 "$CONFIG_FILE" | od -An -tx1
# 输出 ef bb bf 就是带 BOM
```

**修法**：用 VS Code 打开 → 右下角点编码 → "Save with Encoding" → 选 `UTF-8`（不带 BOM）。**别用记事本编辑 MCP 配置。**

### 3c. 改错了文件位置

- Mac 上正确位置：`~/Library/Application Support/Claude/claude_desktop_config.json`
- Windows 上正确位置：`%APPDATA%\Claude\claude_desktop_config.json`（即 `C:\Users\<你>\AppData\Roaming\Claude\...`）

**常见错位**：
- 跟着 Mac 教程改了 macOS 路径，但你用的是 Windows
- 改成了 `%LOCALAPPDATA%\Claude\...`（Local 不是 Roaming）
- 改的是 Claude **Code** 的 `.claude.json`，但用的是 Claude **Desktop**

**最稳的找法**：Claude Desktop 里走 `Settings → Developer → Edit Config`，它会自动打开正确文件。

---

## 4. 工具列出来了但调用没反应

**症状**：在 Claude 里能看到 `mcp__browsermcp__*` 工具，但调用任何一个都报错 / 卡住 / 返回空。

**根因**：MCP server 启动了（所以工具列表能拿到），但 server 和 Chrome 扩展之间的 WebSocket 没连上。

**修法**：
1. Chrome 里打开 `chrome://extensions/`，确认 Browser MCP 扩展存在且已启用
2. 点扩展图标（如果看不到，先点 Chrome 工具栏的拼图图标 → pin Browser MCP）
3. 在弹出的小窗口里点 **Connect** 按钮
4. 状态变绿（绿点 + "Connected"）后，再回 Claude 重试

**注意**：扩展 connect 的是**当前激活标签页**。如果你切换到另一个标签页，可能需要在新标签页重新 Connect。

---

## 5. Claude Desktop "MCP server started twice" 报错

**症状**：Claude Desktop 启动时弹一个红色错误框，提示 MCP server 启动失败 / 启动了两次。

**官方原文**（来自 https://docs.browsermcp.io/setup-server）：

> Claude Desktop currently has a bug where MCP servers are started twice. This will cause Claude to show an error when using the Browser MCP server but it will still work.

**翻译**：这是 **Claude Desktop 自己的 bug**，跟 browsermcp 无关。会报错，但**实际能用**。

**应对**：忽略报错，正常调用工具就行。

---

## 6. 国内网络下 npm install 卡死 / 超时

**症状**：跑 `npm i -g @browsermcp/mcp` 卡在 "fetchMetadata"，几分钟没动静。

**根因**：`registry.npmjs.org` 在国内访问慢或被阻断。

**修法**：切国内镜像

```bash
npm config set registry https://registry.npmmirror.com
npm i -g @browsermcp/mcp
```

切换后想恢复官方源：

```bash
npm config set registry https://registry.npmjs.org
```

`install.sh` 检测到 npmjs.org 不可达 + npmmirror.com 可达时，会自动建议切换。

---

## 7. Windows 用户名含中文导致路径解析失败

**症状**（仅 Windows）：用户名是中文（比如 `C:\Users\张三\...`），browsermcp 装好后启动失败，日志里有路径相关的 UnicodeDecodeError 或者 ENOENT 但能在终端里手敲跑通。

**根因**：某些 Node.js 版本 + 某些 npx 缓存路径处理对非 ASCII 字符不友好。`%APPDATA%` 展开后含中文，Claude / Node 之间传路径时编码不一致。

**修法**（任选）：
1. **改用户名**（折腾，需要新建账号）
2. **绕开 npx**：全局装 + 直接调用 binary：
   ```bash
   npm i -g @browsermcp/mcp
   # 查全局 bin 位置
   npm config get prefix
   ```
   然后配置里把 command 改成绝对路径，比如：
   ```json
   {
     "command": "C:\\Users\\张三\\AppData\\Roaming\\npm\\mcp-browser.cmd",
     "args": []
   }
   ```
3. **改 npm 全局目录**到非中文路径：
   ```bash
   npm config set prefix "C:\npm-global"
   ```

---

## 8. Codex CLI 配置不生效

**症状**：在 `~/.codex/config.toml` 里加了 browsermcp 配置，但 Codex 启动后看不到工具。

**根因排查**：

### 8a. 写成了 JSON 而不是 TOML

最常见错误：把 Claude Desktop 的 JSON 直接抄到 Codex 配置里。Codex 用 **TOML**，section 是 `[mcp_servers.<name>]`，不是 `"mcpServers": {...}`。

**正确写法**：

```toml
[mcp_servers.browsermcp]
command = "npx"
args = ["@browsermcp/mcp"]
```

### 8b. section 命名错

注意是 `mcp_servers`（下划线），不是 `mcpServers`（驼峰）。

### 8c. 同名 section 重复

如果文件里已经有 `[mcp_servers.browsermcp]`，再加一个会让 TOML 解析报错。检查全文是不是有两份。

---

## 9. 扩展显示 "Connected" 但 AI 拿不到工具

**症状**：Chrome 扩展点了 Connect 显示绿色，但在 Claude 里 `mcp__browsermcp__*` 工具完全不出现。

**根因**：MCP server 没启动。扩展和 server 是两端，扩展显示 Connected 只是它本地 WebSocket 进程在 listen，并不代表 Claude 那边的 server 进程跑起来了。

**修法**：先确认 Claude 这边 MCP server 真的在跑：
1. Claude Desktop → Settings → Developer → MCP Servers，看 browsermcp 是不是绿色
2. 看日志：`~/Library/Logs/Claude/mcp-server-browsermcp.log`（Mac）或 `%APPDATA%\Claude\logs\mcp-server-browsermcp.log`（Win）
3. 如果日志显示没启动 → 走"Client closed"或"spawn ENOENT"修复

---

## 10. Microsoft Store 装的 Claude Desktop 找不到配置

**症状**（仅 Windows）：从 Microsoft Store 装的 Claude Desktop，改 `%APPDATA%\Claude\claude_desktop_config.json` 完全不生效，甚至这个目录都不存在。

**根因**：Store 版 Claude Desktop 被 Windows 沙箱化，配置文件实际位置不是标准 `%APPDATA%`，而是某个 Packages 目录下。

**修法**：卸载 Store 版，从 https://claude.ai/download 装 `.exe` 版本。建议直接重装，不要试着找 Packages 目录——这会比卸载重装更折腾。

---

## 附录：日志位置

排查所有问题最有用的就是日志：

| 客户端 | macOS | Windows |
|---|---|---|
| Claude Desktop | `~/Library/Logs/Claude/mcp.log` 和 `mcp-server-browsermcp.log` | `%APPDATA%\Claude\logs\` |
| Claude Code | `~/.claude/logs/` | `%USERPROFILE%\.claude\logs\` |
| Codex CLI | stdout/stderr，跑 codex 时直接打印 | 同左 |

日志里 grep `browsermcp` 通常能定位真因。

---

## 还是不行？

1. 收集 `./scripts/doctor.sh` 全部输出
2. 收集对应客户端的最近 50 行日志
3. 去官方 issue: https://github.com/BrowserMCP/mcp/issues
