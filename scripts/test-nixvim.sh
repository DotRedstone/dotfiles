#!/usr/bin/env bash
# 在隔离环境中验证指定的 Home Manager 世代，不读写真实项目、编辑器状态或登录信息。
set -euo pipefail
generation=$(realpath "${1:-$HOME/.local/state/nix/profiles/home-manager}")
test -x "$generation/home-path/bin/nview"
timeout 60 bwrap --unshare-all --die-with-parent --clearenv \
  --ro-bind /nix/store /nix/store --ro-bind /bin /bin --ro-bind /etc /etc \
  --ro-bind /run/current-system/sw /run/current-system/sw --dev /dev --proc /proc \
  --tmpfs /tmp --tmpfs /home --dir /home/test \
  --ro-bind "$generation/home-files/.config/nvim" /home/test/.config/nvim \
  --ro-bind "$generation/home-path" /home/test/.nix-profile \
  --setenv HOME /home/test --setenv USER test --setenv LANG C.UTF-8 \
  --setenv TERM xterm-256color --setenv PATH /home/test/.nix-profile/bin:/run/current-system/sw/bin \
  --chdir /tmp /bin/sh -eu <<'TEST'
mkdir -p project/.git project/a project/b
echo '{}' >project/flake.nix
echo '{}' >project/a/default.nix
echo '{}' >project/b/default.nix
touch project/pyproject.toml
printf 'import os\nvalue=1\n' >project/main.py
cat >check.lua <<'LUA'
local api, fn = vim.api, vim.fn
local function invoke(keys)
  assert(fn.maparg(" " .. keys, "n", false, true).callback, keys)()
end
local function wait_for(name)
  assert(vim.wait(8000, function()
    return #vim.lsp.get_clients({ bufnr = 0, name = name }) > 0
  end), name)
end
local function tabs()
  return api.nvim_eval_statusline(vim.o.tabline, { use_tabline = true }).str
end

assert(fn.getcwd() == "/tmp/project", fn.getcwd())
assert(not vim.o.autowrite and not vim.wo.spell and not vim.b.autoformat)
assert(not require("persistence").active())
assert(not package.loaded.copilot and not package.loaded.CopilotChat)
assert(fn.maparg("grr", "n") ~= "" and fn.maparg("gr", "n") == "")
wait_for("nil_ls")
local picker = require("snacks.picker.config")
local function layout(cols, rows)
  vim.o.columns, vim.o.lines = cols, rows
  return picker.layout(picker.get({ source = "files" }))
end
local cols, rows = vim.o.columns, vim.o.lines
local wide = layout(135, 32)
assert(wide.layout[1].win == "input" and wide.layout[2].box == "horizontal")
assert(layout(76, 34).layout[2].box == "vertical")
assert(vim.tbl_contains(layout(60, 20).hidden, "preview"))
vim.o.columns, vim.o.lines = cols, rows
for _, source in ipairs({ "files", "grep", "grep_word" }) do
  local home = picker.get({ source = source, cwd = vim.env.HOME })
  local project = picker.get({ source = source, cwd = fn.getcwd() })
  assert(not home.hidden and vim.tbl_contains(home.exclude, "node_modules"))
  assert(vim.fn.count(home.args, "--max-depth") == 1)
  assert(project.hidden and not vim.tbl_contains(project.args or {}, "--max-depth"))
end
for cap, body in pairs({ Md3eListCap = "SnacksPickerListCursorLine", Md3eMenuCap = "BlinkCmpMenuSelection",
  Md3eInputCap = "SnacksPickerInput" }) do
  local edge = api.nvim_get_hl(0, { name = cap, link = false })
  local fill = api.nvim_get_hl(0, { name = body, link = false })
  assert(edge.fg and edge.fg == fill.bg, cap)
end
vim.cmd.vsplit("b/default.nix")
assert(vim.wait(1000, function() return vim.wo.winbar ~= "" end))
assert(tabs():find("a/default.nix", 1, true) and tabs():find("b/default.nix", 1, true), tabs())
vim.cmd.ProjectSave()
assert(fn.filereadable(require("persistence").current()) == 1)
vim.cmd.only()
vim.cmd.ProjectRestore()
assert(fn.winnr("$") == 2)
vim.cmd.only()
vim.cmd.edit("main.py")
wait_for("pyright")
wait_for("ruff")
vim.cmd.write()
assert(fn.readfile("main.py")[2] == "value=1")
invoke("uf")
vim.cmd.write()
assert(fn.readfile("main.py")[3] == "value = 1" and fn.readfile("main.py")[1] == "import os")
invoke("ci")
assert(api.nvim_buf_get_lines(0, 0, -1, false)[1] == "value = 1")
local dirty = api.nvim_get_current_buf()
vim.cmd.enew()
assert(not vim.b.autoformat)
local file = "/tmp/project/中文 % #.txt"
vim.ui.input = function(_, cb) cb(file) end
api.nvim_set_current_line("sample")
invoke("w")
assert(fn.readfile(file)[1] == "sample" and not vim.bo.modified)
assert(tabs():find("中文 % #.txt", 1, true), tabs())
invoke("bp")
local pin = api.nvim_get_current_buf()
vim.o.columns = 60
for i = 1, 36 do vim.bo[fn.bufadd("/tmp/project/" .. i .. "/config.txt")].buflisted = true end
vim.cmd.edit("36/config.txt")
assert(tabs():find("36/config.txt", 1, true), tabs())
invoke("bo")
assert(vim.bo[dirty].modified and vim.bo[pin].buflisted and fn.buflisted("35/config.txt") == 0)
fn.writefile({ string.rep("x", 1048600) }, "large.py")
vim.cmd.edit("large.py")
assert(vim.bo.filetype == "bigfile" and vim.b.completion == false and not vim.wo.wrap)
assert(#vim.lsp.get_clients({ bufnr = 0 }) == 0)
vim.cmd.BufferAI()
assert(not package.loaded.copilot)
assert(vim.v.errmsg == "", vim.v.errmsg)
print("NixVim smoke PASS")
LUA
nvim --headless -i NONE -n -c 'lua local ok, err = xpcall(function() dofile("/tmp/check.lua") end, debug.traceback); if not ok then print(err); vim.cmd.cquit() end' -c 'qa!' project/a/default.nix </dev/null
TEST
