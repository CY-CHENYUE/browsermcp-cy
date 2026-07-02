# browsermcp-cy

> Claude Code / Claude Desktop / Codex CLI 用的 [Browser MCP](https://browsermcp.io/) **统一入口** skill — 一站式安装、诊断、使用。

## 这是什么

`browsermcp-cy` 是一个 [Claude Code skill](https://docs.claude.com/claude-code/skills)，把 [browsermcp.io](https://browsermcp.io/) 这个 MCP server 在 macOS / Windows 上的安装、配置、诊断、使用全流程包了起来。

**特别针对国内网络环境做了优化**——默认配置去掉 `@latest`、自动检测并切换到 npmmirror 镜像、预热包到本地缓存——直接干掉了 `Client closed` 这个新手最高频的坑。

对 Codex CLI，skill 会优先把 server 安装到 `~/.codex/browsermcp` 并让 `~/.codex/config.toml` 直接指向本地二进制，避免启动时通过 `npx` 联网冷拉包。

## 解决什么问题

跟着 [browsermcp.io 官方文档](https://docs.browsermcp.io/) 装的话，新手（尤其是 Windows + 国内）大概率会踩这些坑：

| 症状 | 真因 | 本 skill 的处理 |
|---|---|---|
| `Client closed` | `@latest` + 网络慢导致启动超时 | 默认配置不带 `@latest`，自动预热包 |
| Codex 卡在 `Starting MCP servers` | `npx` 冷启动要联网拉包 | Codex 配置指向 `~/.codex/browsermcp` 本地二进制 |
| `spawn npx ENOENT`（Windows） | Node 不能直接 spawn `.cmd` | Windows 配置自动包 `cmd /c` |
| 配置改了但 Claude 看不到 | JSON 语法 / BOM / 改错文件 | 自动备份 + 校验 + merge |
| 工具列出来但调不通 | 扩展没点 Connect | 引导用户去点 |
| 包下载卡死 | registry.npmjs.org 国内访问慢 | 自动建议切 npmmirror 并预热 |

## 安装

### 方式 A：通过 Claude Code（推荐）

把这个仓库 clone 到 Claude Code 的 skills 目录：

```bash
git clone https://github.com/CY-CHENYUE/browsermcp-cy ~/.claude/skills/browsermcp-cy
```

然后在 Claude Code 里说："**装 browsermcp**"，skill 会自动触发，引导你装。

### 方式 B：手动跑安装脚本（不用 Claude）

**macOS / Linux**：

```bash
git clone https://github.com/CY-CHENYUE/browsermcp-cy
cd browsermcp-cy
./scripts/install.sh
```

**Windows** (PowerShell)：

```powershell
git clone https://github.com/CY-CHENYUE/browsermcp-cy
cd browsermcp-cy
.\scripts\install.ps1
```

更多细节看 [INSTALL.md](INSTALL.md)。

## 覆盖的客户端

| 客户端 | macOS | Windows |
|---|---|---|
| Claude Desktop | ✅ | ✅ |
| Claude Code | ✅ | ✅ |
| Codex CLI | ✅ | ✅ |

Cursor / Windsurf / VS Code 暂不在 skill 自动配置范围内——但 `configs/` 里的模板可以手动复制。

## 装好之后

skill 不只是装好就退场，它还是你跟 browsermcp 打交道的**长期入口**：

- 出问题 → 在 Claude 里说"browsermcp 报错"或者"Client closed"，skill 触发，跑 `doctor.sh` 自动诊断
- 想用 → 直接描述任务，比如"帮我在公众号后台预览文章"，skill 触发并引导 Claude 用 `mcp__browsermcp__*` 工具操作你的真实 Chrome

## 仓库结构

```
browsermcp-cy/
├── SKILL.md                  # skill 入口（Claude 自动读）
├── README.md                 # 你正在读
├── INSTALL.md                # 不进 Claude 直接装的说明
├── references/
│   ├── install-guide.md      # 详细安装步骤
│   ├── troubleshooting.md    # 诊断决策树
│   ├── usage-patterns.md     # 工具使用手册
│   ├── known-issues.md       # 完整踩坑库（10 类问题）
│   ├── official-*.md         # 官方文档原文缓存
│   └── official-llms.txt
├── configs/                  # 各客户端配置模板
│   ├── claude-desktop.{macos,windows}.json
│   ├── claude-code.{macos,windows}.json
│   ├── codex.{macos,windows}.toml
│   └── README.md
└── scripts/
    ├── detect.sh             # 平台/客户端/状态探测
    ├── install.sh            # macOS/Linux 安装
    ├── install.ps1           # Windows 安装
    ├── doctor.sh             # 故障诊断 + 一键修复
    ├── verify.sh             # 装完连通性检查
    └── refresh-docs.sh       # 刷新官方文档缓存
```

## 触发关键词

skill 的 description 命中这些场景：

- `browsermcp-cy` / `browsermcp` / `browser mcp` / `浏览器 MCP`
- "装 browsermcp" / "配 browsermcp" / "browsermcp 报错"
- "Client closed" / "npx ENOENT"
- "用 browsermcp 操作浏览器" / "用我登录态的 Chrome"
- 隐式：当用户描述的任务**只能用真实登录态浏览器**完成（比如"帮我在我的飞书账号下发个文档"），skill 也会主动触发

## 跟其他浏览器类 skill 的边界

- `browse` / `gstack` → **headless** 浏览器，QA / 自动化测试
- `claude-in-chrome` → 扩展形态控制 Chrome，但不复用用户的真实标签页
- `web-devtools-cy` → DevTools 角度，性能审计 / debugging
- **`browsermcp-cy` → 唯一一个能复用用户当前真实浏览器登录态的方案**

如果任务需要"以我本人身份操作某个登录态网站"，用 browsermcp。其他用对应的 skill。

## License

MIT
