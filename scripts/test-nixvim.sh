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
# 用真实 fd 和 rg 验证结果，避免只检查选项而漏掉路径匹配差异。
(
  cd "$HOME"
  git init -q Projects/demo
  printf 'node_modules/\n.venv/\n' >Projects/demo/.gitignore
  for dir in . .config .cache node_modules Share Cloud Documents Pictures Music Archive Videos Local Projects/demo/.github \
      Projects/demo/Share Projects/demo/Cloud Projects/demo/node_modules \
      Projects/demo/.venv Projects/demo/src/a/b/c; do
    mkdir -p "$dir"
    echo scopeprobe >"$dir/scope.txt"
  done
  cat >/tmp/scope.lua <<'LUA'
local home = vim.env.HOME
local repo = home .. "/Projects/demo"
local from_home = vim.fn.argv(0) == "scope.txt"
assert(vim.fn.getcwd() == (from_home and home or repo))
-- 隔离环境没有实际云盘。模拟同名本地路径、绑定挂载和叠加的 Drive 挂载。
local readfile = vim.fn.readfile
local mounts = { "disk " .. home .. "/Local btrfs rw 0 0", "disk " .. home .. "/Pictures btrfs rw 0 0" }
local remote = { "Share", "Cloud", "Documents", "Pictures", "Music", "Archive", "Videos" }
for _, dir in ipairs(remote) do
  table.insert(mounts, "remote " .. home .. "/" .. dir .. " fuse.rclone rw 0 0")
end
vim.fn.readfile = function(path, ...)
  if path == "/proc/self/mounts" then return mounts end
  return readfile(path, ...)
end
local function results(p)
  assert(vim.wait(3000, function() return not p:is_active() end))
  local paths = {}
  for _, item in ipairs(p:items()) do paths[item.file] = true end
  return paths
end
for _, source in ipairs({ "files", "grep", "grep_word" }) do
  local p = Snacks.picker.pick({
    source = source, search = source ~= "files" and "scopeprobe" or "",
    layout = { hidden = { "preview" } },
  })
  local paths = results(p)
  if from_home then
    assert(paths["scope.txt"] and paths["Local/scope.txt"] and not paths[".config/scope.txt"])
    assert(not paths["Projects/demo/src/a/b/c/scope.txt"])
    p.opts.actions.toggle_hidden(p)
    local hidden = results(p)
    assert(hidden[".config/scope.txt"])
    for _, dir in ipairs(vim.list_extend({ "node_modules", ".cache" }, remote)) do
      local file = dir .. "/scope.txt"
      assert(not paths[file] and not hidden[file], source .. " " .. file)
    end
    assert(paths["Projects/demo/Share/scope.txt"] and paths["Projects/demo/Cloud/scope.txt"])
  else
    assert(paths["src/a/b/c/scope.txt"] and paths[".github/scope.txt"])
    assert(paths["Share/scope.txt"] and paths["Cloud/scope.txt"])
    assert(not paths["node_modules/scope.txt"] and not paths[".venv/scope.txt"])
  end
  p:close()
end
local config = require("snacks.picker.config")
local opts = config.get({ source = "files", cwd = home, hidden = true,
  args = { "--max-depth", "2" }, exclude = { "custom" } })
assert(opts.hidden and vim.deep_equal(opts.args, { "--max-depth", "2" }))
for _, name in ipairs({ "custom", "node_modules", "/Share", "/Cloud" }) do
  assert(vim.fn.count(opts.exclude, name) == 1)
end
assert(not config.get({ source = "files", cwd = repo, hidden = false }).hidden)
local explicit = config.get({ source = "files", cwd = home, dirs = { repo } })
assert(explicit.hidden and not vim.tbl_contains(explicit.args or {}, "--max-depth"))
vim.fn.readfile = readfile
if from_home then
  local p = Snacks.picker.files({ layout = { hidden = { "preview" } } })
  local local_files = results(p)
  assert(local_files["Share/scope.txt"] and local_files["Cloud/scope.txt"])
  p:close()
end
print("Picker scope PASS " .. vim.fn.getcwd())
LUA
  for file in scope.txt Projects/demo/src/a/b/c/scope.txt; do
    nvim --headless -n -i NONE -c 'lua local ok, err = xpcall(function() dofile("/tmp/scope.lua") end, debug.traceback); if not ok then print(err); vim.cmd.cquit() end' -c 'qa!' "$file" </dev/null
  done
)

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

# 不使用个人 Git 配置，所有改动均位于沙箱的临时项目。
cat >features.lua <<'LUA'
local api, fn = vim.api, vim.fn
local function keys(seq)
  api.nvim_feedkeys(api.nvim_replace_termcodes(seq, true, false, true), "xt", false)
end
local function wait_for(condition)
  assert(vim.wait(5000, condition), vim.v.errmsg)
end
assert(not package.loaded["schemastore.catalog"] and not package.loaded["grug-far"])
local lib = require("lazydev.config").words["vim%.uv"][1]
assert(fn.isdirectory(lib) == 1, lib)
vim.cmd.enew()
api.nvim_set_current_line("hello world")
keys('ysiw"')
assert(api.nvim_get_current_line() == '"hello" world')
keys('cs"\'')
assert(api.nvim_get_current_line() == "'hello' world")
keys("ds'yss]")
assert(api.nvim_get_current_line() == "[hello world]")
keys("ds]0viwS}")
assert(api.nvim_get_current_line() == "{hello} world")
assert(fn.maparg("s", "n", false, true).desc == "快速跳转")
api.nvim_buf_set_lines(0, 0, -1, false, { "one", "two", "three" })
keys("gg<M-j>")
assert(fn.getline(2) == "one")
api.nvim_buf_set_lines(0, 0, -1, false, { "a=1", "bar=3" })
keys("ggVj c==<cr>")
assert(fn.getline(1):find("=") == fn.getline(2):find("="))
api.nvim_buf_set_lines(0, 0, -1, false, { "a = {1, 2, 3}" })
keys("gg0f{ cj")
assert(fn.line("$") == 5)
keys("gg0f{ cj")
assert(fn.getline(1) == "a = {1, 2, 3}")
api.nvim_buf_set_lines(0, 0, -1, false, { "TODO FIXME HACK #abcdef" })
wait_for(function() return #MiniHipatterns.get_matches() == 4 end)
local context = require("treesitter-context")
keys(" ut")
assert(not context.enabled())
keys(" ut")
assert(context.enabled())
vim.cmd.enew({ bang = true })
for _, spec in ipairs({ { "json", "jsonls" }, { "yaml", "yamlls" } }) do
  local ft, server = unpack(spec)
  local path = "sample." .. ft
  fn.writefile({ "{}" }, path)
  vim.cmd.edit(path)
  wait_for(function()
    local client = vim.lsp.get_clients({ bufnr = 0, name = server })[1]
    return client and client.initialized and not vim.tbl_isempty(client.settings[ft].schemas or {})
  end)
end
fn.writefile({ "#!/usr/bin/env bash", "unused=world", "echo $1", "cd /tmp" }, "probe.sh")
vim.lsp.enable("bashls", false)
vim.cmd.edit("probe.sh")
vim.cmd.write()
local ns = require("lint").get_namespace("shellcheck")
wait_for(function() return #vim.diagnostic.get(0, { namespace = ns }) == 3 end)
vim.lsp.enable("bashls")
vim.cmd("doautocmd FileType sh")
wait_for(function() return #vim.lsp.get_clients({ bufnr = 0, name = "bashls" }) > 0 end)
assert(#vim.diagnostic.get(0, { namespace = ns }) == 0)
vim.cmd.write()
wait_for(function() return #vim.diagnostic.get(0) >= 3 end)
vim.wait(250)
local counts = {}
for _, diag in ipairs(vim.diagnostic.get(0)) do
  local code = tostring(diag.code):gsub("^SC", "")
  counts[code] = (counts[code] or 0) + 1
end
for _, code in ipairs({ "2034", "2086", "2164" }) do assert(counts[code] == 1, vim.inspect(counts)) end
-- 替换预览不能改动磁盘，执行后才应同时更新两个文件。
fn.writefile({ "probe_token" }, "one.txt")
fn.writefile({ "probe_token" }, "two.txt")
keys(" fR")
wait_for(function() return require("grug-far").is_instance_open(0) end)
local replace = require("grug-far").get_instance(0)
replace:when_ready(function()
  replace:update_input_values({ search = "probe_token", replacement = "changed_token" })
  replace:search()
end)
wait_for(function()
  local info = replace:get_status_info()
  return info.status == "success" and info.stats.files == 2
end)
assert(fn.readfile("one.txt")[1] == "probe_token" and fn.readfile("two.txt")[1] == "probe_token")
replace:replace()
wait_for(function()
  return fn.readfile("one.txt")[1] == "changed_token" and fn.readfile("two.txt")[1] == "changed_token"
end)
wait_for(function() return replace:get_status_info().status == "success" end)
replace:close()
assert(vim.v.errmsg == "", vim.v.errmsg)
print("editor tools PASS")
LUA
nvim --headless -i NONE -n -c 'lua local ok, err = xpcall(function() dofile("/tmp/features.lua") end, debug.traceback); if not ok then print(err); vim.cmd.cquit() end' -c 'qa!' project/a/default.nix </dev/null

cat >review.lua <<'LUA'
-- 行历史必须过滤未改动光标所在行的提交，打开审查不能切换版本。
local api, fn = vim.api, vim.fn
local key = vim.env.REVIEW_KEY
local before = fn.system({ "git", "rev-parse", "HEAD" })
api.nvim_feedkeys(" " .. key, "xt", false)
if key == "gc" then
  local picker
  assert(vim.wait(4000, function()
    picker = Snacks.picker.get()[1]
    return picker and not picker:is_active() and picker:current()
  end))
  picker:action("confirm")
end
local mode = key == "gD" and "explorer" or "history"
local label = ({ gD = "改动  1", gf = "default.nix (3)", gl = "default.nix (2)", gc = "^! (1)" })[key]
local function title()
  return api.nvim_eval_statusline(vim.o.tabline, { use_tabline = true }).str
end
local function status()
  return api.nvim_eval_statusline(vim.o.statusline, {}).str
end
assert(vim.wait(5000, function()
  local session = require("codediff.api").get_session()
  if not session or session.mode ~= mode then return false end
  if not title():find(key == "gD" and "代码审查" or "提交历史", 1, true) then return false end
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    local buf = api.nvim_win_get_buf(win)
    local header = table.concat(api.nvim_buf_get_lines(buf, 0, 3, false), " ")
    if header:find(label, 1, true) then return true end
  end
end), key .. " " .. vim.v.errmsg)
if key == "gD" then
  -- 文件列表会用 winhighlight 重映射 Normal，行号与语法应在代码窗口测量。
  assert(vim.wait(3000, function() return title():find("工作区") and status():find("行内对比") end))
  api.nvim_set_current_win(require("codediff.api").get_session().modified.winid)
  local function hl(name) return api.nvim_get_hl(0, { name = name, link = false }) end
  local function contrast(fg, bg)
    local function channel(c)
      local x = (c % 256) / 255
      return x <= 0.04045 and x / 12.92 or ((x + 0.055) / 1.055) ^ 2.4
    end
    local function luminance(c)
      return 0.2126 * channel(math.floor(c / 65536)) + 0.7152 * channel(math.floor(c / 256)) + 0.0722 * channel(c)
    end
    local a, b = luminance(fg), luminance(bg)
    return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
  end
  local function check_colors()
    local seen = {}
    for _, kind in ipairs({ "Error", "Warn", "Info", "Hint", "Ok" }) do
      local fg = hl("Diagnostic" .. kind).fg
      local label = hl("DiagnosticVirtualText" .. kind)
      assert(fg and not seen[fg] and label.fg == fg, kind)
      seen[fg] = true
      assert(hl("DiagnosticSign" .. kind).fg == fg and hl("DiagnosticUnderline" .. kind).sp == fg)
      assert(contrast(fg, label.bg) >= 4.5, kind)
    end
    for target, groups in pairs({
      DiagnosticOk = { "GitSignsAdd", "CodeDiffGutterInsert", "SnacksPickerGitStatusAdded" },
      DiagnosticWarn = { "GitSignsChange", "CodeDiffStatusModified", "SnacksPickerGitStatusModified", "Md3eWarn" },
      DiagnosticError = { "GitSignsDelete", "CodeDiffGutterDelete", "SnacksNotifierTitleError" },
      Function = { "@function.call", "@lsp.type.function", "BlinkCmpKindFunction" },
      Md3eField = { "@property", "@lsp.type.property", "BlinkCmpKindField" },
    }) do
      for _, group in ipairs(groups) do assert(hl(group).fg == hl(target).fg, group) end
    end
    for _, group in ipairs({ "Search", "CurSearch", "LineNr", "@punctuation.bracket", "Md3eError", "Md3eWarn" }) do
      local h = hl(group)
      assert(contrast(h.fg, h.bg or hl("Normal").bg) >= 4.5, group)
    end
  end
  check_colors()
  for _, kind in ipairs({ "Insert", "Delete" }) do
    local line, word = hl("CodeDiffLine" .. kind), hl("CodeDiffChar" .. kind)
    assert(line.bg and line.bg == hl("Md3eLine" .. kind).bg)
    assert(word.bg and word.bg ~= line.bg and word.bold)
  end
  assert(hl("CodeDiffLineInsert").bg ~= hl("CodeDiffLineDelete").bg)
  -- 模拟审查中途 DMS 更新配色，检查插件派生的高亮也随之重建。
  local palette = fn.expand("~/.cache/nvim_colors.lua")
  fn.mkdir(fn.fnamemodify(palette, ":h"), "p")
  local old = hl("CodeDiffLineInsert").bg
  fn.writefile({ 'base = "#e0dbe5"', 'text = "#34313a"', 'primary = "#655789"' }, palette)
  api.nvim_exec_autocmds("FocusGained", {})
  assert(vim.o.background == "light" and hl("CodeDiffLineInsert").bg ~= old)
  assert(hl("CodeDiffLineInsert").bg == hl("Md3eLineInsert").bg and hl("CodeDiffCharDelete").bold)
  check_colors()
  -- 编辑区与终端代码预览同底，输入框和当前行仍应有独立层次。
  fn.writefile({ 'base = "#211e26"', 'crust = "#211e26"', 'text = "#eae3ef"', 'primary = "#cec0ec"',
    'surface0 = "#141218"', 'surface1 = "#1b181f"', 'surface2 = "#211e26"', 'surface3 = "#27242d"' }, palette)
  api.nvim_exec_autocmds("FocusGained", {})
  for _, name in ipairs({ "Normal", "NormalNC", "StatusLine", "FloatBorder", "SnacksDashboardNormal", "Md3eLake00" }) do
    assert(hl(name).bg == 0x211e26, name)
  end
  for _, name in ipairs({ "CursorLine", "NormalFloat", "Md3eDiffPanel", "SnacksPickerInput", "Md3eTabVisible" }) do
    assert(hl(name).bg and hl(name).bg ~= hl("Normal").bg, name)
  end
  check_colors()
  -- 兼容旧模板，颜色别名完全相同时功能色仍应分离。
  fn.writefile({ 'base = "#000000"', 'text = "#eae3ef"', 'primary = "#cec0ec"',
    'secondary = "#cec0ec"', 'green = "#cec0ec"', 'yellow = "#cec0ec"', 'blue = "#cec0ec"' }, palette)
  api.nvim_exec_autocmds("FocusGained", {})
  assert(vim.o.background == "dark" and hl("CursorLineNr").fg == 0xcec0ec)
  check_colors()
  fn.delete(palette)
  api.nvim_feedkeys("t", "xt", false)
  assert(vim.wait(3000, function() return status():find("左右对比") end))
  api.nvim_feedkeys("q", "xt", false)
  assert(vim.wait(3000, function() return not title():find("代码审查") and title():find("default.nix", 1, true) end))
  -- 两侧均为历史版本时，无需切换焦点即可显示版本号。
  vim.cmd("CodeDiff file HEAD~2 HEAD --side-by-side")
  assert(vim.wait(3000, function()
    return title():find(before:sub(1, 7), 1, true) and not status():find("codediff://", 1, true)
  end), title())
end
assert(fn.system({ "git", "rev-parse", "HEAD" }) == before)
assert(fn.system({ "git", "status", "--short" }) == " M a/default.nix\n")
assert(fn.readfile("a/default.nix")[1] == "{ value=6; }")
assert(vim.v.errmsg == "", vim.v.errmsg)
print("CodeDiff " .. key .. " PASS")
LUA
(
  cd /tmp/project
  git init -q
  git config user.name "Example"
  git config user.email "test@example.invalid"
  git add .
  git commit -qm initial
  echo '{ value=5; }' >a/default.nix
  git add a/default.nix
  git commit -qm second
  echo '# third' >>a/default.nix
  git add a/default.nix
  git commit -qm third
  printf '%s\n' '{ value=6; }' '# third' >a/default.nix
  for key in gD gf gl gc; do
    REVIEW_KEY="$key" nvim --headless -i NONE -n -c 'lua local ok, err = xpcall(function() dofile("/tmp/review.lua") end, debug.traceback); if not ok then print(err); vim.cmd.cquit() end' -c 'qa!' a/default.nix </dev/null
  done
)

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
