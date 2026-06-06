#!/usr/bin/env bash
# refresh-docs.sh - 重新抓取 browsermcp 官方文档到 references/
#
# 官方文档可能更新，跑这个脚本把 references/official-*.md 重新生成。
# 不影响其他 references 文件（install-guide / troubleshooting / known-issues / usage-patterns）。

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REFS_DIR="$(dirname "$SCRIPT_DIR")/references"
DATE="$(date +%Y-%m-%d)"
UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36"

if ! command -v curl >/dev/null 2>&1; then
  echo "需要 curl 命令" >&2
  exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
  echo "需要 python3 命令（用来 HTML→Markdown）" >&2
  exit 1
fi

echo "重新抓取官方文档到 $REFS_DIR"
echo "抓取日期: $DATE"
echo

PAGES=(setup-server setup-extension troubleshooting changelog)
EXTRA_LINK="welcome::https://docs.browsermcp.io/"

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

# 抓取 HTML
for slug in "${PAGES[@]}"; do
  url="https://docs.browsermcp.io/$slug"
  out="$TMPDIR/$slug.html"
  if curl -fsSL -A "$UA" --max-time 15 "$url" -o "$out"; then
    echo "  ✓ fetched $slug ($(wc -c < "$out") bytes)"
  else
    echo "  ✗ FAILED $slug" >&2
  fi
done
# welcome 单独
curl -fsSL -A "$UA" --max-time 15 "https://docs.browsermcp.io/" -o "$TMPDIR/welcome.html" \
  && echo "  ✓ fetched welcome" || echo "  ✗ FAILED welcome" >&2

# llms.txt
curl -fsSL -A "$UA" --max-time 15 "https://docs.browsermcp.io/llms.txt" -o "$TMPDIR/llms.txt" \
  && echo "  ✓ fetched llms.txt" || echo "  ✗ FAILED llms.txt" >&2

# HTML → Markdown (复用 install 时的逻辑)
python3 <<PYEOF
import re, html, os
DATE = "$DATE"
TMP = "$TMPDIR"
DST = "$REFS_DIR"
PAGES = ["setup-server", "setup-extension", "troubleshooting", "welcome", "changelog"]

def extract(s):
    s = re.sub(r'<script[\s\S]*?</script>', '', s, flags=re.I)
    s = re.sub(r'<style[\s\S]*?</style>', '', s, flags=re.I)
    s = re.sub(r'<pre[^>]*>', '\n\`\`\`\n', s, flags=re.I)
    s = re.sub(r'</pre>', '\n\`\`\`\n', s, flags=re.I)
    s = re.sub(r'<code[^>]*>', '\`', s, flags=re.I)
    s = re.sub(r'</code>', '\`', s, flags=re.I)
    for h in range(1, 7):
        s = re.sub(rf'<h{h}[^>]*>', '\n' + '#'*h + ' ', s, flags=re.I)
        s = re.sub(rf'</h{h}>', '\n', s, flags=re.I)
    s = re.sub(r'<li[^>]*>', '\n- ', s, flags=re.I)
    s = re.sub(r'</li>', '', s, flags=re.I)
    s = re.sub(r'</(p|div|ul|ol|tr|section|article|header|footer|nav|aside|table|thead|tbody)>', '\n', s, flags=re.I)
    s = re.sub(r'<br[^>]*>', '\n', s, flags=re.I)
    s = re.sub(r'<[^>]+>', '', s)
    s = html.unescape(s)
    s = re.sub(r'[ \t]+', ' ', s)
    s = re.sub(r'\n[ \t]+', '\n', s)
    s = re.sub(r'\n{3,}', '\n\n', s)
    m = re.search(r'\nGet Started\n', s)
    if m:
        s = s[m.end():]
    return s.strip()

for slug in PAGES:
    src = os.path.join(TMP, f"{slug}.html")
    if not os.path.exists(src):
        continue
    text = extract(open(src).read())
    dst = os.path.join(DST, f"official-{slug}.md")
    url = "https://docs.browsermcp.io/" + ("" if slug == "welcome" else slug)
    header = f"""# 官方文档：{slug}

> **抓取来源**：{url}
> **抓取日期**：{DATE}
> **重新抓取**：跑 \`scripts/refresh-docs.sh\`

---

"""
    open(dst, 'w').write(header + text + "\n")
    print(f"wrote {dst}")

llms = os.path.join(TMP, "llms.txt")
if os.path.exists(llms):
    out = os.path.join(DST, "official-llms.txt")
    with open(out, 'w') as f:
        f.write(f"# Browser MCP llms.txt (抓取日期: {DATE})\n\n")
        f.write(open(llms).read())
    print(f"wrote {out}")
PYEOF

echo
echo "✓ 官方文档已刷新到 $REFS_DIR"
