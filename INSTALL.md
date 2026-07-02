# browsermcp-cy 安装指南（脱离 Claude 直接装）

> 这份文档给"我不想先进 Claude，直接在终端把 browsermcp 装好"的用户看。
>
> 如果你想让 Claude 自己引导你装，看 [README.md](README.md) 里的"方式 A"。

## 前置要求

- **Node.js ≥ 18** —— [https://nodejs.org/](https://nodejs.org/) 下 LTS 版
- **Google Chrome**（用其他 Chromium 内核浏览器装 Browser MCP 扩展也行）
- **macOS / Windows** —— Linux 也支持，但客户端配置路径要参考 macOS

---

## macOS / Linux

```bash
# 1. 克隆仓库
git clone https://github.com/CY-CHENYUE/browsermcp-cy
cd browsermcp-cy

# 2. 跑安装脚本
./scripts/install.sh
# 或者直接指定客户端：
# ./scripts/install.sh --client claude-desktop
# ./scripts/install.sh --client claude-code
# ./scripts/install.sh --client codex
# ./scripts/install.sh --client all

# 3. 安装 Chrome 扩展
# https://chromewebstore.google.com/detail/browser-mcp-automate-your/bjfgambnhccakkhmkepdoekmckoijdlc

# 4. 完全退出客户端（⌘Q）再重启
# 5. 在 Chrome 扩展弹窗点 Connect
```

预演一遍不实际改文件：

```bash
./scripts/install.sh --client all --dry-run
```

---

## Windows

打开 **PowerShell**（**不是 cmd**），跑：

```powershell
# 1. 克隆仓库
git clone https://github.com/CY-CHENYUE/browsermcp-cy
cd browsermcp-cy

# 2. 跑安装脚本
.\scripts\install.ps1
# 或者直接指定：
# .\scripts\install.ps1 -Client claude-desktop
# .\scripts\install.ps1 -Client all

# 3. 安装 Chrome 扩展（同 macOS 链接）

# 4. 任务栏托盘退出 Claude Desktop（不是关窗口）再重启

# 5. 在 Chrome 扩展弹窗点 Connect
```

如果 PowerShell 拒绝跑脚本（"execution policy"），临时放行：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

---

## 安装脚本会做什么

1. 检测 Node.js / npm / 客户端配置文件 / 网络可达性
2. **检测国内网络**：如果 npmjs.org 不可达 + npmmirror 可达，建议切镜像
3. **预下载 `@browsermcp/mcp` 包**到本地（避免 `Client closed` 超时）
4. 让你选要装到哪个客户端（Claude Desktop / Claude Code / Codex CLI / 全部）
5. **备份**现有配置到 `<config>.bak.<时间戳>`
6. **校验 JSON 语法**，挂了就停下不强写
7. **merge** browsermcp 配置到现有 `mcpServers`（**不覆盖其他 MCP**）
8. Codex CLI 会安装到 `~/.codex/browsermcp`，并把 TOML 配置更新为直接启动本地二进制
9. 给你清晰的"接下来 X 步"清单

---

## 完全手动安装

如果你不想跑脚本（要审计 / 公司环境 / 等等），可以手动做：

### Step 1: 装 Node.js + 预热包

```bash
# 国内用户先切镜像
npm config set registry https://registry.npmmirror.com

# 全局装 browsermcp
npm i -g @browsermcp/mcp

# 如果目标是 Codex CLI，推荐用 Codex 专用目录
npm install --prefix ~/.codex/browsermcp @browsermcp/mcp
```

### Step 2: 改对应客户端配置

把 `configs/` 里对应的模板内容贴到你的配置文件：

| 客户端 | 配置文件路径（macOS） | 配置文件路径（Windows） |
|---|---|---|
| Claude Desktop | `~/Library/Application Support/Claude/claude_desktop_config.json` | `%APPDATA%\Claude\claude_desktop_config.json` |
| Claude Code | `~/.claude.json` 或项目 `.mcp.json` | `%USERPROFILE%\.claude.json` |
| Codex CLI | `~/.codex/config.toml` | `%USERPROFILE%\.codex\config.toml` |

**注意**：

- **JSON 文件必须 UTF-8 不带 BOM**。Windows 用记事本编辑会引入 BOM，导致 Claude 解析失败。**用 VS Code 编辑**。
- **merge 不要覆盖**：如果你已经有别的 MCP server，把 browsermcp 加到 `mcpServers` 下面，**保留其他 server**。
- **Codex CLI 是 TOML，不是 JSON**。
- **不要手写 `[mcp_servers.codex_apps]`**。`codex_apps` 是 Codex 内置启动项，短暂显示是正常提示；写进 TOML 会导致 `invalid transport`。

### Step 3: 装 Chrome 扩展

[https://chromewebstore.google.com/detail/browser-mcp-automate-your/bjfgambnhccakkhmkepdoekmckoijdlc](https://chromewebstore.google.com/detail/browser-mcp-automate-your/bjfgambnhccakkhmkepdoekmckoijdlc)

### Step 4: 完全退出并重启客户端

- Claude Desktop macOS: `⌘Q`（不是关窗口）
- Claude Desktop Windows: 任务栏托盘 → 右键 → Quit
- Claude Code / Codex CLI: `exit` 退出当前会话再重启

### Step 5: 在 Chrome 扩展点 Connect

工具栏点 Browser MCP 扩展图标 → 弹窗里点 "Connect" → 状态变绿。

### Step 6: 验证

在 Claude / Codex 里说："列出当前打开的浏览器标签"。AI 调用 `mcp__browsermcp__*` 工具成功 = 一切就绪。

---

## 出问题

```bash
./scripts/doctor.sh
```

它会自动检测 6 类常见症状并给出修法。详细参考 [`references/troubleshooting.md`](references/troubleshooting.md) 和 [`references/known-issues.md`](references/known-issues.md)。

---

## 卸载

```bash
# 1. 从客户端配置里删 browsermcp section（用脚本备份过的 .bak.* 恢复）
ls ~/Library/Application\ Support/Claude/*.bak.* 2>/dev/null
ls ~/.claude.json.bak.* 2>/dev/null
ls ~/.codex/config.toml.bak.* 2>/dev/null

# 选最近的一个备份恢复:
cp <备份文件> <原文件>

# 2. 卸载全局包
npm uninstall -g @browsermcp/mcp

# 如果装过 Codex 专用本地包，也可以删除
rm -rf ~/.codex/browsermcp

# 3. 从 Chrome 里删 Browser MCP 扩展
# chrome://extensions/

# 4. （可选）删本 skill 目录
rm -rf ~/.claude/skills/browsermcp-cy
```
