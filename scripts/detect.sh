#!/usr/bin/env bash
# detect.sh - 检测 browsermcp 当前安装环境
# 用法: ./detect.sh [--json]
#
# 兼容 macOS 默认 bash 3.2（不使用关联数组）

set -uo pipefail

JSON_OUT=0
[[ "${1:-}" == "--json" ]] && JSON_OUT=1

# 用两个并行 indexed array 累积结果
KEYS=()
VALS=()

emit() {
  local key="$1" val="$2"
  KEYS+=("$key")
  VALS+=("$val")
  if [[ $JSON_OUT -eq 0 ]]; then
    printf '  %-36s %s\n' "$key:" "$val"
  fi
}

section() {
  [[ $JSON_OUT -eq 0 ]] && echo -e "\n── $1 ──"
}

config_has_browsermcp() {
  local file="$1"
  [[ -f "$file" ]] || return 1
  grep -q '"browsermcp"' "$file" 2>/dev/null && return 0
  grep -q '\[mcp_servers\.browsermcp\]' "$file" 2>/dev/null && return 0
  return 1
}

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

json_syntax_ok() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$file" 2>/dev/null
}

# ---------- 检测 ----------

section "平台"
OS_NAME="$(uname -s)"
case "$OS_NAME" in
  Darwin) PLATFORM="macos" ;;
  Linux)  PLATFORM="linux" ;;
  MINGW*|MSYS*|CYGWIN*) PLATFORM="windows" ;;
  *) PLATFORM="unknown" ;;
esac
emit "platform" "$PLATFORM"
emit "uname" "$OS_NAME $(uname -m)"

section "Node.js"
if command -v node >/dev/null 2>&1; then
  NODE_VER="$(node -v 2>/dev/null || echo unknown)"
  emit "node.installed" "true"
  emit "node.version" "$NODE_VER"
  MAJOR="$(echo "$NODE_VER" | sed -E 's/^v?([0-9]+).*/\1/')"
  if [[ "$MAJOR" =~ ^[0-9]+$ ]] && [[ $MAJOR -ge 18 ]]; then
    emit "node.version_ok" "true"
  else
    emit "node.version_ok" "false"
  fi
else
  emit "node.installed" "false"
  emit "node.version" "n/a"
  emit "node.version_ok" "false"
fi

if command -v npm >/dev/null 2>&1; then
  emit "npm.installed" "true"
  REGISTRY="$(npm config get registry 2>/dev/null || echo unknown)"
  emit "npm.registry" "$REGISTRY"
  if [[ "$REGISTRY" == *npmmirror* ]] || [[ "$REGISTRY" == *taobao* ]] || [[ "$REGISTRY" == *cnpm* ]]; then
    emit "npm.china_mirror" "true"
  else
    emit "npm.china_mirror" "false"
  fi
else
  emit "npm.installed" "false"
fi

section "@browsermcp/mcp 包"
CODEX_BMCP_PREFIX="$HOME/.codex/browsermcp"
CODEX_BMCP_PACKAGE="$CODEX_BMCP_PREFIX/node_modules/@browsermcp/mcp/package.json"
CODEX_BMCP_BIN="$CODEX_BMCP_PREFIX/node_modules/.bin/mcp-server-browsermcp"
if command -v npm >/dev/null 2>&1; then
  if npm ls -g @browsermcp/mcp --depth=0 >/dev/null 2>&1; then
    emit "browsermcp.global_installed" "true"
    BMCP_VER="$(npm ls -g @browsermcp/mcp --depth=0 2>/dev/null | grep '@browsermcp/mcp@' | head -1 | sed -E 's/.*@browsermcp\/mcp@//')"
    emit "browsermcp.version" "$BMCP_VER"
  else
    emit "browsermcp.global_installed" "false"
    emit "browsermcp.version" "n/a"
  fi
fi
if [[ -f "$CODEX_BMCP_PACKAGE" ]]; then
  emit "browsermcp.codex_local_installed" "true"
  if command -v node >/dev/null 2>&1; then
    CODEX_BMCP_VER="$(node -p "require('$CODEX_BMCP_PACKAGE').version" 2>/dev/null || echo unknown)"
  else
    CODEX_BMCP_VER="unknown"
  fi
  emit "browsermcp.codex_local_version" "$CODEX_BMCP_VER"
else
  emit "browsermcp.codex_local_installed" "false"
  emit "browsermcp.codex_local_version" "n/a"
fi
if [[ -x "$CODEX_BMCP_BIN" ]]; then
  emit "browsermcp.codex_local_bin" "$CODEX_BMCP_BIN"
else
  emit "browsermcp.codex_local_bin" "missing"
fi

section "客户端配置文件"

case "$PLATFORM" in
  macos) CD_PATH="$HOME/Library/Application Support/Claude/claude_desktop_config.json" ;;
  linux) CD_PATH="$HOME/.config/Claude/claude_desktop_config.json" ;;
  windows) CD_PATH="${APPDATA:-}/Claude/claude_desktop_config.json" ;;
  *) CD_PATH="" ;;
esac
emit "claude_desktop.config_path" "$CD_PATH"
if [[ -n "$CD_PATH" && -f "$CD_PATH" ]]; then
  emit "claude_desktop.config_exists" "true"
  if json_syntax_ok "$CD_PATH"; then
    emit "claude_desktop.json_valid" "true"
  else
    emit "claude_desktop.json_valid" "false"
  fi
  if config_has_browsermcp "$CD_PATH"; then
    emit "claude_desktop.browsermcp_configured" "true"
  else
    emit "claude_desktop.browsermcp_configured" "false"
  fi
else
  emit "claude_desktop.config_exists" "false"
  emit "claude_desktop.json_valid" "n/a"
  emit "claude_desktop.browsermcp_configured" "false"
fi

CC_PATH="$HOME/.claude.json"
emit "claude_code.config_path" "$CC_PATH"
if [[ -f "$CC_PATH" ]]; then
  emit "claude_code.config_exists" "true"
  if json_syntax_ok "$CC_PATH"; then
    emit "claude_code.json_valid" "true"
  else
    emit "claude_code.json_valid" "false"
  fi
  if config_has_browsermcp "$CC_PATH"; then
    emit "claude_code.browsermcp_configured" "true"
  else
    emit "claude_code.browsermcp_configured" "false"
  fi
else
  emit "claude_code.config_exists" "false"
  emit "claude_code.json_valid" "n/a"
  emit "claude_code.browsermcp_configured" "false"
fi

if [[ "$PLATFORM" == "windows" ]]; then
  CX_PATH="${USERPROFILE:-}/.codex/config.toml"
else
  CX_PATH="$HOME/.codex/config.toml"
fi
emit "codex.config_path" "$CX_PATH"
if [[ -f "$CX_PATH" ]]; then
  emit "codex.config_exists" "true"
  if config_has_browsermcp "$CX_PATH"; then
    emit "codex.browsermcp_configured" "true"
    CX_SECTION="$(toml_section "$CX_PATH" "[mcp_servers.browsermcp]")"
    if echo "$CX_SECTION" | grep -q 'mcp-server-browsermcp'; then
      emit "codex.browsermcp_uses_local_bin" "true"
    else
      emit "codex.browsermcp_uses_local_bin" "false"
    fi
    if echo "$CX_SECTION" | grep -q 'command = "npx"'; then
      emit "codex.browsermcp_uses_npx" "true"
    else
      emit "codex.browsermcp_uses_npx" "false"
    fi
  else
    emit "codex.browsermcp_configured" "false"
    emit "codex.browsermcp_uses_local_bin" "false"
    emit "codex.browsermcp_uses_npx" "false"
  fi
else
  emit "codex.config_exists" "false"
  emit "codex.browsermcp_configured" "false"
  emit "codex.browsermcp_uses_local_bin" "false"
  emit "codex.browsermcp_uses_npx" "false"
fi

section "网络"
if command -v curl >/dev/null 2>&1; then
  if curl -sSI --max-time 5 https://registry.npmjs.org/ >/dev/null 2>&1; then
    emit "network.npmjs_reachable" "true"
  else
    emit "network.npmjs_reachable" "false"
  fi
  if curl -sSI --max-time 5 https://registry.npmmirror.com/ >/dev/null 2>&1; then
    emit "network.npmmirror_reachable" "true"
  else
    emit "network.npmmirror_reachable" "false"
  fi
fi

# ---------- JSON 输出 ----------

if [[ $JSON_OUT -eq 1 ]]; then
  echo "{"
  for i in "${!KEYS[@]}"; do
    key="${KEYS[$i]}"
    val="${VALS[$i]}"
    sep=","
    [[ $i -eq $((${#KEYS[@]} - 1)) ]] && sep=""
    case "$val" in
      true|false) printf '  "%s": %s%s\n' "$key" "$val" "$sep" ;;
      *) escaped="$(echo "$val" | sed 's/\\/\\\\/g; s/"/\\"/g')"
         printf '  "%s": "%s"%s\n' "$key" "$escaped" "$sep" ;;
    esac
  done
  echo "}"
fi
