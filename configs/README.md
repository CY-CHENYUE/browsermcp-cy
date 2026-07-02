# configs/ 目录说明

这里是各客户端各平台的 browsermcp **MCP 配置片段**模板。安装脚本会读取这些文件，merge 到用户现有配置中。

## 文件命名规则

`<client>.<platform>.<format>`

- `client`：`claude-desktop` / `claude-code` / `codex`
- `platform`：`macos` / `windows`（Linux 沿用 macos 模板）
- `format`：`json`（Claude Desktop / Code）或 `toml`（Codex CLI）

## 关键差异

### 跨平台差异：`@latest` 一律不带

官方默认配置是 `@browsermcp/mcp@latest`，但 `@latest` 会让 npx 每次启动都查询 npm registry 拿最新版本。国内网络下经常超时，导致 `Client closed` 错误。

**所有模板都去掉了 `@latest`**。Claude Desktop / Claude Code 首次安装时 install 脚本会预先 `npm i -g @browsermcp/mcp` 把包拉到本地缓存，启动时 npx 直接用缓存，是秒开。

如果以后想升级，手动跑 `npm i -g @browsermcp/mcp` 即可。

### Codex CLI 优先不用 `npx`

Codex CLI 在 macOS/Linux 上推荐安装到 `~/.codex/browsermcp` 并直接启动本地二进制，避免启动阶段临时联网：

```toml
[mcp_servers.browsermcp]
command = "/Users/<you>/.codex/browsermcp/node_modules/.bin/mcp-server-browsermcp"
```

`configs/codex.macos.toml` 使用 `/bin/sh -lc` 写法作为可复制的通用模板；`scripts/install.sh --client codex` 会写入更直接的绝对路径配置。

### Windows 一律走 `cmd /c` 包装

Node.js 的 `child_process.spawn()` 在 Windows 上**不会**通过 PATHEXT 解析 `.cmd`，会直接报 `spawn npx ENOENT`。所有 Windows 模板都用 `cmd /c npx ...` 形式包一层，让 Windows 的命令解释器去找 `npx.cmd`。

### Codex CLI 用 TOML，不是 JSON

Claude Desktop / Claude Code 都是 JSON 配置。**Codex CLI 用 TOML 格式**（`~/.codex/config.toml`），section 是 `[mcp_servers.<name>]`。这是最容易写错的地方。

不要添加 `[mcp_servers.codex_apps]`。`codex_apps` 是 Codex 内置 Apps/Connectors 启动项，出现在 `Starting MCP servers` 里是正常提示；手写到 TOML 里会因为没有合法 stdio/http transport 而报 `invalid transport`。
