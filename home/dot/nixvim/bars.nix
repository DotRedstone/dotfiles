# ---
# Module: NixVim Bars
# Description: 绘制按可用列宽裁剪的缓冲区标签、分屏路径和编辑状态
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.extraConfigLuaPost = ''
    do
      local api, fn = vim.api, vim.fn
      local width = fn.strdisplaywidth
      local function literal(s)
        return (fn.strtrans(s):gsub("%%", "%%%%"))
      end
      local function pill(group, content)
        local hl = "%#Md3e" .. group
        return hl .. "Cap#" .. hl .. "# " .. content .. " " .. hl .. "Cap#%#Md3eTabFill#"
      end
      local function shorten(text, max)
        if width(text) <= max then return text end
        -- 目录和文件后缀都可能是区分标签的唯一线索。
        local count = fn.strchars(text, 1)
        local tail = math.min(count, math.floor(max / 2))
        local function last(n) return fn.strcharpart(text, count - n, n, 1) end
        while tail > 0 and width(last(tail)) > math.floor(max / 2) do tail = tail - 1 end
        local ending = "…" .. last(tail)
        local room = max - width(ending)
        local head = math.min(room, count - tail)
        while head > 0 and width(fn.strcharpart(text, 0, head, 1)) > room do head = head - 1 end
        return fn.strcharpart(text, 0, head, 1) .. ending
      end

      -- 同名文件按最短可区分目录展示。只在文件列表或路径变化时重新计算。
      local labels
      local function collect()
        local items, counts = {}, {}
        for _, buf in ipairs(api.nvim_list_bufs()) do
          local b, path = vim.bo[buf], api.nvim_buf_get_name(buf)
          if b.buflisted and b.buftype == "" then
            local name = path ~= "" and fn.fnamemodify(path, ":t") or ("未命名 " .. buf)
            local item = { id = buf, name = name, path = path }
            items[#items + 1] = item
            counts[item.name] = (counts[item.name] or 0) + 1
          end
        end
        local icons = require("nvim-web-devicons")
        for _, item in ipairs(items) do
          local name = item.name
          item.icon = icons.get_icon(name, fn.fnamemodify(name, ":e"), { default = true }) or ""
          local dir = vim.fs.dirname(item.path)
          while item.path ~= "" and counts[name] > 1 and dir and dir ~= "/" do
            name = vim.fs.basename(dir) .. "/" .. name
            dir = vim.fs.dirname(dir)
            if not counts[name] then
              counts[name] = 0
              for _, other in ipairs(items) do
                if vim.endswith(other.path, "/" .. name) then counts[name] = counts[name] + 1 end
              end
            end
          end
          item.label = name
        end
        return items
      end

      local last
      _G.md3e_switch_buf = function(id)
        if api.nvim_buf_is_valid(id) then api.nvim_set_current_buf(id) end
      end
      _G.build_md3e_tabline = function()
        labels = labels or collect()
        local active = api.nvim_get_current_buf()
        if vim.bo.buftype == "" then last = active end
        local items, pinned, focus = {}, 0, 1
        for _, item in ipairs(labels) do
          if vim.b[item.id].pinned then
            pinned = pinned + 1
            table.insert(items, pinned, item)
          else
            items[#items + 1] = item
          end
        end
        if #items == 0 then return "%#Md3eTabFill#%=" end
        for i, item in ipairs(items) do if item.id == last then focus = i end end

        -- 先为活动项预留空间，再向两侧扩展，避免原生截断把活动文件挤出屏幕。
        local remaining = vim.o.columns - 7
        local first, final, parts = focus, focus, {}
        local function add(i)
          local item = items[i]
          if not item then return false end
          local id = item.id
          local prefix = (i <= pinned and "" or item.icon) .. " "
          local suffix = vim.bo[id].modified and " ●" or ""
          local max = math.min(32, math.max(1, vim.o.columns - 12 - width(prefix .. suffix)))
          local text = prefix .. shorten(item.label, max) .. suffix
          local size = width(text) + 5
          if i ~= focus and size > remaining then return false end
          remaining = remaining - size
          local group = i == focus and "TabActive" or (fn.bufwinid(id) >= 0 and "TabVisible" or "TabInactive")
          local tab = "%" .. id .. "@v:lua.md3e_switch_buf@" .. pill(group, literal(text)) .. "%T "
          if i < focus then table.insert(parts, 1, tab) else parts[#parts + 1] = tab end
          return true
        end
        add(focus)
        local left, right = true, true
        while left or right do
          left = left and add(first - 1)
          right = right and add(final + 1)
          if left then first = first - 1 end
          if right then final = final + 1 end
        end
        return "%#Md3eTabFill#" .. (first > 1 and " ‹ " or " ") .. table.concat(parts)
          .. (final < #items and "› " or "") .. "%="
      end

      _G.build_md3e_winbar = function()
        local win = tonumber(vim.g.statusline_winid) or api.nvim_get_current_win()
        local path = api.nvim_buf_get_name(api.nvim_win_get_buf(win))
        local label = path == "" and "[No Name]" or fn.fnamemodify(path, ":h:t") .. " 󰅂 " .. fn.fnamemodify(path, ":t")
        local group = win == api.nvim_get_current_win() and "TabVisible" or "TabInactive"
        local cols = math.max(1, api.nvim_win_get_width(win) - 6)
        return " " .. pill(group, literal(shorten(label, cols))) .. "%="
      end

      local modes = { n = "NORMAL", i = "INSERT", v = "VISUAL", V = "LINES",
        ["\22"] = "BLOCK", c = "COMMAND", R = "REPLACE", t = "TERM" }
      _G.md3e_status = function()
        local ft = vim.bo.filetype
        if ft == "snacks_input" then
          return " " .. pill("Insert", "  输入") .. " %= " .. pill("TabVisible", "Enter 确认") .. " "
        end
        if ft == "snacks_picker_input" or ft == "snacks_picker_list" then
          local cwd = fn.getcwd()
          for _, picker in ipairs(Snacks.picker.get()) do
            if picker.layout and picker:is_focused() then
              cwd = picker:cwd() or cwd
              break
            end
          end
          local cols = vim.o.columns
          local hint = cols >= 96 and "↑↓ 选择    Alt-P 预览    " or ""
          local path = fn.fnamemodify(cwd, ":~")
          if cols < 62 then
            return " " .. pill("TabActive", "") .. " " .. literal(shorten(path, math.max(1, cols - 24)))
              .. " %= " .. pill("TabVisible", "↵  Esc") .. " "
          end
          return " " .. pill("TabActive", ft == "snacks_picker_input" and "  搜索" or "󰙅  浏览")
            .. " " .. literal(shorten(path, cols - 46 - width(hint))) .. " %= " .. hint
            .. pill("TabVisible", "Enter 打开") .. " " .. pill("TabVisible", "Esc 返回") .. " "
        end
        local mode = fn.mode():sub(1, 1)
        local group = mode == "i" and "Insert" or mode == "R" and "Error"
          or mode == "n" and "TabActive" or "Visual"
        local left = pill(group, modes[mode] or "VIM")
        local git = vim.b.gitsigns_status_dict
        if git and git.head and git.head ~= "" and vim.o.columns >= 90 then
          left = left .. " " .. pill("TabVisible", " " .. literal(git.head) .. " " .. literal(vim.b.gitsigns_status or ""))
        end
        local right = {}
        local rec = fn.reg_recording()
        if rec ~= "" then table.insert(right, pill("Error", "● @" .. literal(rec))) end
        if vim.v.hlsearch == 1 then
          local ok, sc = pcall(fn.searchcount, { recompute = 0 })
          if ok and sc and sc.total and sc.total > 0 then table.insert(right, sc.current .. "/" .. sc.total) end
        end
        if vim.bo.filetype == "bigfile" then table.insert(right, "大文件") end
        if vim.b.autoformat then table.insert(right, "自动格式化") end
        local counts = vim.diagnostic.count(0)
        if counts[1] then table.insert(right, pill("Error", " " .. counts[1])) end
        if counts[2] then table.insert(right, " " .. counts[2]) end
        if vim.o.columns >= 105 then
          for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
            table.insert(right, literal(client.name))
          end
        end
        table.insert(right, pill(group, "%p%%  %l:%c"))
        return " " .. left .. " %<%f%m%r %= " .. table.concat(right, " ") .. " "
      end

      local function sync_windows()
        local code = {}
        for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
          if api.nvim_win_get_config(win).relative == "" and vim.bo[api.nvim_win_get_buf(win)].buftype == "" then
            code[#code + 1] = win
          end
        end
        for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
          local target = "%!v:lua.build_md3e_winbar()"
          if #code > 1 and vim.tbl_contains(code, win) then
            if vim.wo[win].winbar == "" then vim.wo[win].winbar = target end
          elseif vim.wo[win].winbar == target then
            vim.wo[win].winbar = ""
          end
        end
      end
      local group = api.nvim_create_augroup("warden_bars", { clear = true })
      api.nvim_create_autocmd({ "BufAdd", "BufDelete", "BufWipeout", "BufFilePost", "BufEnter", "FileType" }, {
        group = group, callback = function() labels = nil end,
      })
      api.nvim_create_autocmd({ "WinEnter", "WinClosed", "TabEnter", "BufWinEnter", "FileType" }, {
        group = group, callback = vim.schedule_wrap(sync_windows),
      })
      vim.o.statusline = "%!v:lua.md3e_status()"
      vim.o.tabline = "%!v:lua.build_md3e_tabline()"
    end
  '';
}
