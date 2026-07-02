#!/usr/bin/env bash
# install.sh - browsermcp 一键安装（macOS / Linux）
#
# 用法:
#   ./install.sh                          # 交互式
#   ./install.sh --client claude-desktop  # 装到指定客户端
#   ./install.sh --client all             # 装到所有客户端
#   ./install.sh --dry-run                # 只显示要做什么
#   ./install.sh --use-china-mirror       # 切国内镜像
#   ./install.sh --no-prefetch            # 不预装 @browsermcp/mcp 包
#
# 兼容 macOS 默认 bash 3.2

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"
CONFIGS_DIR="$SKILL_DIR/configs"
CODEX_BMCP_PREFIX="$HOME/.codex/browsermcp"
CODEX_BMCP_BIN="$CODEX_BMCP_PREFIX/node_modules/.bin/mcp-server-browsermcp"

CLIENT=""
DRY_RUN=0
USE_CHINA_MIRROR=0
NO_PREFETCH=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --client) CLIENT="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --use-china-mirror) USE_CHINA_MIRROR=1; shift ;;
    --no-prefetch) NO_PREFETCH=1; shift ;;
    -h|--help)
      sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 1 ;;
  esac
done

# ---------- 颜色输出 ----------
if [[ -t 1 ]]; then
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_CYAN=$'\033[36m'; C_BOLD=$'\033[1m'; C_RESET=$'\033[0m'
else
  C_RED=""; C_GREEN=""; C_YELLOW=""; C_CYAN=""; C_BOLD=""; C_RESET=""
fi

ok()    { echo "${C_GREEN}✓${C_RESET} $*"; }
warn()  { echo "${C_YELLOW}!${C_RESET} $*"; }
err()   { echo "${C_RED}✗${C_RESET} $*" >&2; }
step()  { echo; echo "${C_BOLD}${C_CYAN}── $* ──${C_RESET}"; }
info()  { echo "  $*"; }

run() {
  if [[ $DRY_RUN -eq 1 ]]; then
    echo "  [dry-run] $*"
  else
    eval "$@"
  fi
}

# ---------- 平台 ----------
OS_NAME="$(uname -s)"
case "$OS_NAME" in
  Darwin) PLATFORM="macos" ;;
  Linux)  PLATFORM="linux" ;;
  *) err "本脚本只支持 macOS/Linux。Windows 请用 install.ps1"; exit 1 ;;
esac

step "环境检查"
"$SCRIPT_DIR/detect.sh" || { err "detect.sh 失败"; exit 1; }

# ---------- 检查 Node.js ----------
if ! command -v node >/dev/null 2>&1; then
  err "Node.js 没装"
  info "安装方法:"
  if [[ "$PLATFORM" == "macos" ]]; then
    info "  brew install node    # 推荐"
    info "  或者从 https://nodejs.org/ 下载安装包"
  else
    info "  从 https://nodejs.org/ 或者用包管理器装"
  fi
  exit 1
fi

NODE_VER="$(node -v)"
NODE_MAJOR="$(echo "$NODE_VER" | sed -E 's/^v([0-9]+).*/\1/')"
if [[ $NODE_MAJOR -lt 18 ]]; then
  err "Node.js 版本太低: $NODE_VER（需要 ≥18）"
  exit 1
fi
ok "Node.js $NODE_VER"

# ---------- 网络 / 镜像 ----------
step "网络环境"

NPMJS_OK=0
NPMMIRROR_OK=0
if curl -sSI --max-time 5 https://registry.npmjs.org/ >/dev/null 2>&1; then
  NPMJS_OK=1; ok "registry.npmjs.org 可达"
else
  warn "registry.npmjs.org 不可达"
fi
if curl -sSI --max-time 5 https://registry.npmmirror.com/ >/dev/null 2>&1; then
  NPMMIRROR_OK=1; ok "registry.npmmirror.com 可达"
fi

CURRENT_REGISTRY="$(npm config get registry 2>/dev/null || echo unknown)"
info "当前 registry: $CURRENT_REGISTRY"

# 自动切换条件: npmjs 不可达且 npmmirror 可达且当前不是国内镜像
if [[ $USE_CHINA_MIRROR -eq 1 ]] || \
   ( [[ $NPMJS_OK -eq 0 ]] && [[ $NPMMIRROR_OK -eq 1 ]] && [[ "$CURRENT_REGISTRY" != *npmmirror* ]] ); then
  warn "建议切换到国内镜像（npmjs.org 不可达 / 慢）"
  if [[ $DRY_RUN -eq 1 ]] || [[ $USE_CHINA_MIRROR -eq 1 ]]; then
    DO_SWITCH=1
  else
    read -r -p "  切到 npmmirror.com? [Y/n] " ans
    [[ "$ans" =~ ^[Nn]$ ]] && DO_SWITCH=0 || DO_SWITCH=1
  fi
  if [[ ${DO_SWITCH:-0} -eq 1 ]]; then
    run "npm config set registry https://registry.npmmirror.com"
    ok "已切换 registry 到 npmmirror.com"
  fi
fi

# ---------- 选择客户端 ----------
step "选择要配置的客户端"

if [[ -z "$CLIENT" ]]; then
  info "1) Claude Desktop"
  info "2) Claude Code"
  info "3) Codex CLI"
  info "4) 全部"
  read -r -p "请选 [1-4]: " CHOICE
  case "$CHOICE" in
    1) CLIENT="claude-desktop" ;;
    2) CLIENT="claude-code" ;;
    3) CLIENT="codex" ;;
    4) CLIENT="all" ;;
    *) err "无效选择"; exit 1 ;;
  esac
fi
ok "目标客户端: $CLIENT"

# ---------- 预下载 @browsermcp/mcp ----------
if [[ $NO_PREFETCH -eq 0 ]]; then
  case "$CLIENT" in
    codex)
      step "预下载 @browsermcp/mcp 包"
      info "Codex CLI 使用 ~/.codex/browsermcp 专用安装，跳过全局 npm 预下载"
      ;;
    *)
      step "预下载 @browsermcp/mcp 包"
      if npm ls -g @browsermcp/mcp --depth=0 >/dev/null 2>&1; then
        ok "@browsermcp/mcp 已全局安装"
      else
        info "首次安装，可能需要几秒到几十秒..."
        if run "npm i -g @browsermcp/mcp"; then
          ok "@browsermcp/mcp 已下载到本地"
          info "（这步是为了避免每次启动时 npx 都查 registry，导致 'Client closed' 超时）"
        else
          warn "npm install 失败——但不阻塞，npx 第一次启动时还会再拉一次"
        fi
      fi
      ;;
  esac
fi

# ---------- 配置注入函数 ----------

# 用 Python 把 browsermcp JSON 片段 merge 到现有配置；不存在则创建
merge_json_config() {
  local config_path="$1"
  local template_path="$2"

  mkdir -p "$(dirname "$config_path")"

  if [[ -f "$config_path" ]]; then
    # 备份
    local bak="${config_path}.bak.$(date +%Y%m%d-%H%M%S)"
    run "cp \"$config_path\" \"$bak\""
    ok "已备份: $bak"

    # 校验 JSON
    if ! python3 -c "import json; json.load(open('$config_path'))" 2>/dev/null; then
      err "现有 JSON 语法挂了，不敢自动改: $config_path"
      info "请先手动修复 JSON 语法（或恢复备份），再跑本脚本"
      return 1
    fi
  fi

  if [[ $DRY_RUN -eq 1 ]]; then
    echo "  [dry-run] 会把 $template_path merge 到 $config_path"
    return 0
  fi

  python3 - "$config_path" "$template_path" <<'PYEOF'
import json, sys, os
config_path, template_path = sys.argv[1], sys.argv[2]
with open(template_path) as f:
    template = json.load(f)
if os.path.exists(config_path):
    with open(config_path) as f:
        existing = json.load(f)
else:
    existing = {}
existing.setdefault("mcpServers", {})
existing["mcpServers"]["browsermcp"] = template["mcpServers"]["browsermcp"]
with open(config_path, 'w') as f:
    json.dump(existing, f, indent=2, ensure_ascii=False)
    f.write("\n")
print(f"  已写入: {config_path}")
PYEOF
}

# TOML 用 append 模式：如果 section 已存在，停下报错；不存在则追加
append_toml_config() {
  local config_path="$1"
  local template_path="$2"

  mkdir -p "$(dirname "$config_path")"

  if [[ -f "$config_path" ]]; then
    if grep -q '^\[mcp_servers\.browsermcp\]' "$config_path" 2>/dev/null; then
      warn "$config_path 里已经有 [mcp_servers.browsermcp] section"
      info "请手动确认是否需要更新，本脚本不覆盖已存在的 section"
      return 0
    fi
    local bak="${config_path}.bak.$(date +%Y%m%d-%H%M%S)"
    run "cp \"$config_path\" \"$bak\""
    ok "已备份: $bak"
  fi

  if [[ $DRY_RUN -eq 1 ]]; then
    echo "  [dry-run] 会把 $template_path 追加到 $config_path"
    return 0
  fi

  # 追加前确保文件末尾有空行
  if [[ -f "$config_path" ]] && [[ -n "$(tail -c1 "$config_path")" ]]; then
    echo "" >> "$config_path"
  fi
  echo "" >> "$config_path"
  cat "$template_path" >> "$config_path"
  ok "已追加到: $config_path"
}

install_codex_local_package() {
  step "安装 Codex 专用 browsermcp 包"
  if [[ -x "$CODEX_BMCP_BIN" ]]; then
    ok "Codex 本地二进制已存在: $CODEX_BMCP_BIN"
    return 0
  fi
  info "安装位置: $CODEX_BMCP_PREFIX"
  info "这会避免 Codex 启动时通过 npx 临时联网拉包"
  if run "npm install --prefix \"$CODEX_BMCP_PREFIX\" @browsermcp/mcp"; then
    ok "Codex 本地 browsermcp 已安装"
    return 0
  fi
  err "Codex 本地 browsermcp 安装失败"
  info "可以先修 npm 网络/镜像后重试: ./scripts/install.sh --client codex --use-china-mirror"
  return 1
}

write_codex_local_config() {
  local config_path="$1"
  local command_path="$2"

  mkdir -p "$(dirname "$config_path")"

  if [[ -f "$config_path" ]]; then
    local bak="${config_path}.bak.$(date +%Y%m%d-%H%M%S)"
    run "cp \"$config_path\" \"$bak\""
    ok "已备份: $bak"
  fi

  if [[ $DRY_RUN -eq 1 ]]; then
    echo "  [dry-run] 会把 [mcp_servers.browsermcp] 更新为:"
    echo "            command = \"$command_path\""
    return 0
  fi

  if command -v codex >/dev/null 2>&1; then
    codex mcp remove browsermcp >/dev/null 2>&1 || true
    if codex mcp add browsermcp -- "$command_path"; then
      ok "已通过 codex mcp 写入本地二进制配置"
      return 0
    fi
    warn "codex mcp add 失败，改用文件级 fallback 写入"
  fi

  python3 - "$config_path" "$command_path" <<'PYEOF'
import os
import sys

config_path, command_path = sys.argv[1], sys.argv[2]
lines = []
if os.path.exists(config_path):
    with open(config_path, encoding="utf-8") as f:
        lines = f.readlines()

out = []
skip = False
for line in lines:
    stripped = line.strip()
    if stripped == "[mcp_servers.browsermcp]":
        skip = True
        continue
    if skip and stripped.startswith("[") and stripped.endswith("]"):
        skip = False
    if not skip:
        out.append(line)

while out and out[-1].strip() == "":
    out.pop()

out.append("\n\n[mcp_servers.browsermcp]\n")
out.append(f'command = "{command_path}"\n')

with open(config_path, "w", encoding="utf-8") as f:
    f.writelines(out)
PYEOF
  ok "已写入 Codex 本地二进制配置: $config_path"
}

# ---------- 客户端路径解析 ----------

case "$PLATFORM" in
  macos)
    CD_PATH="$HOME/Library/Application Support/Claude/claude_desktop_config.json"
    ;;
  linux)
    CD_PATH="$HOME/.config/Claude/claude_desktop_config.json"
    ;;
esac
CC_PATH="$HOME/.claude.json"
CX_PATH="$HOME/.codex/config.toml"

# ---------- 注入各客户端 ----------

install_claude_desktop() {
  step "配置 Claude Desktop"
  info "配置文件: $CD_PATH"
  merge_json_config "$CD_PATH" "$CONFIGS_DIR/claude-desktop.macos.json"
}

install_claude_code() {
  step "配置 Claude Code"
  info "配置文件: $CC_PATH"
  merge_json_config "$CC_PATH" "$CONFIGS_DIR/claude-code.macos.json"
}

install_codex() {
  step "配置 Codex CLI"
  info "配置文件: $CX_PATH"
  if [[ $NO_PREFETCH -eq 0 ]]; then
    install_codex_local_package || return 1
    write_codex_local_config "$CX_PATH" "$CODEX_BMCP_BIN"
  else
    warn "已指定 --no-prefetch，只写入通用本地二进制模板；请确保 ~/.codex/browsermcp 已安装"
    append_toml_config "$CX_PATH" "$CONFIGS_DIR/codex.macos.toml"
  fi
}

case "$CLIENT" in
  claude-desktop) install_claude_desktop ;;
  claude-code)    install_claude_code ;;
  codex)          install_codex ;;
  all)
    install_claude_desktop
    install_claude_code
    install_codex
    ;;
  *) err "未知客户端: $CLIENT"; exit 1 ;;
esac

# ---------- 收尾提示 ----------
step "下一步（必做）"

echo "${C_BOLD}1. 安装 Chrome 扩展${C_RESET}"
info "   打开: https://chromewebstore.google.com/detail/browser-mcp-automate-your/bjfgambnhccakkhmkepdoekmckoijdlc"
info "   或在 Chrome Web Store 搜索 'Browser MCP'"

echo
echo "${C_BOLD}2. 完全退出并重启客户端${C_RESET}"
case "$CLIENT" in
  claude-desktop|all)
    info "   Claude Desktop: ⌘Q 退出（不是关窗口），再重新打开"
    ;;
esac
case "$CLIENT" in
  claude-code|all)
    info "   Claude Code: 重启当前会话（exit 后再 claude）"
    ;;
esac
case "$CLIENT" in
  codex|all)
    info "   Codex CLI: 退出当前会话后重启"
    ;;
esac

echo
echo "${C_BOLD}3. 在 Chrome 里点扩展图标 → 点 'Connect'${C_RESET}"
info "   把当前标签页连到 MCP server。所有浏览器操作都在这个标签页上执行。"

echo
echo "${C_BOLD}4. 验证${C_RESET}"
info "   在 Claude / Codex 里说 '列出当前打开的浏览器标签'"
info "   或跑: $SCRIPT_DIR/verify.sh"

echo
ok "${C_BOLD}安装完成！${C_RESET}"
