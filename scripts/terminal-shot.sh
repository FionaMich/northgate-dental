#!/usr/bin/env bash
# Turns command output into a terminal-style image for the portfolio:
#   some-command 2>&1 | scripts/terminal-shot.sh "<command as typed>" <out.png>
# Lines starting with "ok" are green, "FAIL" red, and "$ " start another command in the same session.
# SHOT_USER_HOST and SHOT_CWD change the prompt (default: this laptop, the repository). Never pipe secrets into it.
set -euo pipefail
cmd="$1"; out="$2"
root="$(cd "$(dirname "$0")/.." && pwd)"
html="$(mktemp --suffix=.html)"; trap 'rm -f "$html"' EXIT
py=$(cat <<'PY'
import html, sys
rows = []
for line in sys.stdin.read().rstrip("\n").split("\n"):
    if line.startswith("$ "):  # a later command in the same session gets its own prompt
        rows.append('<div>@PROMPT@%s</div>' % html.escape(line[2:])); continue
    cls = "ok" if line.startswith("ok") else "fail" if line.startswith("FAIL") else ""
    rows.append('<div class="%s">%s</div>' % (cls, html.escape(line) or "&nbsp;"))
print("".join(rows))
PY
)
body="$(python3 -I -c "$py")"
lines="$(grep -o "<div" <<<"$body" | wc -l)"
# Looks like the Ptyxis terminal on Ubuntu (dark mode, Ubuntu palette, Ubuntu Sans Mono), with the bash prompt.
user_host="${SHOT_USER_HOST:-$(whoami)@$(hostname)}"
cwd="${SHOT_CWD:-~/${root#"$HOME"/}}"
esc() { python3 -I -c 'import html,sys;print(html.escape(sys.argv[1]))' "$1"; }
prompt="<span class=\"u\">$(esc "$user_host")</span>:<span class=\"d\">$(esc "$cwd")</span>\$ "
body="${body//@PROMPT@/$prompt}"
cat >"$html" <<HTML
<!doctype html><meta charset="utf-8"><style>
body{margin:0;background:#d9d6d3;font:15px/1.4 "Ubuntu Sans Mono","Ubuntu Mono","DejaVu Sans Mono",monospace}
.w{margin:28px;border-radius:12px;overflow:hidden;box-shadow:0 0 0 1px #00000066,0 16px 36px -10px #00000088;background:#300a24}
.t{height:46px;background:#3b1530;display:flex;align-items:center;padding:0 10px;color:#fff;font:600 14.5px "Ubuntu Sans","Ubuntu",sans-serif;border-bottom:1px solid #00000040}
.t .l,.t .r{display:flex;gap:6px;width:150px;align-items:center}.t .r{justify-content:flex-end}
.t .c{flex:1;text-align:center;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.b{height:34px;min-width:34px;border-radius:8px;display:grid;place-items:center;color:#fff;font:500 18px "Ubuntu Sans",sans-serif;opacity:.9}
.k{width:24px;height:24px;border-radius:50%;background:#ffffff1f;display:grid;place-items:center;color:#fff;font:500 13px "Ubuntu Sans",sans-serif;margin-left:6px}
pre{margin:0;padding:10px 12px 16px;color:#fff;white-space:pre-wrap;font:inherit}
.u{color:#4e9a06;font-weight:700}.d{color:#3667a6;font-weight:700}.ok{color:#8ae234}.fail{color:#f93632}
.cur{display:inline-block;width:.6em;height:1.15em;background:#fff;vertical-align:text-bottom}
</style><div class="w"><div class="t"><div class="l"><span class="b">+</span><span class="b" style="font-size:12px">&#9662;</span></div>
<div class="c">$(esc "$user_host"): $(esc "$cwd")</div>
<div class="r"><span class="b" style="font-size:17px">&#9776;</span><span class="k">&#8211;</span><span class="k" style="font-size:11px">&#9744;</span><span class="k">&#10005;</span></div></div>
<pre><div>$prompt$(esc "$cmd")</div>$body<div>$prompt<span class="cur"></span></div></pre></div>
HTML
height=$(( 200 + (lines + 2) * 24 + ${#cmd} + ${#body} / 8 ))   # generous; wrapped lines are trimmed off below
CHROME="${CHROME:-}" "$root/scripts/shot.sh" "file://$html" "$out" "1100x$height" >/dev/null
# shot.sh uses a fixed window; trim the empty space below the terminal
python3 -I -c '
import sys
from PIL import Image, ImageChops
im = Image.open(sys.argv[1]).convert("RGB")
bg = Image.new("RGB", im.size, im.getpixel((2, 2)))
box = ImageChops.difference(im, bg).getbbox()
if box: im.crop((0, 0, im.width, min(im.height, box[3] + 30))).save(sys.argv[1])
' "$out"
echo "saved $out (${height}px of content)"
