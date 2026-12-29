#!/usr/bin/env bash
# 只读取候选产物，在独立 HOME 中验证色板、渲染器和非交互输出。
set -euo pipefail
generation=$(realpath "${1:-$HOME/.local/state/nix/profiles/home-manager}")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/.config" XDG_CACHE_HOME="$tmp/.cache"
export PATH="$generation/home-path/bin:$PATH" TERM=xterm-256color COLORTERM=truecolor
unset NO_COLOR BAT_THEME BAT_CONFIG_PATH BAT_CACHE_PATH RIPGREP_CONFIG_PATH FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
cd "$tmp"
mkdir -p .config/bat/themes .cache/warden-code
cp "$generation/home-files/.config/bat/config" .config/bat/
hook=$(awk '/^\[templates.warden_code\]/{active=1} active && /^post_hook/{gsub(/"/, "", $3);print $3;exit}' "$generation/home-files/.config/matugen/config.toml")
renderer=$(awk '/\/bin\/nvim -u NONE/{gsub(/"/, "", $8);print $8}' "$hook")
test -f "$renderer"
cat >example.lua <<'LUA'
local function scale(value)
  return value * 12
end
LUA
cat >change.diff <<'DIFF'
diff --git a/example.lua b/example.lua
--- a/example.lua
+++ b/example.lua
@@ -1,3 +1,3 @@
 local function scale(value)
-  return value * 10
+  return value * 12
 end
DIFF

for mode in dark light; do
  if [[ $mode == dark ]]; then
    printf '%s\n' 'base = "#141218"' 'text = "#eae3ef"' 'primary = "#cec0ec"' >input.lua
  else
    printf '%s\n' 'base = "#fbf8ff"' 'text = "#1e1b25"' 'primary = "#5d4487"' >input.lua
  fi
  echo 'error("cache must not execute")' >>input.lua
  nvim -u NONE -i NONE -n -l "$renderer" input.lua .cache/warden-code
  cp .cache/warden-code/Warden.tmTheme .config/bat/themes/
  bat cache --build >/dev/null
  bat --list-themes >themes
  grep -qx Warden themes
  bat --paging=never --color=always --style=plain example.lua >code
  warden-delta <change.diff >diff
  NO_COLOR=1 warden-delta <change.diff | cmp - change.diff
  rg --color=always --with-filename scale example.lua >match
  rg --color=never scale example.lua | cmp - <(head -1 example.lua)
  printf 'scale\nother\n' | fzf --filter=scale | grep -qx scale
  python3 - <<'PY'
import json, pathlib, plistlib
cache = pathlib.Path(".cache/warden-code")
colors = json.loads((cache / "warden.json").read_text())["theme"]
rules = plistlib.loads((cache / "Warden.tmTheme").read_bytes())["settings"]
assert len({colors[k] for k in ("success","warning","error","info")}) == 4
for name in ("syntaxFunction","syntaxString","syntaxKeyword","syntaxNumber","syntaxType"):
    assert colors[name] in {r["settings"]["foreground"] for r in rules}
def ansi(key):
    return ";".join(str(n) for n in bytes.fromhex(colors[key][1:]))
for key in ("syntaxFunction", "syntaxKeyword", "syntaxNumber"):
    assert ansi(key) in pathlib.Path("code").read_text(), key
for key in ("diffAddedBg","diffRemovedBg","diffAddedHighlight","diffRemovedHighlight"):
    assert ansi(key) in pathlib.Path("diff").read_text(), key
assert ansi("warning") in pathlib.Path("match").read_text()
PY
  echo "PASS $mode"
done
