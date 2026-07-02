---
name: browsermcp-cy
description: browsermcp.io 浏览器 MCP 的统一入口——一站式完成安装、配置、诊断和使用。当用户提到 "browsermcp-cy"、"browsermcp"、"browser mcp"、"浏览器 MCP"、"装 browsermcp"、"配 browsermcp"、"browsermcp 报错"、"Client closed"、"npx ENOENT"、"用 browsermcp 操作浏览器"、"用我登录态的 Chrome"、"用 Chrome 扩展自动化" 时必须触发本 skill。本 skill 覆盖 macOS / Windows + Claude Desktop / Claude Code / Codex CLI 三客户端 + Chrome 扩展的完整流程：首次使用自动检测并引导安装（含国内网络环境优化）；已装好则按官方文档 + 踩坑库指引 Claude 正确调用 mcp__browsermcp__* 工具完成浏览器操作。即使用户没明确说 "用 browsermcp"，只要请求场景是 "需要用真实登录态的 Chrome 操作页面"（如 "帮我在公众号后台发文"、"用我账号在淘宝下个单"），也应主动触发本 skill —— 这是 browsermcp 区别于 headless 浏览器（browse / gstack）和扩展形态 Chrome 控制（claude-in-chrome）的核心差异：唯一一个能复用用户当前真实浏览器登录态的方案。
license: MIT
---

# browsermcp-cy

browsermcp.io 是一个允许 AI 通过 Chrome 扩展操作用户**真实浏览器标签页**的 MCP server。本 skill 是它在 macOS / Windows 上的安装、配置、诊断、使用统一入口。

## 为什么需要这个 skill

browsermcp.io 官方文档对新手不够友好——尤其在 Windows 和国内网络环境下，原文配置直接照搬经常踩坑：

- `spawn npx ENOENT`（Windows 上 node 不能直接 spawn `.cmd`）
- `Client closed`（`@latest` 触发每次启动拉网络，国内常超时）
- Codex CLI `npx` 冷启动卡在 `Starting MCP servers`（尤其网络不可达时）
- JSON 配置改了但 Claude 看不到（BOM / 路径 / Roaming 错位）
- 扩展装了但没点 Connect，工具列表是空的

本 skill 把这些坑全部处理掉，并且作为一个**长期入口**：用户记住 `browsermcp-cy` 这个名字，以后所有跟 browsermcp 相关的事——装、修、用——都走这里。

## 路由：先判断当前处于哪个状态

收到触发后，**第一步永远是探活**：检查工具列表里有没有 `mcp__browsermcp__*` 开头的工具。

| 状态 | 表现 | 走哪个流程 |
|---|---|---|
| **未安装** | 工具列表里完全没有 `mcp__browsermcp__*` | → "首次安装"流程 |
| **已安装但有问题** | 工具列表里有，但调用报错 / 没反应 / 工具不全 | → "诊断"流程 |
| **已安装且正常** | 工具能正常调用 | → "使用"流程 |
| **用户明确要装/配/修** | 用户说 "装 browsermcp"、"配 browsermcp"、"修一下 browsermcp" | 按用户意图直接进对应流程 |

下面三个流程的详细操作步骤分别在三个 references 里，按需读取——**不要全部一次性读进来**。

## 流程 A：首次安装

**读 `references/install-guide.md`**。这是一份完整的引导清单，会带你做：

1. 检测平台（macOS / Windows / Linux）和已装的 AI 客户端（Claude Desktop / Claude Code / Codex CLI）
2. 检测 Node.js 是否安装、版本是否够（≥ 18）
3. **检测网络**：能不能正常连接 npm registry？连不上就建议切国内镜像
4. 让用户选要装到哪个客户端
5. 跑对应平台的安装脚本：`scripts/install.sh`（mac/Linux）或 `scripts/install.ps1`（Windows）
6. 引导装 Chrome 扩展 + 点 Connect
7. 引导完全退出 + 重启客户端
8. 跑 `scripts/verify.sh` 确认装好

**关键说明给 Claude**：脚本会自动 merge 用户现有的 MCP 配置（不会覆盖！），写之前会备份到 `<config>.bak.<时间戳>`。如果脚本检测到现有配置 JSON 语法已经挂掉，会停下让用户先修复，**不要硬写**。

**首次安装后的体验断点（必须告诉用户）**：装完后**必须完全退出 Claude 客户端再开**，工具才会出现。Mac 上"关窗口"≠退出，要 ⌘Q 或菜单栏 Quit。Windows 上要从托盘退出。这一轮对话里**不能**直接调 `mcp__browsermcp__*` 工具（它还没注册进 Claude），下次对话才行。

## 流程 B：诊断已装但不工作

**读 `references/troubleshooting.md`**。这是按症状组织的决策树：

| 症状 | 最可能根因 | 一键修法 |
|---|---|---|
| `Client closed` / MCP 显示红色 / 工具不出现 | `@latest` + 网络慢导致启动超时 | 配置里删掉 `@latest`，跑 `scripts/doctor.sh --fix-latest` |
| Codex CLI 卡在 `Starting MCP servers` 的 `browsermcp` | `npx` 冷启动要联网拉包 | 跑 `scripts/install.sh --client codex`，改为 `~/.codex/browsermcp` 本地二进制 |
| `spawn npx ENOENT`（Windows） | Node 不能直接 spawn `.cmd` | 配置改成 `cmd /c npx ...`，跑 `scripts/doctor.sh --fix-windows-spawn` |
| 配置改了但 Claude 完全看不到 | JSON 语法 / BOM / 改错文件 | 跑 `scripts/doctor.sh --check-config` |
| 工具列出来了但调用没反应 | Chrome 扩展没点 Connect | 引导用户去扩展弹窗点 Connect |
| 报错"server started twice" | Claude Desktop 自身 bug | 官方原文：忽略即可，**实际还能用** |

不在这张表里的错误：读 `references/known-issues.md` 完整踩坑库。

## 流程 C：日常使用（已装好）

**读 `references/usage-patterns.md`**。它给出常见任务的工具调用模式：

- **看当前页面**：`mcp__browsermcp__browser_snapshot`（拿到 DOM 结构）
- **点击**：`mcp__browsermcp__browser_click`（基于 snapshot 里的 ref）
- **输入**：`mcp__browsermcp__browser_type`
- **导航**：`mcp__browsermcp__browser_navigate`
- **截图**：`mcp__browsermcp__browser_screenshot`
- **等待**：`mcp__browsermcp__browser_wait`

**关键操作模式**（这点很重要，新手最容易踩）：

1. **永远先 snapshot 再操作**。不要凭直觉猜元素位置——先 `browser_snapshot` 拿到当前页面的可交互元素清单和 ref，再用 ref 去点击/输入。这跟 Selenium / Puppeteer 的"先找元素再操作"是同一个思路。

2. **一次操作做一件事**。点击了按钮、提交了表单后，**重新 snapshot 一次**再做下一步——因为页面状态可能变了，旧的 ref 失效。

3. **优先 snapshot，万不得已才 screenshot**。screenshot 是给"必须看图"的场景（比如让用户确认效果），snapshot 是结构化的、给 AI 推理用的，**便宜得多**。

4. **不要假设页面已经加载完**。复杂 SPA 要 `browser_wait` 几秒，或者反复 snapshot 检查关键元素是否出现。

## 一些跨流程都用到的关键事实

### 客户端配置文件位置

| 客户端 | macOS | Windows |
|---|---|---|
| Claude Desktop | `~/Library/Application Support/Claude/claude_desktop_config.json` | `%APPDATA%\Claude\claude_desktop_config.json` |
| Claude Code | `~/.claude.json` 或项目 `.mcp.json` | `%USERPROFILE%\.claude.json` 或项目 `.mcp.json` |
| Codex CLI | `~/.codex/config.toml` | `%USERPROFILE%\.codex\config.toml` |

**注意**：Codex CLI 用的是 **TOML 格式**，不是 JSON！

### 正确的配置长什么样

**macOS / Linux**（JSON）：
```json
{
  "mcpServers": {
    "browsermcp": {
      "command": "npx",
      "args": ["@browsermcp/mcp"]
    }
  }
}
```

**Windows**（JSON，注意 `cmd /c` 包装 + 去掉 `@latest`）：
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

**Codex CLI - macOS**（TOML，推荐由 `scripts/install.sh --client codex` 生成绝对路径）：
```toml
[mcp_servers.browsermcp]
command = "/Users/<you>/.codex/browsermcp/node_modules/.bin/mcp-server-browsermcp"
```

**Codex CLI - Windows**（TOML）：
```toml
[mcp_servers.browsermcp]
command = "cmd"
args = ["/c", "npx", "@browsermcp/mcp"]
```

**为什么默认不带 `@latest`**：官方默认配置是 `@browsermcp/mcp@latest`，但 `@latest` 会让 npx 每次启动都查 registry 拿最新版本，国内网络下经常超时导致 `Client closed`。去掉 `@latest` 后用本地缓存，启动是秒开。如果你要升级，手动跑 `npm i -g @browsermcp/mcp` 即可。这是官方 troubleshooting 文档亲自推荐的修法。

**Codex CLI 额外规则**：macOS/Linux 上优先把包安装到 `~/.codex/browsermcp`，再让 `~/.codex/config.toml` 直接指向 `node_modules/.bin/mcp-server-browsermcp`。这比 `npx` 更稳定，不依赖启动时网络，也不会要求写 `/usr/local` 全局 npm 目录。不要手写 `[mcp_servers.codex_apps]`：`codex_apps` 是 Codex 内置 Apps/Connectors 启动项，启动时短暂显示是正常提示；手写到 config 里反而会触发 `invalid transport`。

### Chrome 扩展是必需的

browsermcp 的架构是**两端**：MCP server（跑在 Claude 进程里）+ Chrome 扩展（跑在用户浏览器里），两边通过本地 WebSocket 通信。**只装 server 不装扩展，工具能列出来但调用全部失败**。扩展安装链接在 `references/install-guide.md` 里。

### 国内用户必看

如果用户在国内（或者检测到 `npm config get registry` 不是镜像源）：

```bash
# 推荐设置
npm config set registry https://registry.npmmirror.com

# Claude/Claude Code 预热包，避免 npx 冷启动
npm i -g @browsermcp/mcp

# Codex CLI 推荐专用本地安装
npm install --prefix ~/.codex/browsermcp @browsermcp/mcp
```

预热完之后，Claude/Claude Code 配置里就算用 npx 也能秒开（用本地缓存）；Codex CLI 则直接启动本地二进制。

## 文件清单

```
browsermcp-cy/
├── SKILL.md                              ← 你正在读的入口
├── README.md                             ← GitHub 仓库门面
├── INSTALL.md                            ← 给"不进 Claude 直接装"的用户看
├── references/
│   ├── install-guide.md                  ← 流程 A 的详细步骤
│   ├── troubleshooting.md                ← 流程 B 的决策树
│   ├── usage-patterns.md                 ← 流程 C 的工具使用手册
│   ├── known-issues.md                   ← 全面踩坑库
│   ├── official-setup-server.md          ← 官方原文缓存
│   ├── official-setup-extension.md
│   └── official-troubleshooting.md
├── configs/                              ← 各客户端配置模板
│   ├── claude-desktop.macos.json
│   ├── claude-desktop.windows.json
│   ├── claude-code.macos.json
│   ├── claude-code.windows.json
│   ├── codex.macos.toml
│   └── codex.windows.toml
└── scripts/
    ├── detect.sh                         ← 平台 / 客户端 / 已装状态探测
    ├── install.sh                        ← macOS/Linux 安装
    ├── install.ps1                       ← Windows 安装
    ├── doctor.sh                         ← 诊断 + 一键修复
    ├── verify.sh                         ← 装完连通性检查
    └── refresh-docs.sh                   ← 重抓官方文档
```

## 给 Claude 的一些原则提醒

- **优先用脚本，少写自由发挥的 shell**。安装、检测、诊断这些事 `scripts/` 里都有，直接调；自己临时拼 `awk`/`sed` 容易踩 macOS 和 Windows 差异的坑。
- **改配置文件前必须备份**。脚本默认会备份；如果你确实需要手动改，**先备份再改**。
- **JSON 改了一定要先验证语法再保存**。一个少逗号能毁掉用户所有 MCP。
- **Codex CLI 是 TOML，不是 JSON**。这是最容易记错的点。
- **首次安装后必须提示用户重启客户端**。不重启工具不会出现，用户会以为没装好。
