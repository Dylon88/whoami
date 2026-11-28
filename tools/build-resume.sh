#!/usr/bin/env bash
# 把 Markdown 简历打成 PDF 和首屏 PNG。
# 用法：bash tools/build-resume.sh [md 文件路径]   （默认 resume/李献杰-简历-2026-11.md）
# 依赖：pandoc、Google Chrome、qlmanage（macOS 自带）

set -euo pipefail
cd "$(dirname "$0")/.." || exit 2

SRC="${1:-resume/李献杰-简历-2026-11.md}"
BASE="$(basename "${SRC%.md}")"
OUT_DIR="resume"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

[ -f "$SRC" ] || { echo "找不到 $SRC"; exit 1; }
[ -x "$CHROME" ] || { echo "找不到 Chrome：$CHROME"; exit 1; }
command -v pandoc >/dev/null || { echo "缺 pandoc：brew install pandoc"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Markdown → HTML 片段
pandoc "$SRC" -f markdown+smart -t html5 -o "$TMP/body.html"

# 2. 拆出每段经历的右侧时间（全角空格分隔的最后一段）
python3 - "$TMP/body.html" <<'PY'
import re, sys
p = sys.argv[1]
html = open(p, encoding='utf-8').read()

def fix_h3(m):
    inner = m.group(1)
    if '\u3000' not in inner:
        return m.group(0)
    head, tail = inner.rsplit('\u3000', 1)
    if not re.search(r'\d{4}', tail):
        return m.group(0)
    return f'<h3><span class="org">{head}</span><span class="period">{tail}</span></h3>'

html = re.sub(r'<h3[^>]*>(.*?)</h3>', fix_h3, html, flags=re.S)
open(p, 'w', encoding='utf-8').write(html)
PY

# 3. 套版式
cat > "$TMP/page.html" <<'HTML'
<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8">
<title>简历</title>
<style>
@page { size: A4; margin: 13mm 15mm 12mm 15mm; }
* { box-sizing: border-box; }
html, body { margin: 0; padding: 0; background: #FFFFFF; }
body {
  font-family: "PingFang SC", "SF Pro Display", -apple-system, "Helvetica Neue", sans-serif;
  font-size: 9.5pt; line-height: 1.55; color: #1D1D1F;
  -webkit-font-smoothing: antialiased;
}
h1 {
  font-size: 23pt; font-weight: 700; letter-spacing: -0.5pt;
  margin: 0 0 1.5mm 0; line-height: 1.1;
}
h1 + p {
  font-size: 9.6pt; color: #6E6E73; font-weight: 400;
  margin: 0 0 4.5mm 0; letter-spacing: 0.1pt;
}
h1 + p strong { color: #0071E3; font-weight: 600; }
h2 {
  font-size: 10pt; font-weight: 600; color: #6E6E73;
  letter-spacing: 1.2pt; text-transform: none;
  margin: 5mm 0 2.2mm 0; padding-left: 2.6mm;
  border-left: 2px solid #0071E3;
  break-after: avoid; page-break-after: avoid;
}
h3 {
  display: flex; justify-content: space-between; align-items: baseline;
  font-size: 10.2pt; font-weight: 600; color: #1D1D1F;
  margin: 3.8mm 0 1.7mm 0; padding-bottom: 1mm;
  border-bottom: 0.5pt solid #D2D2D7;
  break-after: avoid; page-break-after: avoid;
}
h3 .period { font-size: 9pt; font-weight: 400; color: #6E6E73; white-space: nowrap; padding-left: 4mm; }
h3 .org { font-weight: 600; }
p { margin: 0 0 2mm 0; }
ul { margin: 0 0 2mm 0; padding-left: 4.2mm; }
li { margin: 0 0 1.3mm 0; break-inside: avoid; page-break-inside: avoid; }
li::marker { color: #0071E3; }
strong { font-weight: 600; }
hr { display: none; }
.pagebreak { break-before: page; page-break-before: always; }
a { color: #0071E3; text-decoration: none; }
</style></head><body>
HTML
cat "$TMP/body.html" >> "$TMP/page.html"
echo '</body></html>' >> "$TMP/page.html"

# 4. 出 PDF
"$CHROME" --headless=new --disable-gpu --no-pdf-header-footer --no-sandbox \
  --virtual-time-budget=4000 \
  --print-to-pdf="$OUT_DIR/$BASE.pdf" "file://$TMP/page.html" >/dev/null 2>&1

# 5. 出首屏 PNG
rm -f "$OUT_DIR/$BASE-p1.png"
qlmanage -t -s 2000 -o "$TMP" "$OUT_DIR/$BASE.pdf" >/dev/null 2>&1 || true
if [ -f "$TMP/$BASE.pdf.png" ]; then
  mv "$TMP/$BASE.pdf.png" "$OUT_DIR/$BASE-p1.png"
fi

# 6. 自检
PAGES=$(grep -a -o "/Count [0-9]\+" "$OUT_DIR/$BASE.pdf" | head -1 | grep -o "[0-9]\+" || echo "?")
echo "PDF：$OUT_DIR/$BASE.pdf（${PAGES} 页）"
[ -f "$OUT_DIR/$BASE-p1.png" ] && echo "PNG：$OUT_DIR/$BASE-p1.png" || echo "PNG：未生成（qlmanage 失败，可用截图代替）"
