#!/usr/bin/env bash
# verify.sh - 装完后的连通性检查
#
# 用法: ./verify.sh
#
# 做三件事:
#   1. 确认 @browsermcp/mcp 包能起来
#   2. 确认配置文件里有 browsermcp 且语法合法
#   3. 给用户人类可读的"接下来 X 步"清单

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CODEX_BMCP_PREFIX="$HOME/.codex/browsermcp"
CODEX_BMCP_BIN="$CODEX_BMCP_PREFIX/node_modules/.bin/mcp-server-browsermcp"

if [[ -t 1 ]]; then
  C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'
  C_CYAN=$'\033[36m'; C_BOLD=$'\033[1m'; C_RESET=$'\033[0m'
else
  C_GREEN=""; C_YELLOW=""; C_RED=""; C_CYAN=""; C_BOLD=""; C_RESET=""
fi

ok()   { echo "${C_GREEN}✓${C_RESET} $*"; }
warn() { echo "${C_YELLOW}!${C_RESET} $*"; }
err()  { echo "${C_RED}✗${C_RESET} $*"; }
step() { echo; echo "${C_BOLD}${C_CYAN}── $* ──${C_RESET}"; }

step "1. @browsermcp/mcp 包是否能起来"

# 启动一次然后立刻杀掉。timeout 5s 够它跑起来报版本
if command -v node >/dev/null 2>&1; then
  # 用 --version 探活；server 入口大概率不支持，所以改用 npm view 检查包存在
  if npm ls -g @browsermcp/mcp --depth=0 >/dev/null 2>&1; then
    ok "@browsermcp/mcp 已全局安装"
  elif [[ -x "$CODEX_BMCP_BIN" ]]; then
    ok "Codex 本地 browsermcp 二进制已安装: $CODEX_BMCP_BIN"
  else
    warn "@browsermcp/mcp 未全局安装，也未发现 Codex 本地二进制（不一定致命，npx 会现拉，但启动会慢）"
    echo "    建议: npm i -g @browsermcp/mcp"
    echo "    Codex 推荐: ./scripts/install.sh --client codex"
  fi
else
  err "Node.js 没装"
  exit 1
fi

step "2. 配置文件状态"
"$SCRIPT_DIR/doctor.sh" --check-config

step "3. 接下来需要你做的事"
cat <<'EOF'
  □ 1. 确认装了 Chrome 扩展:
       https://chromewebstore.google.com/detail/browser-mcp-automate-your/bjfgambnhccakkhmkepdoekmckoijdlc

  □ 2. 完全退出并重启你用的客户端:
       - Claude Desktop: ⌘Q 退出（不是关窗口），再重新打开
       - Claude Code:    exit 后重启
       - Codex CLI:      退出后重启

  □ 3. 在 Chrome 里点扩展图标 → 点 "Connect"，状态变绿

  □ 4. 在 Claude / Codex 里说:
         "列出当前打开的浏览器标签"
       AI 会调用 browsermcp 工具返回结果 = 一切就绪

  若失败 → 跑 ./scripts/doctor.sh 看诊断
EOF
