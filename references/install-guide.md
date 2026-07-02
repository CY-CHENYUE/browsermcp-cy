# browsermcp 安装引导（流程 A 详细版）

> 这份文档是 SKILL.md 路由"流程 A: 首次安装"指向的详细步骤。Claude 读到这份文档时，应该按下面的清单一步步带用户走完安装。

## 总览

安装包含 5 个必做步骤：

1. **检测环境** — 确认 Node.js / 平台 / 客户端
2. **网络优化**（国内用户必看） — 切镜像、预热包
3. **写配置文件** — merge 到 Claude Desktop / Claude Code / Codex CLI（Codex 优先写本地二进制路径）
4. **装 Chrome 扩展** — 这一步用户必须自己操作浏览器
5. **重启客户端** — MCP 工具才会出现

**每一步都有自动化脚本兜底**——你不需要让用户手敲命令，让脚本做。

---

## 步骤 1: 检测环境

跑 `scripts/detect.sh`（macOS/Linux）或在 PowerShell 里看一遍状态（Windows 无对应 PS 脚本，但 `install.ps1` 启动时会自检）。

```bash
./scripts/detect.sh
# 或者要结构化输出:
./scripts/detect.sh --json
```

**关键检查项**：

| 项 | 期望 | 不满足怎么办 |
|---|---|---|
| `platform` | macos / linux / windows | 其他平台不支持 |
| `node.installed` | true | 提示用户装 Node.js LTS |
| `node.version_ok` | true（≥18） | 升级 Node.js |
| `claude_desktop.json_valid` | true（如果文件存在） | 先修复 JSON 语法，不要硬装 |

**如果 Node.js 没装**：

- **macOS**：建议 `brew install node`，或者去 https://nodejs.org/ 下 LTS 安装包
- **Windows**：去 https://nodejs.org/ 下 LTS 安装包（自带 npm）
- **Linux**：用包管理器（`apt install nodejs npm` / `dnf install nodejs npm`），或者 nvm

---

## 步骤 2: 网络优化（国内用户）

如果 `detect.sh` 报告 `network.npmjs_reachable: false` 而 `network.npmmirror_reachable: true`，几乎可以肯定用户在国内。这种情况下：

### 切镜像

```bash
npm config set registry https://registry.npmmirror.com
```

### 预热 @browsermcp/mcp 包

```bash
npm i -g @browsermcp/mcp
```

**为什么必须预热**：默认配置里 npx 启动时会去拉包。第一次启动通常要 5-15 秒，会超过 Claude 的 MCP 启动超时（通常 5-10 秒），导致 `Client closed`。预热到本地缓存后，npx 启动是秒开。

`install.sh` 和 `install.ps1` 都会自动做这两步（如果检测到网络环境匹配 + 用户同意）。

### Codex CLI 专用预热

Codex CLI 在 macOS/Linux 上不要优先依赖 `npx`。推荐安装到 Codex 自己的目录：

```bash
npm install --prefix ~/.codex/browsermcp @browsermcp/mcp
```

然后 `~/.codex/config.toml` 直接指向：

```toml
[mcp_servers.browsermcp]
command = "/Users/<you>/.codex/browsermcp/node_modules/.bin/mcp-server-browsermcp"
```

`scripts/install.sh --client codex` 会自动完成这两件事，并用 `codex mcp remove/add` 或文件级 fallback 更新配置。这样不会在 Codex 启动时临时联网，也不会要求写 `/usr/local` 全局 npm 目录。

---

## 步骤 3: 写配置文件

**用脚本做**：

```bash
# 交互式
./scripts/install.sh

# 直接指定客户端
./scripts/install.sh --client claude-desktop
./scripts/install.sh --client claude-code
./scripts/install.sh --client codex
./scripts/install.sh --client all
```

Windows：

```powershell
.\scripts\install.ps1 -Client all
```

### 脚本做什么

1. **备份**现有配置到 `<file>.bak.<时间戳>`
2. **校验** JSON 语法（挂了就停下不强写）
3. **merge** browsermcp section 到现有 `mcpServers`（不覆盖其他 MCP）
4. Codex 会备份后更新 `[mcp_servers.browsermcp]`，把它指向 `~/.codex/browsermcp` 下的本地二进制；不要手写 `[mcp_servers.codex_apps]`

### 关键安全保障

- **永远先备份**：所有改动前先 cp 出 `.bak.<时间戳>`
- **不硬写挂掉的 JSON**：如果现有 JSON 语法已经坏了，提示用户先修，不强行覆盖
- **不删除其他 MCP**：只动 `mcpServers.browsermcp` 这个 key

### 用户拿不到 root / 没权限改怎么办

- 不需要 root：所有改动都在用户目录（`~/Library/...` / `%APPDATA%\...`）
- 如果实在不行，让用户手动复制 `configs/<client>.<platform>.<ext>` 的内容贴到对应位置

---

## 步骤 4: 装 Chrome 扩展（用户操作）

**这一步必须用户自己来——脚本动不了浏览器。**

引导话术：

> 1. 在 Chrome 里打开这个链接：
>    https://chromewebstore.google.com/detail/browser-mcp-automate-your/bjfgambnhccakkhmkepdoekmckoijdlc
> 2. 点 "Add to Chrome" / "添加至 Chrome"
> 3. 装完后点 Chrome 工具栏右上角的拼图图标（扩展按钮），找到 "Browser MCP"，点"Pin"把它固定在工具栏上
> 4. **暂时不要点 Connect**，先去做第 5 步

**为什么先不点 Connect**：扩展需要连到 MCP server，而 server 要等用户重启客户端后才会启动。顺序反了点不上。

---

## 步骤 5: 重启客户端 + 连接扩展

### 5.1 完全退出客户端

**关键点**：不是关窗口！是完全退出。

- **Claude Desktop (macOS)**：⌘Q，或菜单栏 Claude → Quit Claude
- **Claude Desktop (Windows)**：任务栏托盘（右下角）找到 Claude 图标 → 右键 → Quit / 退出
- **Claude Code**：在终端里 `exit` 或 `Ctrl+C` 然后重启
- **Codex CLI**：同上

### 5.2 重新打开客户端

打开后，验证 MCP server 启动成功：

- **Claude Desktop**：Settings → Developer → MCP Servers，应该看到 `browsermcp` 绿色
- **Claude Code**：在会话里说 "列出可用的 MCP 工具"，看到 `mcp__browsermcp__*` 即成功
- **Codex CLI**：同 Claude Code

### 5.3 在 Chrome 扩展点 Connect

回到 Chrome：

1. 点工具栏的 Browser MCP 扩展图标
2. 在弹出窗口里点 **Connect** 按钮
3. 状态变成绿色"Connected"即成功

**注意**：扩展连接的是**当前激活标签页**。AI 后续的浏览器操作都会在这个标签页上发生。如果你切到别的标签想操作，需要在新标签页重新点 Connect。

---

## 验证

在 Claude / Codex 里说：

> "列出当前打开的浏览器标签"

成功的话 AI 会调用 `mcp__browsermcp__browser_snapshot` 或类似工具，返回当前标签页的结构化信息。

如果失败，跑 `./scripts/doctor.sh` 看具体诊断。

---

## 常见首次安装失败

按出现频率排：

1. **没重启客户端就期望工具出现** → 完全退出再开
2. **没装 Chrome 扩展** → 装一下
3. **装了扩展但没点 Connect** → 点
4. **Client closed**（@latest 引起） → `./scripts/doctor.sh --fix-latest`
5. **Codex 卡在 Starting MCP servers / browsermcp** → `./scripts/install.sh --client codex`
6. **spawn ENOENT**（Windows） → 配置改成 `cmd /c npx ...`

详细见 `references/troubleshooting.md` 和 `references/known-issues.md`。
