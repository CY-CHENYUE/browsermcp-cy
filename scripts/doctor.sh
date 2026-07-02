#!/usr/bin/env bash
# doctor.sh - browsermcp 故障诊断 + 一键修复
#
# 用法:
#   ./doctor.sh                        # 跑全套诊断
#   ./doctor.sh --fix-latest           # 修复 'Client closed' (删 @latest)
#   ./doctor.sh --check-config         # 只检查 JSON 语法 + BOM + 路径
#   ./doctor.sh --list-backups         # 列出 install 留下的备份
#
# Windows 下大部分修复请用 doctor.ps1（待补充）；本脚本主要在 macOS/Linux 跑

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ---------- 颜色 ----------
if [[ -t 1 ]]; then
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_CYAN=$'\033[36m'; C_BOLD=$'\033[1m'; C_RESET=$'\033[0m'
else
  C_RED=""; C_GREEN=""; C_YELLOW=""; C_CYAN=""; C_BOLD=""; C_RESET=""
fi

ok()   { echo "${C_GREEN}✓${C_RESET} $*"; }
warn() { echo "${C_YELLOW}!${C_RESET} $*"; }
err()  { echo "${C_RED}✗${C_RESET} $*" >&2; }
step() { echo; echo "${C_BOLD}${C_CYAN}── $* ──${C_RESET}"; }

# ---------- 平台 + 配置文件路径 ----------
OS_NAME="$(uname -s)"
case "$OS_NAME" in
  Darwin) PLATFORM="macos" ;;
  Linux)  PLATFORM="linux" ;;
  *) PLATFORM="other" ;;
esac

case "$PLATFORM" in
  macos) CD_PATH="$HOME/Library/Application Support/Claude/claude_desktop_config.json" ;;
  linux) CD_PATH="$HOME/.config/Claude/claude_desktop_config.json" ;;
  *) CD_PATH="" ;;
esac
CC_PATH="$HOME/.claude.json"
CX_PATH="$HOME/.codex/config.toml"

CONFIG_FILES=()
[[ -n "$CD_PATH" ]] && CONFIG_FILES+=("$CD_PATH")
CONFIG_FILES+=("$CC_PATH" "$CX_PATH")

CODEX_BMCP_PREFIX="$HOME/.codex/browsermcp"
CODEX_BMCP_PACKAGE="$CODEX_BMCP_PREFIX/node_modules/@browsermcp/mcp/package.json"
CODEX_BMCP_BIN="$CODEX_BMCP_PREFIX/node_modules/.bin/mcp-server-browsermcp"

toml_section() {
  local file="$1"
  local section="$2"
  [[ -f "$file" ]] || return 0
  awk -v section="$section" '
    $0 == section { in_section=1; print; next }
    in_section && /^\[/ { exit }
    in_section { print }
  ' "$file"
}

# ============================================================
# 子命令: --fix-latest
# 把所有客户端配置里 @browsermcp/mcp@latest 改成 @browsermcp/mcp
# ============================================================

cmd_fix_latest() {
  step "修复 'Client closed' - 删除 @latest"
  local changed=0
  for f in "${CONFIG_FILES[@]}"; do
    [[ -f "$f" ]] || continue
    if grep -q '@browsermcp/mcp@latest' "$f" 2>/dev/null; then
      local bak="${f}.bak.$(date +%Y%m%d-%H%M%S)"
      cp "$f" "$bak"
      ok "备份: $bak"
      # 直接字符串替换
      sed -i.tmp 's|@browsermcp/mcp@latest|@browsermcp/mcp|g' "$f"
      rm -f "${f}.tmp"
      ok "已修复: $f"
      changed=$((changed + 1))
    fi
  done
  if [[ $changed -eq 0 ]]; then
    ok "没有发现 @latest，无需修复"
  else
    echo
    warn "完全退出客户端再重启，配置才会重新加载"
    echo "  Claude Desktop: ⌘Q 退出后再开"
    echo "  Claude Code / Codex CLI: 重启会话"
  fi
}

# ============================================================
# 子命令: --check-config
# 检查所有配置文件的 JSON 语法 + BOM + 路径
# ============================================================

cmd_check_config() {
  step "配置文件语法检查"
  for f in "${CONFIG_FILES[@]}"; do
    if [[ ! -f "$f" ]]; then
      echo "  [跳过] 不存在: $f"
      continue
    fi
    # BOM 检查（前 3 字节是不是 EF BB BF）
    local first3
    first3="$(head -c 3 "$f" | od -An -tx1 | tr -d ' \n')"
    if [[ "$first3" == "efbbbf" ]]; then
      err "${f} 带 BOM（前 3 字节是 EF BB BF）"
      echo "    Windows 记事本会默认保存 BOM，Claude 解析会失败"
      echo "    修法: 用 VS Code 打开，右下角选 'UTF-8'（不带 BOM）重新保存"
    fi

    # JSON 语法
    case "$f" in
      *.json)
        if python3 -c "import json; json.load(open('$f'))" 2>/dev/null; then
          ok "JSON 合法: ${f}"
        else
          err "JSON 语法错误: ${f}"
          python3 -c "import json; json.load(open('$f'))" 2>&1 | head -3 | sed 's/^/    /'
        fi
        ;;
      *.toml)
        ok "存在: ${f}（TOML 语法不深查）"
        ;;
    esac
  done
}

# ============================================================
# 子命令: --list-backups
# ============================================================

cmd_list_backups() {
  step "已有备份"
  local found=0
  for f in "${CONFIG_FILES[@]}"; do
    local dir
    dir="$(dirname "$f")"
    local base
    base="$(basename "$f")"
    if [[ -d "$dir" ]]; then
      local matches
      matches="$(ls -t "$dir/${base}.bak."* 2>/dev/null || true)"
      if [[ -n "$matches" ]]; then
        echo
        echo "  原文件: $f"
        echo "$matches" | head -10 | sed 's/^/    /'
        found=1
      fi
    fi
  done
  [[ $found -eq 0 ]] && echo "  没有找到备份"
  echo
  echo "  恢复一个备份的方法:"
  echo "    cp <备份文件> <原文件>"
}

# ============================================================
# 默认: 全套诊断
# ============================================================

cmd_diagnose() {
  step "环境概览"
  "$SCRIPT_DIR/detect.sh"

  step "症状自检"

  # 检查 1: 是否有任何客户端配了 browsermcp
  local any_configured=0
  for f in "${CONFIG_FILES[@]}"; do
    [[ -f "$f" ]] || continue
    if grep -q 'browsermcp' "$f" 2>/dev/null; then
      any_configured=1
      ok "已在 $(basename "$f") 中配置 browsermcp"
    fi
  done
  if [[ $any_configured -eq 0 ]]; then
    warn "没有任何客户端配置了 browsermcp"
    echo "    跑 ./install.sh 开始安装"
    return
  fi

  # 检查 2: @latest 引发的 Client closed
  step "症状: Client closed?"
  local has_latest=0
  for f in "${CONFIG_FILES[@]}"; do
    [[ -f "$f" ]] || continue
    if grep -q '@browsermcp/mcp@latest' "$f" 2>/dev/null; then
      warn "$f 里还带着 @latest"
      has_latest=1
    fi
  done
  if [[ $has_latest -eq 1 ]]; then
    echo "    @latest 让 npx 每次启动都查 registry，国内常超时 → Client closed"
    echo "    一键修复: ./doctor.sh --fix-latest"
  else
    ok "没有 @latest"
  fi

  # 检查 2b: Codex CLI 是否还走 npx 冷启动
  step "症状: Codex CLI browsermcp 启动方式"
  if [[ -f "$CX_PATH" ]] && grep -q '^\[mcp_servers\.browsermcp\]' "$CX_PATH" 2>/dev/null; then
    local cx_section
    cx_section="$(toml_section "$CX_PATH" "[mcp_servers.browsermcp]")"
    if echo "$cx_section" | grep -q 'mcp-server-browsermcp'; then
      if [[ -x "$CODEX_BMCP_BIN" ]]; then
        ok "Codex CLI 使用本地 browsermcp 二进制: $CODEX_BMCP_BIN"
      else
        err "Codex CLI 配置指向本地二进制，但文件不存在或不可执行"
        echo "    修复: ./install.sh --client codex"
      fi
    elif echo "$cx_section" | grep -q 'command = "npx"'; then
      warn "Codex CLI 仍使用 npx 启动 browsermcp，网络差时会在 Starting MCP servers 阶段卡住"
      echo "    推荐修复: ./install.sh --client codex"
      echo "    这会安装到 $CODEX_BMCP_PREFIX，并把 Codex 配置改为直接启动本地二进制"
    else
      warn "Codex CLI 的 browsermcp 配置不是标准 npx，也不是本地二进制；请人工确认"
    fi
  else
    echo "  [跳过] Codex CLI 未配置 browsermcp"
  fi

  # 检查 3: BOM
  step "症状: 配置文件 BOM"
  local has_bom=0
  for f in "${CONFIG_FILES[@]}"; do
    [[ -f "$f" ]] || continue
    local first3
    first3="$(head -c 3 "$f" | od -An -tx1 | tr -d ' \n')"
    if [[ "$first3" == "efbbbf" ]]; then
      err "$f 带 BOM"
      has_bom=1
    fi
  done
  [[ $has_bom -eq 0 ]] && ok "没有 BOM"

  # 检查 4: JSON 语法
  step "症状: JSON 语法"
  local bad_json=0
  for f in "${CONFIG_FILES[@]}"; do
    [[ -f "$f" ]] || continue
    case "$f" in
      *.json)
        if ! python3 -c "import json; json.load(open('$f'))" 2>/dev/null; then
          err "JSON 语法错误: $f"
          bad_json=1
        fi
        ;;
    esac
  done
  [[ $bad_json -eq 0 ]] && ok "所有 JSON 语法合法"

  # 检查 5: Windows 特有 (spawn ENOENT)
  if [[ "$PLATFORM" == "windows" ]] || [[ "$PLATFORM" == "linux" ]]; then
    step "症状: Windows spawn ENOENT"
    local bad_command=0
    for f in "${CONFIG_FILES[@]}"; do
      [[ -f "$f" ]] || continue
      case "$f" in
        *.json)
          if grep -A2 '"browsermcp"' "$f" 2>/dev/null | grep -q '"command": "npx"'; then
            warn "$f 的 command 是 'npx' — Windows 上会 spawn ENOENT"
            echo "    应改为 \"command\": \"cmd\", \"args\": [\"/c\", \"npx\", ...]"
            bad_command=1
          fi
          ;;
      esac
    done
    [[ $bad_command -eq 0 ]] && ok "没有 Windows spawn 风险"
  fi

  # 检查 6: 网络
  step "症状: npm registry 网络"
  if command -v curl >/dev/null 2>&1; then
    if curl -sSI --max-time 5 https://registry.npmjs.org/ >/dev/null 2>&1; then
      ok "registry.npmjs.org 可达"
    else
      warn "registry.npmjs.org 不可达 — 建议切 npmmirror.com"
      echo "    npm config set registry https://registry.npmmirror.com"
    fi
  fi

  echo
  echo "${C_BOLD}全部检查完成。${C_RESET} 如有 warn/err，按提示修复或跑对应的 --fix 子命令"
}

# ---------- 入口 ----------
case "${1:-}" in
  --fix-latest)    cmd_fix_latest ;;
  --check-config)  cmd_check_config ;;
  --list-backups)  cmd_list_backups ;;
  ""|--diagnose)   cmd_diagnose ;;
  -h|--help)
    sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
    ;;
  *) err "未知参数: $1"; exit 1 ;;
esac
