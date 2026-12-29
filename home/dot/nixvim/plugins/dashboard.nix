# ---
# Module: NixVim Dashboard
# Description: 让启动页的山景和操作栏随终端尺寸调整
# Scope: Home Manager
# ---

{ lib, ... }: {
  programs.nixvim.extraConfigLuaPre = lib.mkBefore ''
    local started = vim.uv.hrtime()
    vim.api.nvim_create_autocmd("VimEnter", {
      once = true,
      callback = function()
        _M.config_ms = (vim.uv.hrtime() - started) / 1e6
      end,
    })

    -- Nix 包路径和脚本记录中的真实路径可能不同，两者映射到同一插件。
    local function plugin_stats()
      local roots, list = {}, {}
      for _, path in ipairs(vim.api.nvim_list_runtime_paths()) do
        local name = path:match("/pack/myNeovimPackages/start/([^/]+)$")
        if name then
          local plugin = { text = name }
          roots[path] = plugin
          roots[vim.uv.fs_realpath(path) or path] = plugin
          list[#list + 1] = plugin
        end
      end
      for _, script in ipairs(vim.fn.getscriptinfo()) do
        local root = script.name:match("^(.+)/plugin/") or script.name:match("^(.+)/colors/")
        if roots[root] then roots[root].script = true end
      end
      -- 只查看已经加载的模块导出的函数，不调用 require 或模块的元方法。
      local function record(fn)
        if type(fn) ~= "function" then return end
        local plugin = roots[debug.getinfo(fn, "S").source:match("^@(.+)/lua/")]
        if plugin then plugin.module = true end
      end
      for _, mod in pairs(package.loaded) do
        if type(mod) == "table" then
          for _, fn in next, mod do record(fn) end
        else
          record(mod)
        end
      end
      local loaded = 0
      for _, plugin in ipairs(list) do
        if plugin.module or plugin.script then loaded = loaded + 1 end
      end
      return { list = list, count = ("%d/%d"):format(loaded, #list) }
    end

    local function show_plugins(stats)
      Snacks.picker.pick({
        title = "插件加载记录 · " .. stats.count,
        items = vim.deepcopy(stats.list),
        layout = { hidden = { "preview" } },
        format = function(item)
          local label = item.module and (item.script and "脚本 + Lua" or "Lua 模块")
            or (item.script and "脚本" or "未观测到")
          local compact = vim.o.columns < 52
          return {
            { (item.module or item.script) and "●  " or "○  ", item.module and "SnacksPickerDir" or "SnacksDashboardDir" },
            { compact and item.text or ("%-27s"):format(item.text), "SnacksPickerFile" },
            { compact and "  " .. label or label, "SnacksDashboardDir" },
          }
        end,
        confirm = function(picker) picker:close() end,
      })
    end
  '';

  programs.nixvim.plugins.snacks.settings.dashboard = {
    enabled = true;
    pane_gap = 0;
    preset.keys = [
      { key = "f"; icon = " "; desc = "查找文件"; action = "<leader>ff"; }
      { key = "g"; icon = " "; desc = "搜索文本"; action = "<leader>fg"; }
      { key = "e"; icon = "󰙅 "; desc = "浏览目录"; action = "<leader>e"; }
      { key = "r"; icon = "󰋚 "; desc = "恢复项目"; action = "<leader>pr"; }
      { key = "n"; icon = " "; desc = "新建文件"; action = ":ene | startinsert"; }
      { key = "?"; icon = "󰌌 "; desc = "快捷键"; action = "<leader>?"; }
      { key = "q"; icon = "󰗼 "; desc = "退出"; action = ":q"; }
    ];
    sections = [
      {
        __raw = ''
          function(d)
            local size = d:size()
            local wide = size.width >= 90
            local width = math.max(1, math.min(44, size.width - 2))
            d.opts.width = width
            local items, keys = {}, d.opts.preset.keys
            local function add(pane, text, gap, item)
              items[#items + 1] = {
                pane = pane, text = text, padding = gap,
                key = item and item.key, action = item and item.action,
              }
            end
            local function chip(label, group)
              return { { "", hl = group .. "Cap" }, { " " .. label .. " ", hl = group },
                { "", hl = group .. "Cap" } }
            end
            local function fit(str, max)
              str = vim.fn.strtrans(str)
              if vim.fn.strdisplaywidth(str) <= max then return str end
              local count = vim.fn.strchars(str, 1)
              local n = math.min(max - 1, count)
              while n > 0 do
                local tail = vim.fn.strcharpart(str, count - n, n, 1)
                if vim.fn.strdisplaywidth(tail) < max then return "…" .. tail end
                n = n - 1
              end
              return "…"
            end

            -- 双栏共用整幅图，单栏仅取左半幅字标。连续同色段共用一个高亮。
            local full = wide and size.height >= 27
            local hero = width == 44 and size.height >= (wide and 19 or 23)
            if hero then
              local pixels = vim.split([[${builtins.readFile ./lake.txt}]], "\n", { trimempty = true })
              local rows = full and 32 or 16
              if not full then
                -- 矮窗口保留字标，给裁出的横幅补齐四角。
                local edge = wide and 88 or 44
                for y = 1, rows do
                  local n = ({ 4, 2, 1, 1 })[math.min(y, rows + 1 - y)] or 0
                  local cut = ("0"):rep(n)
                  pixels[y] = cut .. pixels[y]:sub(1 + n, edge - n) .. cut
                end
              end
              for pane = 1, wide and 2 or 1 do
                for y = 1, rows, 2 do
                  local line = {}
                  for x = (pane - 1) * width + 1, pane * width do
                    local hl = "Md3eLake" .. pixels[y]:sub(x, x) .. pixels[y + 1]:sub(x, x)
                    if line[#line] and line[#line].hl == hl then
                      line[#line][1] = line[#line][1] .. "▀"
                    else
                      line[#line + 1] = { "▀", hl = hl }
                    end
                  end
                  add(pane, line, 0)
                end
              end
            end
            -- 首次绘制时取样，缩放和打开详情不改变这份记录。
            d.plugins = d.plugins or plugin_stats()
            local height = size.height - (hero and (full and 16 or 8) or 0)
            local footer = width >= 24 and height >= 10
            if footer and not wide then height = height - 1 end
            local recent = Snacks.dashboard.sections.recent_files({ limit = 5 })()
            local roomy = height >= (wide and 16 or (#recent == 0 and 16 or 29))
            local gap = roomy and 1 or 0
            local split = wide and #recent == 0
            local function action(item, pane, pad)
              local line = chip(item.key, item.file and "Md3eTabVisible" or "Md3eTabActive")
              if width >= 18 then
                line[#line + 1] = { "   " }
                line[#line + 1] = item.file and Snacks.dashboard.icon(item.file, "file")
                  or { item.icon, hl = "icon" }
              end
              local label = item.file and vim.fn.fnamemodify(item.file, ":~:.") or item.desc
              line[#line + 1] = { " " .. fit(label, math.max(1, width - (width >= 18 and 12 or 6))), hl = "desc" }
              add(pane, line, pad, item)
            end
            local function heading(pane, title)
              add(pane, { { "  " .. title .. "   ", hl = "header" },
                { ("─"):rep(math.max(0, width - vim.fn.strdisplaywidth(title) - 9)), hl = "FloatBorder" } }, gap)
            end
            if height >= 10 and width >= 26 then
              local cwd = fit(vim.fn.fnamemodify(vim.fn.getcwd(), ":~"), width - 9)
              add(1, hero and { { "  󰉋   " .. cwd, hl = "dir" } }
                or chip("    N I X V I M ", "Md3eTabActive"), 1)
              if wide then
                local v = vim.version()
                local version = ("   Neovim %d.%d.%d  "):format(v.major, v.minor, v.patch)
                add(2, { { version, width = width, align = "right", hl = "dir" } }, 1)
              end
            end
            if wide and height >= 11 then
              heading(1, "快速开始")
              heading(2, split and "工作区" or "最近文件")
            end
            for i, key in ipairs(keys) do
              if split then
                action(key, (key.key == "r" or i > 5) and 2 or 1, gap)
              elseif not wide or i <= 5 then
                action(key, 1, gap)
              end
            end
            if not split then
              local limit = wide and 5 or math.min(5, math.floor((height - 11 - gap * 8) / (1 + gap)))
              if not wide and #recent > 0 and limit > 0 then
                items[#items].padding = 1
                heading(1, "最近文件")
              end
              for i, file in ipairs(recent) do
                if i > limit then break end
                file.key = tostring(i)
                action(file, wide and 2 or 1, gap)
              end
              if wide then
                for _ = #recent + 1, 5 do add(2, " ", gap) end
                action(keys[6], 1, 0)
                action(keys[7], 2, 0)
              end
            end
            if footer then
              local timing = _M.config_ms and ("%.1f ms"):format(_M.config_ms) or "…"
              local info = chip("p", "Md3eTabVisible")
              info[#info + 1] = { width >= 42 and "     插件  " or "  ", hl = "dir" }
              info[#info + 1] = { d.plugins.count, hl = "header" }
              local timer = { { width >= 42 and "    󱎫  配置  " or "  ", hl = "dir" }, { timing, hl = "icon" } }
              if wide then
                info[#info + 1] = { "   查看详情", hl = "dir" }
                if split then add(2, " ", gap) end
                if height >= 17 or not roomy then
                  add(1, " ", 0)
                  add(2, " ", 0)
                end
                add(2, timer, 0)
              else
                vim.list_extend(info, timer)
              end
              add(1, info, 0, { key = "p", action = function() show_plugins(d.plugins) end })
            end
            return items
          end
        '';
      }
    ];
  };
}
