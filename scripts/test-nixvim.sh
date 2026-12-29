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
  assert(home.title:find("4 层", 1, true))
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
local answer
vim.ui.input = function(_, cb) answer = cb end
api.nvim_set_current_line("first")
invoke("w")
api.nvim_set_current_line("second")
answer("outdated.txt")
assert(vim.bo.modified and fn.filereadable("outdated.txt") == 0)
invoke("w")
answer("main.py")
assert(vim.bo.modified and fn.readfile("main.py")[1] == "import os")
invoke("w")
vim.cmd.cd("/tmp")
answer("nested/relative.txt")
assert(fn.readfile("/tmp/project/nested/relative.txt")[1] == "second")
assert(fn.filereadable("/tmp/nested/relative.txt") == 0)
vim.cmd.cd("/tmp/project")
vim.cmd.enew()
local file = "/tmp/project/中文 % #.txt"
vim.ui.input = function(_, cb) cb(file) end
api.nvim_set_current_line("sample")
invoke("w")
assert(fn.readfile(file)[1] == "sample" and not vim.bo.modified)
assert(tabs():find("中文 % #.txt", 1, true), tabs())
invoke("bp")
local pin = api.nvim_get_current_buf()
vim.o.columns = 92
for _, suffix in ipairs({ "production.json", "staging.json" }) do
  vim.cmd.edit("开发界面配置和语言管理工具-项目选项-" .. suffix)
end
assert(tabs():find("production.json", 1, true) and tabs():find("staging.json", 1, true), tabs())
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

-- 模拟窗口缩放，检查双栏切换、首次启动和数字键打开最近文件。
vim.cmd.enew()
local dashboard = Snacks.dashboard.open({ win = 0, buf = 0 })
local function check(w, h)
  dashboard.size = function() return { width = w, height = h } end
  dashboard:update()
  local lines = api.nvim_buf_get_lines(0, 0, -1, false)
  assert(#lines <= h, #lines .. "/" .. h)
  for _, line in ipairs(lines) do assert(fn.strdisplaywidth(line) <= w, line) end
  return table.concat(lines, "\n")
end
assert(check(122, 40):find("工作区"))
assert(not check(60, 32):find("最近文件"))
local recent = "/tmp/project/这是一个很长的中文文件名字 % # .txt"
fn.writefile({ "ok" }, recent)
vim.v.oldfiles = { recent, "/tmp/project/main.py" }
local full = check(132, 40)
assert(full:find("最近文件") and full:find("▀") and full:find("…"))
assert(#dashboard.panes == 2)
assert(check(91, 24):find("▀"))
assert(check(55, 26):find("最近文件") and #dashboard.panes == 1)
assert(check(34, 16):find("查找文件"))
assert(check(110, 33):find("Neovim"))
local stats = dashboard.plugins
local observed, seen = 0, {}
for _, plugin in ipairs(stats.list) do
  assert(not seen[plugin.text], plugin.text)
  seen[plugin.text] = plugin
  if plugin.module or plugin.script then observed = observed + 1 end
end
assert(seen["snacks.nvim"].module and seen["snacks.nvim"].script)
assert(seen["copilot.lua"].script and not seen["copilot.lua"].module)
assert(stats.count == ("%d/%d"):format(observed, #stats.list))
assert(full:find(stats.count, 1, true))
fn.maparg("p", "n", false, true).callback()
local details = Snacks.picker.get()[1]
assert(details and vim.wait(2000, function() return not details:is_active() end))
assert(#details.finder.items == #stats.list and not package.loaded.copilot)
details:close()
vim.wait(50)
assert(check(48, 32):find(stats.count, 1, true) and dashboard.plugins == stats)
for _, k in ipairs({ "f", "g", "e", "n", "r", "?", "q", "1", "2" }) do assert(fn.maparg(k, "n") ~= "", k) end
fn.maparg("1", "n", false, true).callback()
assert(api.nvim_buf_get_name(0) == recent, api.nvim_buf_get_name(0))
assert(vim.v.errmsg == "", vim.v.errmsg)
print("NixVim smoke PASS")
LUA
nvim --headless -i NONE -n -c 'lua local ok, err = xpcall(function() dofile("/tmp/check.lua") end, debug.traceback); if not ok then print(err); vim.cmd.cquit() end' -c 'qa!' project/a/default.nix </dev/null

# 在内置终端里操作真实的 nview，按界面状态同步按键。
cat >preview.lua <<'LUA'
local api, fn = vim.api, vim.fn
local path = "/tmp/预览 # %.txt"
fn.writefile({ "old content", "second line" }, path)
local code
local job = fn.jobstart({ "nview", path }, {
  term = true, on_exit = function(_, exit) code = exit end,
})
assert(job > 0)
local function output()
  return table.concat(api.nvim_buf_get_lines(0, 0, -1, false), "\n")
end
local function see(needle)
  assert(vim.wait(5000, function() return output():find(needle, 1, true) ~= nil end), output())
end
local function key(s) api.nvim_chan_send(job, s) end
see("只读")
see("second line")
key("G")
assert(fn.delete(path) == 0)
key("e")
see("不可读")
assert(fn.filereadable(path) == 0)
fn.writefile({ "replacement" }, path)
key("e")
see("新版本")
key("n")
see("second line")
key("r")
see("replacement")
key("e")
see("NORMAL")
key(":qa!\r")
assert(vim.wait(5000, function() return code ~= nil end) and code == 0, output())
assert(fn.readfile(path)[1] == "replacement")
print("nview transition PASS")
LUA
nvim -u NONE --headless -i NONE -n -c 'lua local ok, err = xpcall(function() dofile("/tmp/preview.lua") end, debug.traceback); if not ok then print(err); vim.cmd.cquit() end' -c 'qa!' </dev/null
TEST
