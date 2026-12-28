# ---
# Module: NixVim - Colorscheme
# Description: Catppuccin theme configuration with DMS dynamic palette integration
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim = {
    colorschemes.catppuccin.enable = true;

    extraConfigLuaPre = ''
      local function read_dms_palette()
        local palette_path = vim.fn.expand("~/.cache/nvim_colors.lua")
        if vim.fn.filereadable(palette_path) == 1 then
          local ok, palette = pcall(dofile, palette_path)
          if ok and type(palette) == "table" and type(palette.base) == "string"
              and palette.base:match("^#%x%x%x%x%x%x$") then
            return palette
          end
        end
        return {}
      end

      -- DMS 会更新这份调色板，背景色与高亮必须来自同一次渲染。
      local function background_for(base)
        if not base then
          return "dark"
        end
        local r = tonumber(base:sub(2, 3), 16)
        local g = tonumber(base:sub(4, 5), 16)
        local b = tonumber(base:sub(6, 7), 16)
        return (r * 299 + g * 587 + b * 114) > 128000 and "light" or "dark"
      end

      _G.build_md3e_lualine_theme = function(p)
        if type(p) ~= "table" or not p.primary then
          return "auto"
        end
        local c_bg = p.crust or p.base or "#0d0e13"
        local c_high = p.surface2 or p.surface0
        local c_fg = p.on_surface or p.text
        local c_muted = p.on_surface_variant or p.subtext0
        local pri_c = p.primary_container or c_high
        local on_pri_c = p.on_primary_container or c_fg
        local sec_c = p.secondary_container or c_high
        local on_sec_c = p.on_secondary_container or c_fg
        local err_c = p.error_container or p.error
        local on_err_c = p.on_error_container or p.on_primary

        local function mode_colors(accent, on_accent)
          return {
            a = { fg = on_accent, bg = accent, gui = "bold" },
            b = { fg = c_fg, bg = c_high },
            c = { fg = c_muted, bg = c_bg },
            x = { fg = c_muted, bg = c_bg },
            y = { fg = on_sec_c, bg = sec_c },
            z = { fg = on_accent, bg = accent, gui = "bold" },
          }
        end

        return {
          normal = mode_colors(pri_c, on_pri_c),
          insert = mode_colors(p.secondary_container or p.secondary, on_sec_c),
          visual = mode_colors(p.tertiary_container or p.tertiary, p.on_tertiary_container or p.on_tertiary),
          replace = mode_colors(err_c, on_err_c),
          command = mode_colors(p.primary, p.on_primary),
          inactive = {
            a = { fg = c_muted, bg = p.surface1 or p.surface0 },
            b = { fg = c_muted, bg = c_bg },
            c = { fg = c_muted, bg = c_bg },
          },
        }
      end

      local md3e_sidebar_fts = {
        snacks_picker_list = true,
        snacks_layout_box = true,
        snacks_picker_input = true,
        snacks_terminal = true,
        ["neo-tree"] = true,
        trouble = true,
        aerial = true,
        qf = true,
        help = true,
        man = true,
        ["grug-far"] = true,
      }
      local md3e_sidebar_bts = {
        nofile = true,
        prompt = true,
        quickfix = true,
        help = true,
        terminal = true,
        acwrite = true,
      }
      _G.md3e_is_sidebar_buf = function(bufnr)
        if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
          return true
        end
        if md3e_sidebar_bts[vim.bo[bufnr].buftype] then
          return true
        end
        if md3e_sidebar_fts[vim.bo[bufnr].filetype] then
          return true
        end
        return false
      end

      -- 文件名和分支名中的百分号不能作为状态栏格式指令解析。
      local function statusline_text(text)
        return (text:gsub("%%", "%%%%"))
      end

      -- MD3E 顶部悬浮圆角胶囊标签栏（替代矩形 bufferline）
      _G.md3e_switch_buf = function(bufnr, _clicks, _btn, _mods)
        if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
          vim.api.nvim_set_current_buf(bufnr)
        end
      end

      _G.build_md3e_tabline = function()
        local cur_buf = vim.api.nvim_get_current_buf()
        local cur_win_float = (vim.api.nvim_win_get_config(0).relative or "") ~= ""
        local visible_bufs = {}
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          local cfg = vim.api.nvim_win_get_config(win)
          if (cfg.relative or "") == "" then
            visible_bufs[vim.api.nvim_win_get_buf(win)] = true
          end
        end

        local devicons_ok, devicons = pcall(require, "nvim-web-devicons")
        local parts = { "%#Md3eTabFill# " }
        local listed = vim.fn.getbufinfo({ buflisted = 1 })
        for _, info in ipairs(listed) do
          local bufnr = info.bufnr
          local raw_name = info.name or ""
          if _G.md3e_is_sidebar_buf(bufnr) or raw_name == "" then
            goto continue_tab
          end
          local name = vim.fn.fnamemodify(raw_name, ":t")
          if vim.fn.strchars(name) > 22 then
            name = vim.fn.strcharpart(name, 0, 19) .. "…"
          end
          local icon = ""
          if devicons_ok and raw_name ~= "" then
            local ext = vim.fn.fnamemodify(raw_name, ":e")
            local ic = devicons.get_icon(name, ext, { default = true })
            if ic and ic ~= "" then
              icon = ic .. " "
            end
          end
          local mod = info.changed == 1 and " ●" or ""

          local hl_pill, hl_cap
          if bufnr == cur_buf and not cur_win_float then
            hl_pill, hl_cap = "Md3eTabActive", "Md3eTabActiveCap"
          elseif visible_bufs[bufnr] then
            hl_pill, hl_cap = "Md3eTabVisible", "Md3eTabVisibleCap"
          else
            hl_pill, hl_cap = "Md3eTabInactive", "Md3eTabInactiveCap"
          end

          table.insert(
            parts,
            string.format(
              "%%%d@v:lua.md3e_switch_buf@%%#%s#%%#%s# %s%s%s %%#%s#%%T%%#Md3eTabFill# ",
              bufnr,
              hl_cap,
              hl_pill,
              icon,
              statusline_text(name),
              mod,
              hl_cap
            )
          )
          ::continue_tab::
        end
        table.insert(parts, "%#Md3eTabFill#%=")
        return table.concat(parts)
      end

      -- 分屏专用 MD3E 圆角面包屑 winbar（仅在 ≥ 2 个普通分屏窗口时显示）
      _G.build_md3e_winbar = function()
        local cur_win = vim.api.nvim_get_current_win()
        local render_win = tonumber(vim.g.statusline_winid) or cur_win
        local is_active = (render_win == cur_win)
        local buf = vim.api.nvim_win_get_buf(render_win)
        local raw = vim.api.nvim_buf_get_name(buf)
        local fname = raw ~= "" and vim.fn.fnamemodify(raw, ":t") or "[No Name]"
        local parent = raw ~= "" and vim.fn.fnamemodify(raw, ":h:t") or ""
        local crumb = statusline_text(parent ~= "" and (parent .. " 󰅂 " .. fname) or fname)
        local icon = ""
        local devicons_ok, devicons = pcall(require, "nvim-web-devicons")
        if devicons_ok and raw ~= "" then
          local ext = vim.fn.fnamemodify(raw, ":e")
          local ic = devicons.get_icon(fname, ext, { default = true })
          if ic and ic ~= "" then
            icon = ic .. " "
          end
        end
        if is_active then
          return string.format(
            "%%#Md3eWbFill# %%#Md3eWbActiveCap#%%#Md3eWbActiveAccent# %s%%#Md3eWbActive#%s %%#Md3eWbActiveCap#%%#Md3eWbFill#%%=",
            icon, crumb
          )
        end
        return string.format(
          "%%#Md3eWbFill# %%#Md3eWbInactiveCap#%%#Md3eWbInactive# %s%s %%#Md3eWbInactiveCap#%%#Md3eWbFill#%%=",
          icon, crumb
        )
      end

      _G.sync_md3e_winbar = function()
        local code_wins = {}
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          local cfg = vim.api.nvim_win_get_config(win)
          local b = vim.api.nvim_win_get_buf(win)
          if (cfg.relative or "") == "" and not _G.md3e_is_sidebar_buf(b) then
            table.insert(code_wins, win)
          end
        end
        local show = (#code_wins >= 2)
        local code_set = {}
        for _, w in ipairs(code_wins) do code_set[w] = true end
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          local target = (show and code_set[win]) and "%!v:lua.build_md3e_winbar()" or ""
          local ok, cur = pcall(function() return vim.wo[win].winbar end)
          if ok and cur ~= target then
            pcall(function() vim.wo[win].winbar = target end)
          end
        end
      end

      -- 真实动态底部 lualine 胶囊组件（无模拟占位文本）
      _G.md3e_ll_git = function()
        local head = vim.b.gitsigns_head or ""
        if head == "" then
          return ""
        end
        local gs = vim.b.gitsigns_status_dict or {}
        local parts = { "%#LlGitCap#%#LlGitBranch#  " .. statusline_text(head) }
        if (gs.added or 0) > 0 then
          table.insert(parts, "%#LlGitAdd# +" .. gs.added)
        end
        if (gs.changed or 0) > 0 then
          table.insert(parts, "%#LlGitChg# ~" .. gs.changed)
        end
        if (gs.removed or 0) > 0 then
          table.insert(parts, "%#LlGitDel# -" .. gs.removed)
        end
        table.insert(parts, " %#LlGitCap#")
        return table.concat(parts)
      end

      _G.md3e_ll_search_macro = function()
        local items = {}
        local rec = vim.fn.reg_recording()
        if rec ~= "" then
          table.insert(items, "%#LlLspErr# 󰑋 @" .. rec)
        end
        if vim.v.hlsearch == 1 then
          local ok, sc = pcall(vim.fn.searchcount, { recompute = 1, maxcount = 999 })
          if ok and sc and (sc.total or 0) > 0 then
            table.insert(items, string.format("%%#LlSearchPill#  %d/%d", sc.current, sc.total))
          end
        end
        if #items == 0 then
          return ""
        end
        return "%#LlSearchCap#" .. table.concat(items, " ") .. " %#LlSearchCap#"
      end

      _G.md3e_ll_lsp_diag = function()
        local e = #vim.diagnostic.get(0, { severity = vim.diagnostic.severity.ERROR })
        local w = #vim.diagnostic.get(0, { severity = vim.diagnostic.severity.WARN })
        local clients = vim.lsp.get_clients({ bufnr = 0 })
        local names = {}
        for _, c in ipairs(clients) do
          if c.name and c.name ~= "" then
            table.insert(names, statusline_text(c.name))
          end
        end
        if e == 0 and w == 0 and #names == 0 then
          return ""
        end
        local segs = {}
        if e > 0 then table.insert(segs, "%#LlLspErr# " .. e) end
        if w > 0 then table.insert(segs, "%#LlLspWarn# " .. w) end
        local left_s = table.concat(segs, " ")
        local right_s = #names > 0 and ("%#LlLspName# " .. table.concat(names, ",")) or ""
        local body
        if left_s ~= "" and right_s ~= "" then
          body = left_s .. " %#LlLspPill#│ " .. right_s
        else
          body = left_s ~= "" and left_s or right_s
        end
        return "%#LlLspCap# " .. body .. " %#LlLspCap#"
      end

      local applied_palette
      _G.apply_dms_catppuccin = function()
        local custom_palette = read_dms_palette()
        if applied_palette and (not custom_palette.base or vim.deep_equal(custom_palette, applied_palette)) then
          return
        end
        applied_palette = vim.deepcopy(custom_palette)

        require("catppuccin").setup({
          background = {
            light = "latte",
            dark = "mocha",
          },
          transparent_background = true,
          show_end_of_buffer = false,
          integrations = {
            aerial = true,
            blink_cmp = true,
            flash = true,
            gitsigns = true,
            illuminate = true,
            indent_blankline = {
              enabled = true,
            },
            lsp_trouble = true,
            lualine = true,
            markdown = true,
            mason = false,
            native_lsp = {
              enabled = true,
              virtual_text = {
                errors = { "italic" },
                hints = { "italic" },
                warnings = { "italic" },
                information = { "italic" },
              },
              underlines = {
                errors = { "underline" },
                hints = { "underline" },
                warnings = { "underline" },
                information = { "underline" },
              },
            },
            neotree = true,
            noice = true,
            notify = true,
            rainbow_delimiters = true,
            snacks = true,
            telescope = {
              enabled = true,
            },
            treesitter = true,
            treesitter_context = true,
            which_key = true,
          },
          color_overrides = {
            all = {
              base = custom_palette.base,
              mantle = custom_palette.mantle,
              crust = custom_palette.crust,
              text = custom_palette.text,
              subtext0 = custom_palette.subtext0,
              subtext1 = custom_palette.subtext1,
              surface0 = custom_palette.surface0,
              surface1 = custom_palette.surface1,
              surface2 = custom_palette.surface2,
              overlay0 = custom_palette.overlay0,
              overlay1 = custom_palette.overlay1,
              overlay2 = custom_palette.overlay2,
              blue = custom_palette.blue,
              cyan = custom_palette.cyan,
              green = custom_palette.green,
              magenta = custom_palette.magenta,
              red = custom_palette.red,
              yellow = custom_palette.yellow,
              rosewater = custom_palette.tertiary,
              flamingo = custom_palette.primary,
              pink = custom_palette.tertiary,
              mauve = custom_palette.primary,
              maroon = custom_palette.error,
              peach = custom_palette.secondary,
              teal = custom_palette.secondary,
              lavender = custom_palette.primary,
              on_primary = custom_palette.on_primary,
              on_secondary = custom_palette.on_secondary,
              on_tertiary = custom_palette.on_tertiary,
              on_surface = custom_palette.on_surface,
              primary_container = custom_palette.primary_container,
              secondary_container = custom_palette.secondary_container,
              tertiary_container = custom_palette.tertiary_container,
            },
          },
          custom_highlights = function(colors)
            local p = custom_palette
            local border = p.outline_variant or colors.overlay1
            local bg_lowest = p.crust or p.base or colors.crust
            local bg_low = p.surface0 or colors.surface0
            local bg_mid = p.surface1 or colors.surface1
            local bg_high = p.surface2 or colors.surface2
            local bg_highest = p.surface3 or colors.surface2
            local pri = p.primary or colors.mauve
            local on_pri = p.on_primary or colors.base
            local pri_c = p.primary_container or bg_high
            local on_pri_c = p.on_primary_container or pri
            local sec = p.secondary or colors.teal
            local sec_c = p.secondary_container or bg_high
            local on_sec_c = p.on_secondary_container or colors.text
            local ter = p.tertiary or colors.pink
            local err = p.error or colors.maroon

            return {
              -- 1. 深邃画布、柔和行号与呼吸感
              Normal = { fg = colors.text, bg = bg_lowest },
              LineNr = { fg = border },
              CursorLine = { bg = bg_low },
              CursorLineNr = { fg = pri, style = { "bold" } },
              WinSeparator = { fg = bg_low },
              Comment = { fg = colors.subtext0, style = { "italic" } },

              -- 清晰的 MD3E 语法层次（克制不刺眼）
              Keyword = { fg = pri, style = { "bold" } },
              Statement = { fg = pri },
              Function = { fg = sec },
              String = { fg = ter },
              Type = { fg = on_pri_c },
              Number = { fg = ter },
              Boolean = { fg = ter, style = { "bold" } },

              -- 2. 独立圆角浮窗（柔和 outline_variant 边框 + tonal 底色）
              NormalFloat = { fg = colors.text, bg = bg_mid },
              FloatBorder = { fg = border, bg = bg_lowest },
              FloatTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },

              -- 补全菜单与选区
              Pmenu = { fg = colors.text, bg = bg_low },
              PmenuSel = { fg = on_sec_c, bg = sec_c, style = { "bold" } },
              PmenuThumb = { bg = border },
              Visual = { bg = pri_c, style = { "bold" } },
              VisualNOS = { bg = pri_c, style = { "bold" } },
              MatchParen = { fg = pri, bg = bg_high, style = { "bold", "underline" } },
              Search = { fg = on_sec_c, bg = sec_c },
              IncSearch = { fg = on_pri, bg = pri, style = { "bold" } },

              -- Option A: Telescope 独立圆角三卡片（Prompt high > Results mid > Preview low + 柔和 outline_variant）
              TelescopePromptNormal = { fg = colors.text, bg = bg_high },
              TelescopePromptBorder = { fg = border, bg = bg_lowest },
              TelescopePromptTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              TelescopePromptPrefix = { fg = pri, bg = bg_high },
              TelescopePromptCounter = { fg = colors.subtext0, bg = bg_high },

              TelescopeResultsNormal = { fg = colors.text, bg = bg_mid },
              TelescopeResultsBorder = { fg = border, bg = bg_lowest },
              TelescopeResultsTitle = { fg = colors.subtext0, bg = bg_lowest, style = { "bold" } },
              TelescopeSelection = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              TelescopeSelectionCaret = { fg = pri, bg = pri_c },
              TelescopeMatching = { fg = pri, style = { "bold" } },

              TelescopePreviewNormal = { fg = colors.text, bg = bg_low },
              TelescopePreviewBorder = { fg = border, bg = bg_lowest },
              TelescopePreviewTitle = { fg = ter, bg = bg_lowest, style = { "bold" } },

              -- Snacks / WhichKey / Noice 同步柔和圆角风格
              SnacksPickerNormal = { fg = colors.text, bg = bg_mid },
              SnacksPickerBorder = { fg = border, bg = bg_lowest },
              SnacksPickerTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              WhichKeyFloat = { bg = bg_mid },
              WhichKeyBorder = { fg = border, bg = bg_lowest },
              NoiceCmdlinePopup = { fg = colors.text, bg = bg_high },
              NoiceCmdlinePopupBorder = { fg = border, bg = bg_lowest },
              NoiceCmdlineIcon = { fg = pri },
              IblIndent = { fg = bg_highest },
              IblScope = { fg = border },
              UnexpectedDelimiters = { fg = err },

              -- v6: 统一去除浮窗四角矩形“耳朵”（边框背景对齐画布 bg_lowest）
              LspInfoBorder = { fg = border, bg = bg_lowest },
              DiagnosticFloatBorder = { fg = border, bg = bg_lowest },
              NoicePopup = { fg = colors.text, bg = bg_mid },
              NoicePopupBorder = { fg = border, bg = bg_lowest },
              NoiceCmdlinePopupTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              WhichKeyTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },

              -- v6: Snacks 通知 / 输入浮窗 & Notify 回退边框
              SnacksInputNormal = { fg = colors.text, bg = bg_high },
              SnacksInputBorder = { fg = border, bg = bg_lowest },
              SnacksInputTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              SnacksNotifierInfo = { fg = colors.text, bg = bg_mid },
              SnacksNotifierWarn = { fg = colors.text, bg = bg_mid },
              SnacksNotifierError = { fg = colors.text, bg = bg_mid },
              SnacksNotifierDebug = { fg = colors.subtext0, bg = bg_mid },
              SnacksNotifierTrace = { fg = colors.subtext0, bg = bg_mid },
              SnacksNotifierBorderInfo = { fg = pri, bg = bg_mid },
              SnacksNotifierBorderWarn = { fg = ter, bg = bg_mid },
              SnacksNotifierBorderError = { fg = err, bg = bg_mid },
              SnacksNotifierBorderDebug = { fg = border, bg = bg_mid },
              SnacksNotifierBorderTrace = { fg = border, bg = bg_mid },
              SnacksNotifierTitleInfo = { fg = pri, bg = bg_lowest, style = { "bold" } },
              SnacksNotifierTitleWarn = { fg = ter, bg = bg_lowest, style = { "bold" } },
              SnacksNotifierTitleError = { fg = err, bg = bg_lowest, style = { "bold" } },
              NotifyINFOBorder = { fg = border, bg = bg_lowest },
              NotifyWARNBorder = { fg = ter, bg = bg_lowest },
              NotifyERRORBorder = { fg = err, bg = bg_lowest },
              NotifyDEBUGBorder = { fg = border, bg = bg_lowest },
              NotifyTRACEBorder = { fg = border, bg = bg_lowest },

              -- v6: mini.starter 启动页 MD3E 色阶
              MiniStarterHeader = { fg = pri, style = { "bold" } },
              MiniStarterSection = { fg = ter, style = { "bold" } },
              MiniStarterItem = { fg = colors.text },
              MiniStarterItemPrefix = { fg = pri, style = { "bold" } },
              MiniStarterItemBullet = { fg = border },
              MiniStarterCurrent = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              MiniStarterQuery = { fg = pri, style = { "bold" } },
              MiniStarterFooter = { fg = colors.subtext0, style = { "italic" } },

              -- v6: blink-cmp 补全 / 文档 / 函数签名浮窗
              BlinkCmpMenu = { fg = colors.text, bg = bg_mid },
              BlinkCmpMenuBorder = { fg = border, bg = bg_lowest },
              BlinkCmpMenuSelection = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              BlinkCmpLabel = { fg = colors.text },
              BlinkCmpLabelMatch = { fg = pri, style = { "bold" } },
              BlinkCmpDoc = { fg = colors.text, bg = bg_low },
              BlinkCmpDocBorder = { fg = border, bg = bg_lowest },
              BlinkCmpSignatureHelp = { fg = colors.text, bg = bg_mid },
              BlinkCmpSignatureHelpBorder = { fg = border, bg = bg_lowest },
              BlinkCmpKindFunction = { fg = sec },
              BlinkCmpKindMethod = { fg = sec },
              BlinkCmpKindKeyword = { fg = pri },
              BlinkCmpKindField = { fg = ter },
              BlinkCmpKindVariable = { fg = colors.text },
              BlinkCmpKindSnippet = { fg = on_sec_c },
              BlinkCmpGhostText = { fg = border, style = { "italic" } },

              -- v6: 柔和诊断行内虚拟文本
              DiagnosticVirtualTextError = { fg = err, bg = bg_low, style = { "italic" } },
              DiagnosticVirtualTextWarn = { fg = ter, bg = bg_low, style = { "italic" } },
              DiagnosticVirtualTextInfo = { fg = pri, bg = bg_low, style = { "italic" } },
              DiagnosticVirtualTextHint = { fg = sec, bg = bg_low, style = { "italic" } },

              -- v6: GitSigns 与 Trouble 阶梯底色同步
              GitSignsAdd = { fg = colors.green or sec },
              GitSignsChange = { fg = ter },
              GitSignsDelete = { fg = err },
              TroubleNormal = { fg = colors.text, bg = bg_low },
              TroubleNormalNC = { fg = colors.subtext0, bg = bg_low },

              -- v8: Snacks.explorer (<leader>e) 柔和 tonal 抽屉与 MD3E 文件树色阶
              SnacksExplorerNormal = { fg = colors.text, bg = bg_low },
              SnacksPickerList = { fg = colors.text, bg = bg_low },
              SnacksPickerListCursorLine = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              SnacksPickerSelected = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              SnacksPickerInput = { fg = colors.text, bg = bg_high },
              SnacksPickerPreview = { fg = colors.text, bg = bg_lowest },
              SnacksPickerDir = { fg = pri, style = { "bold" } },
              SnacksPickerDirectory = { fg = pri, style = { "bold" } },
              SnacksPickerFile = { fg = colors.text },
              SnacksPickerPathHidden = { fg = border, style = { "italic" } },
              SnacksPickerPathIgnored = { fg = border, style = { "italic" } },
              SnacksPickerGitStatusModified = { fg = ter, style = { "bold" } },
              SnacksPickerGitStatusAdded = { fg = colors.green or sec, style = { "bold" } },
              SnacksPickerGitStatusDeleted = { fg = err, style = { "bold" } },
              SnacksPickerGitStatusUntracked = { fg = sec },
              SnacksPickerIndent = { fg = border },

              -- v8: aerial 大纲、snacks.terminal 与 quickfix / help / man 对齐
              AerialNormal = { fg = colors.text, bg = bg_low },
              AerialNormalNC = { fg = colors.subtext0, bg = bg_low },
              AerialLine = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              AerialLineNC = { fg = colors.text, bg = bg_high },
              SnacksTerminalNormal = { fg = colors.text, bg = bg_low },
              SnacksTerminalBorder = { fg = border, bg = bg_lowest },
              SnacksTerminalTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              QuickFixLine = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              qfFileName = { fg = pri },
              qfLineNr = { fg = ter },
              Directory = { fg = pri, style = { "bold" } },
              Title = { fg = pri, style = { "bold" } },

              -- 3. 顶部 MD3E 悬浮圆角胶囊标签栏（深色画布上浮出 / 胶囊）
              TabLineFill = { bg = bg_lowest },
              TabLine = { fg = colors.subtext0, bg = bg_lowest },
              TabLineSel = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              Md3eTabFill = { bg = bg_lowest },
              Md3eTabActive = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              Md3eTabActiveCap = { fg = pri_c, bg = bg_lowest },
              Md3eTabVisible = { fg = colors.text, bg = bg_high, style = { "bold" } },
              Md3eTabVisibleCap = { fg = bg_high, bg = bg_lowest },
              Md3eTabInactive = { fg = colors.subtext0, bg = bg_low },
              Md3eTabInactiveCap = { fg = bg_low, bg = bg_lowest },
            }
          end,
        })

        vim.o.background = background_for(custom_palette.base)

        vim.cmd.colorscheme(vim.o.background == "light" and "catppuccin-latte" or "catppuccin-mocha")

        -- [Smear Cursor]
        local smear_ok, smear_cursor = pcall(require, "smear-cursor")
        if smear_ok then
          smear_cursor.setup({
            cursor_color = custom_palette.primary or "#ffffff",
            normal_bg = custom_palette.base or "#000000",
            stiffness = 0.72,
            trailing_stiffness = 0.38,
            trailing_exponent = 2,
            distance_stop_animating = 0.08,
            time_interval = 17,
            delay_animation_start = 3,
            max_length = 28,
            color_levels = 16,
            smear_between_buffers = true,
            smear_between_neighbor_lines = true,
            smear_to_cmd = true,
            scroll_buffer_space = true,
            hide_target_hack = true,
            legacy_computing_symbols_support = false,
            transparent_bg_fallback_color = "#303030",
          })
        end

        -- 同步刷新 lualine MD3E tonal 胶囊配色
        local lualine_ok, lualine = pcall(require, "lualine")
        if lualine_ok and _G.build_md3e_lualine_theme then
          lualine.setup({ options = { theme = _G.build_md3e_lualine_theme(custom_palette) } })
        end

        -- 强制同步 MD3E 悬浮圆角胶囊标签栏，避免 transparent_background 透底
        local tab_canvas = custom_palette.crust or custom_palette.base or "#0d0e13"
        local tab_low = custom_palette.surface0 or "#1a1b21"
        local tab_high = custom_palette.surface2 or "#292a30"
        local tab_pri_c = custom_palette.primary_container or "#334478"
        local tab_on_pri_c = custom_palette.on_primary_container or "#dbe1ff"
        local tab_fg = custom_palette.on_surface or custom_palette.text or "#e3e1e9"
        local tab_muted = custom_palette.on_surface_variant or custom_palette.subtext0 or "#c6c5d0"
        for grp, spec in pairs({
          TabLineFill = { bg = tab_canvas },
          TabLine = { fg = tab_muted, bg = tab_canvas },
          TabLineSel = { fg = tab_on_pri_c, bg = tab_pri_c, bold = true },
          Md3eTabFill = { bg = tab_canvas },
          Md3eTabActive = { fg = tab_on_pri_c, bg = tab_pri_c, bold = true },
          Md3eTabActiveCap = { fg = tab_pri_c, bg = tab_canvas },
          Md3eTabVisible = { fg = tab_fg, bg = tab_high, bold = true },
          Md3eTabVisibleCap = { fg = tab_high, bg = tab_canvas },
          Md3eTabInactive = { fg = tab_muted, bg = tab_low },
          Md3eTabInactiveCap = { fg = tab_low, bg = tab_canvas },
        }) do
          vim.api.nvim_set_hl(0, grp, spec)
        end
        local tab_ter = custom_palette.tertiary or "#e2bbdb"
        local tab_err = custom_palette.error or "#ffb4ab"
        local tab_pri = custom_palette.primary or "#b4c5ff"
        local tab_add = custom_palette.green or "#a6e3a1"
        for grp, spec in pairs({
          Md3eWbFill = { bg = tab_canvas },
          Md3eWbActive = { fg = tab_fg, bg = tab_high, bold = true },
          Md3eWbActiveAccent = { fg = tab_pri, bg = tab_high, bold = true },
          Md3eWbActiveCap = { fg = tab_high, bg = tab_canvas },
          Md3eWbInactive = { fg = tab_muted, bg = tab_low },
          Md3eWbInactiveCap = { fg = tab_low, bg = tab_canvas },
          LlGitPill = { fg = tab_fg, bg = tab_high },
          LlGitCap = { fg = tab_high, bg = tab_canvas },
          LlGitBranch = { fg = tab_pri, bg = tab_high, bold = true },
          LlGitAdd = { fg = tab_add, bg = tab_high },
          LlGitChg = { fg = tab_ter, bg = tab_high },
          LlGitDel = { fg = tab_err, bg = tab_high },
          LlSearchPill = { fg = tab_muted, bg = tab_low },
          LlSearchCap = { fg = tab_low, bg = tab_canvas },
          LlLspPill = { fg = tab_fg, bg = tab_high },
          LlLspCap = { fg = tab_high, bg = tab_canvas },
          LlLspErr = { fg = tab_err, bg = tab_high, bold = true },
          LlLspWarn = { fg = tab_ter, bg = tab_high, bold = true },
          LlLspName = { fg = tab_pri, bg = tab_high },
        }) do
          vim.api.nvim_set_hl(0, grp, spec)
        end
        for grp, spec in pairs({
          FloatBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          WhichKeyBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          NoiceCmdlinePopupBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          BlinkCmpMenuBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          BlinkCmpDocBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          BlinkCmpSignatureHelpBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          TelescopePromptBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          TelescopeResultsBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          TelescopePreviewBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          SnacksNotifierBorderInfo = { fg = tab_pri, bg = custom_palette.surface1 or "#1e1f25" },
          SnacksNotifierBorderWarn = { fg = tab_ter, bg = custom_palette.surface1 or "#1e1f25" },
          SnacksNotifierBorderError = { fg = tab_err, bg = custom_palette.surface1 or "#1e1f25" },
          SnacksTerminalBorder = { fg = custom_palette.outline_variant or "#45464f", bg = tab_canvas },
          SnacksExplorerNormal = { fg = tab_fg, bg = tab_low },
          SnacksPickerList = { fg = tab_fg, bg = tab_low },
          SnacksPickerListCursorLine = { fg = tab_on_pri_c, bg = tab_pri_c, bold = true },
          WinSeparator = { fg = tab_low, bg = tab_canvas },
        }) do
          vim.api.nvim_set_hl(0, grp, spec)
        end
        pcall(_G.sync_md3e_winbar)
        vim.o.showtabline = 2
        vim.o.tabline = "%!v:lua.build_md3e_tabline()"
      end

      _G.apply_dms_catppuccin()
    '';

    extraConfigLuaPost = ''
      local dms_theme_group = vim.api.nvim_create_augroup("dot_dms_theme", { clear = true })
      -- Matugen 在编辑器外部写文件，BufWritePost 单独使用收不到这类更新。
      vim.api.nvim_create_autocmd("FocusGained", {
        group = dms_theme_group,
        callback = function() _G.apply_dms_catppuccin() end,
      })
      vim.api.nvim_create_autocmd("BufWritePost", {
        group = dms_theme_group,
        pattern = vim.fn.expand("~/.cache/nvim_colors.lua"),
        callback = function() _G.apply_dms_catppuccin() end,
      })
      vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter", "WinNew", "WinClosed", "TabEnter" }, {
        group = dms_theme_group,
        callback = function()
          vim.schedule(function()
            if _G.sync_md3e_winbar then _G.sync_md3e_winbar() end
          end)
        end,
      })
    '';
  };
}
