# install.ps1 - browsermcp 一键安装（Windows）
#
# 用法 (PowerShell):
#   .\install.ps1                          # 交互式
#   .\install.ps1 -Client claude-desktop   # 装到指定客户端
#   .\install.ps1 -Client all              # 装到所有客户端
#   .\install.ps1 -DryRun                  # 只显示要做什么
#   .\install.ps1 -UseChinaMirror          # 切国内镜像
#   .\install.ps1 -NoPrefetch              # 不预装 @browsermcp/mcp
#
# 关键 Windows 注意点:
#   - JSON 写入必须 UTF-8 **不带 BOM**（带 BOM 会让 Claude 解析失败）
#   - npx 不能直接 spawn，所有配置走 cmd /c
#   - 配置默认不带 @latest（避免 Client closed 超时）

[CmdletBinding()]
param(
  [ValidateSet("claude-desktop","claude-code","codex","all","")]
  [string]$Client = "",
  [switch]$DryRun,
  [switch]$UseChinaMirror,
  [switch]$NoPrefetch
)

$ErrorActionPreference = "Stop"

$ScriptDir   = Split-Path -Parent $MyInvocation.MyCommand.Path
$SkillDir    = Split-Path -Parent $ScriptDir
$ConfigsDir  = Join-Path $SkillDir "configs"

# ---------- 颜色输出 ----------
function Write-OK    ([string]$msg) { Write-Host "✓ " -ForegroundColor Green -NoNewline; Write-Host $msg }
function Write-Warn2 ([string]$msg) { Write-Host "! " -ForegroundColor Yellow -NoNewline; Write-Host $msg }
function Write-Err2  ([string]$msg) { Write-Host "✗ " -ForegroundColor Red -NoNewline; Write-Host $msg }
function Write-Step  ([string]$msg) { Write-Host ""; Write-Host "── $msg ──" -ForegroundColor Cyan }
function Write-Info  ([string]$msg) { Write-Host "  $msg" }

function Invoke-OrDryRun {
  param([string]$Cmd)
  if ($DryRun) {
    Write-Host "  [dry-run] $Cmd"
    return $true
  }
  try {
    Invoke-Expression $Cmd
    return $true
  } catch {
    Write-Err2 "$Cmd 失败: $_"
    return $false
  }
}

# ---------- 平台检查 ----------
if ($PSVersionTable.Platform -and $PSVersionTable.Platform -ne "Win32NT") {
  Write-Err2 "本脚本只支持 Windows。macOS/Linux 请用 install.sh"
  exit 1
}

# ---------- 检查 Node.js ----------
Write-Step "环境检查"

$NodeCmd = Get-Command node -ErrorAction SilentlyContinue
if (-not $NodeCmd) {
  Write-Err2 "Node.js 没装"
  Write-Info "请从 https://nodejs.org/ 下载 LTS 版本（含 npm）"
  exit 1
}
$NodeVer = & node -v
$NodeMajor = [int]($NodeVer -replace '^v(\d+).*','$1')
if ($NodeMajor -lt 18) {
  Write-Err2 "Node.js 版本太低: $NodeVer（需要 ≥18）"
  exit 1
}
Write-OK "Node.js $NodeVer"

# ---------- 网络 / 镜像 ----------
Write-Step "网络环境"

function Test-UrlReachable {
  param([string]$Url, [int]$TimeoutSec = 5)
  try {
    $r = Invoke-WebRequest -Uri $Url -Method Head -TimeoutSec $TimeoutSec -UseBasicParsing -ErrorAction Stop
    return ($r.StatusCode -lt 500)
  } catch {
    return $false
  }
}

$NpmjsOk     = Test-UrlReachable "https://registry.npmjs.org/"
$NpmmirrorOk = Test-UrlReachable "https://registry.npmmirror.com/"
if ($NpmjsOk)     { Write-OK "registry.npmjs.org 可达" } else { Write-Warn2 "registry.npmjs.org 不可达" }
if ($NpmmirrorOk) { Write-OK "registry.npmmirror.com 可达" }

$CurrentRegistry = (npm config get registry 2>$null).Trim()
Write-Info "当前 registry: $CurrentRegistry"

$DoSwitch = $false
if ($UseChinaMirror) {
  $DoSwitch = $true
} elseif (-not $NpmjsOk -and $NpmmirrorOk -and $CurrentRegistry -notlike "*npmmirror*") {
  Write-Warn2 "建议切换到国内镜像（npmjs.org 不可达 / 慢）"
  if ($DryRun) {
    $DoSwitch = $true
  } else {
    $ans = Read-Host "  切到 npmmirror.com? [Y/n]"
    if ($ans -notmatch '^[Nn]$') { $DoSwitch = $true }
  }
}
if ($DoSwitch) {
  Invoke-OrDryRun "npm config set registry https://registry.npmmirror.com" | Out-Null
  Write-OK "已切换 registry 到 npmmirror.com"
}

# ---------- 预下载包 ----------
if (-not $NoPrefetch) {
  Write-Step "预下载 @browsermcp/mcp 包"
  $Installed = $false
  try { npm ls -g "@browsermcp/mcp" --depth=0 2>$null | Out-Null; if ($LASTEXITCODE -eq 0) { $Installed = $true } } catch {}
  if ($Installed) {
    Write-OK "@browsermcp/mcp 已全局安装"
  } else {
    Write-Info "首次安装，可能需要几秒到几十秒..."
    if (Invoke-OrDryRun "npm i -g `"@browsermcp/mcp`"") {
      Write-OK "@browsermcp/mcp 已下载到本地"
      Write-Info "（避免 npx 每次启动查 registry 导致 'Client closed' 超时）"
    } else {
      Write-Warn2 "npm install 失败——但不阻塞，npx 第一次启动时还会再拉一次"
    }
  }
}

# ---------- 选择客户端 ----------
Write-Step "选择要配置的客户端"

if (-not $Client) {
  Write-Info "1) Claude Desktop"
  Write-Info "2) Claude Code"
  Write-Info "3) Codex CLI"
  Write-Info "4) 全部"
  $choice = Read-Host "请选 [1-4]"
  switch ($choice) {
    "1" { $Client = "claude-desktop" }
    "2" { $Client = "claude-code" }
    "3" { $Client = "codex" }
    "4" { $Client = "all" }
    default { Write-Err2 "无效选择"; exit 1 }
  }
}
Write-OK "目标客户端: $Client"

# ---------- 配置路径 ----------
$CDPath = Join-Path $env:APPDATA "Claude\claude_desktop_config.json"
$CCPath = Join-Path $env:USERPROFILE ".claude.json"
$CXPath = Join-Path $env:USERPROFILE ".codex\config.toml"

# ---------- 工具函数 ----------

function Write-Utf8NoBom {
  param([string]$Path, [string]$Content)
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $Utf8NoBom = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText($Path, $Content, $Utf8NoBom)
}

function Merge-JsonConfig {
  param([string]$ConfigPath, [string]$TemplatePath)

  $dir = Split-Path -Parent $ConfigPath
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

  $existing = $null
  if (Test-Path $ConfigPath) {
    $bak = "$ConfigPath.bak." + (Get-Date -Format "yyyyMMdd-HHmmss")
    if ($DryRun) {
      Write-Host "  [dry-run] Copy-Item `"$ConfigPath`" `"$bak`""
    } else {
      Copy-Item $ConfigPath $bak
    }
    Write-OK "已备份: $bak"

    try {
      $existing = Get-Content -Raw $ConfigPath | ConvertFrom-Json
    } catch {
      Write-Err2 "现有 JSON 语法挂了，不敢自动改: $ConfigPath"
      Write-Info "请先手动修复 JSON（或恢复备份），再重跑本脚本"
      return $false
    }
  }

  $template = Get-Content -Raw $TemplatePath | ConvertFrom-Json

  if ($DryRun) {
    Write-Host "  [dry-run] 会把 $TemplatePath merge 到 $ConfigPath"
    return $true
  }

  if (-not $existing) { $existing = [PSCustomObject]@{} }
  if (-not $existing.PSObject.Properties.Match('mcpServers').Count) {
    $existing | Add-Member -MemberType NoteProperty -Name 'mcpServers' -Value ([PSCustomObject]@{}) -Force
  }
  $bmcp = $template.mcpServers.browsermcp
  if ($existing.mcpServers.PSObject.Properties.Match('browsermcp').Count) {
    $existing.mcpServers.browsermcp = $bmcp
  } else {
    $existing.mcpServers | Add-Member -MemberType NoteProperty -Name 'browsermcp' -Value $bmcp -Force
  }

  $json = $existing | ConvertTo-Json -Depth 20
  Write-Utf8NoBom -Path $ConfigPath -Content "$json`n"
  Write-OK "已写入: $ConfigPath"
  return $true
}

function Append-TomlConfig {
  param([string]$ConfigPath, [string]$TemplatePath)

  $dir = Split-Path -Parent $ConfigPath
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

  if (Test-Path $ConfigPath) {
    if (Select-String -Path $ConfigPath -Pattern '^\[mcp_servers\.browsermcp\]' -Quiet) {
      Write-Warn2 "$ConfigPath 里已经有 [mcp_servers.browsermcp] section"
      Write-Info "本脚本不覆盖已存在的 section，请手动确认"
      return $true
    }
    $bak = "$ConfigPath.bak." + (Get-Date -Format "yyyyMMdd-HHmmss")
    if ($DryRun) {
      Write-Host "  [dry-run] Copy-Item `"$ConfigPath`" `"$bak`""
    } else {
      Copy-Item $ConfigPath $bak
    }
    Write-OK "已备份: $bak"
  }

  if ($DryRun) {
    Write-Host "  [dry-run] 会把 $TemplatePath 追加到 $ConfigPath"
    return $true
  }

  $existing = ""
  if (Test-Path $ConfigPath) {
    $existing = Get-Content -Raw $ConfigPath
    if ($existing -and -not $existing.EndsWith("`n")) { $existing += "`n" }
  }
  $append = Get-Content -Raw $TemplatePath
  $final = $existing + "`n" + $append
  Write-Utf8NoBom -Path $ConfigPath -Content $final
  Write-OK "已追加到: $ConfigPath"
  return $true
}

function Install-ClaudeDesktop {
  Write-Step "配置 Claude Desktop"
  Write-Info "配置文件: $CDPath"
  Merge-JsonConfig -ConfigPath $CDPath -TemplatePath (Join-Path $ConfigsDir "claude-desktop.windows.json") | Out-Null
}
function Install-ClaudeCode {
  Write-Step "配置 Claude Code"
  Write-Info "配置文件: $CCPath"
  Merge-JsonConfig -ConfigPath $CCPath -TemplatePath (Join-Path $ConfigsDir "claude-code.windows.json") | Out-Null
}
function Install-Codex {
  Write-Step "配置 Codex CLI"
  Write-Info "配置文件: $CXPath"
  Append-TomlConfig -ConfigPath $CXPath -TemplatePath (Join-Path $ConfigsDir "codex.windows.toml") | Out-Null
}

switch ($Client) {
  "claude-desktop" { Install-ClaudeDesktop }
  "claude-code"    { Install-ClaudeCode }
  "codex"          { Install-Codex }
  "all"            { Install-ClaudeDesktop; Install-ClaudeCode; Install-Codex }
}

# ---------- 收尾 ----------
Write-Step "下一步（必做）"

Write-Host "1. 安装 Chrome 扩展" -ForegroundColor White
Write-Info "   打开: https://chromewebstore.google.com/detail/browser-mcp-automate-your/bjfgambnhccakkhmkepdoekmckoijdlc"
Write-Info "   或在 Chrome Web Store 搜索 'Browser MCP'"

Write-Host ""
Write-Host "2. 完全退出并重启客户端" -ForegroundColor White
if ($Client -in "claude-desktop","all") {
  Write-Info "   Claude Desktop: 任务栏托盘右键 Quit（不是关窗口），再重新打开"
}
if ($Client -in "claude-code","all") {
  Write-Info "   Claude Code: 退出当前会话后重启"
}
if ($Client -in "codex","all") {
  Write-Info "   Codex CLI: 退出当前会话后重启"
}

Write-Host ""
Write-Host "3. 在 Chrome 里点扩展图标 → 点 'Connect'" -ForegroundColor White
Write-Info "   把当前标签页连到 MCP server。所有浏览器操作都在这个标签页上执行。"

Write-Host ""
Write-Host "4. 验证" -ForegroundColor White
Write-Info "   在 Claude / Codex 里说 '列出当前打开的浏览器标签'"

Write-Host ""
Write-OK "安装完成！"
