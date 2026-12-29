# ---
# Module: NixVim - Colorscheme
# Description: Catppuccin theme configuration with DMS dynamic palette integration
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  programs.nixvim = {
    extraPlugins = [ pkgs.vimPlugins.catppuccin-nvim ];

    extraConfigLuaPre = ''
      local function read_dms_palette()
        local palette_path = vim.fn.expand("~/.cache/nvim_colors.lua")
        local palette = {}
        if vim.fn.filereadable(palette_path) == 1 then
          for _, line in ipairs(vim.fn.readfile(palette_path, "", 80)) do
            local key, hex = line:match('^%s*([%w_]+)%s*=%s*"(#%x%x%x%x%x%x)"')
            if key then palette[key] = hex end
          end
        end
        if palette.base and palette.text and palette.primary then return palette end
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

      local function blend(base, color, amount)
        local function channel(i)
          local a = tonumber(base:sub(i, i + 1), 16)
          local b = tonumber(color:sub(i, i + 1), 16)
          return math.floor(a + (b - a) * amount + 0.5)
        end
        return string.format("#%02x%02x%02x", channel(2), channel(4), channel(6))
      end

      local applied_palette
      local function apply_palette()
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
            blink_cmp = true, flash = true, gitsigns = true, markdown = true,
            noice = true, snacks = true, treesitter = true, which_key = true,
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
            -- DMS 的 green 可能与 secondary 同色，保留可辨认的薄荷色增量。
            local light = background_for(bg_lowest) == "light"
            local add = blend(sec, light and "#006849" or "#53e5ad", 0.76)
            local del = light and blend(err, colors.text, 0.32) or err
            local line, word = light and 0.12 or 0.17, light and 0.27 or 0.37
            local added, deleted = blend(bg_lowest, add, line), blend(bg_lowest, err, line)

            return {
              -- 1. 编辑区
              Normal = { fg = colors.text, bg = bg_lowest },
              LineNr = { fg = border },
              CursorLine = { bg = bg_low },
              CursorLineNr = { fg = pri, style = { "bold" } },
              WinSeparator = { fg = bg_low },
              Comment = { fg = colors.subtext0, style = { "italic" } },

              -- 语法高亮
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
              Visual = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              VisualNOS = { bg = pri_c, style = { "bold" } },
              MatchParen = { fg = pri, bg = bg_high, style = { "bold", "underline" } },
              Search = { fg = on_sec_c, bg = sec_c },
              IncSearch = { fg = on_pri, bg = pri, style = { "bold" } },

              -- Snacks / WhichKey / Noice 同步柔和圆角风格
              SnacksPicker = { fg = colors.text, bg = bg_low },
              SnacksPickerNormal = { fg = colors.text, bg = bg_low },
              SnacksPickerBorder = { fg = border, bg = bg_lowest },
              SnacksPickerTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              WhichKeyNormal = { fg = colors.text, bg = bg_mid },
              WhichKey = { fg = pri_c, bg = bg_mid },
              Md3eKey = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              WhichKeyGroup = { fg = sec, style = { "bold" } },
              WhichKeyDesc = { fg = colors.text },
              WhichKeySeparator = { fg = colors.subtext0 },
              WhichKeyBorder = { fg = border, bg = bg_lowest },
              NoiceCmdlinePopup = { fg = colors.text, bg = bg_high },
              NoiceCmdlinePopupBorder = { fg = bg_high, bg = bg_lowest },
              NoiceCmdlinePopupBorderCmdline = { fg = bg_high, bg = bg_lowest },
              NoiceCmdlineIconCmdline = { fg = pri },
              NoiceCmdlineIcon = { fg = pri },
              UnexpectedDelimiters = { fg = err },

              -- 边框背景与画布一致，避免圆角外出现矩形底色。
              LspInfoBorder = { fg = border, bg = bg_lowest },
              DiagnosticFloatBorder = { fg = border, bg = bg_lowest },
              NoicePopup = { fg = colors.text, bg = bg_mid },
              NoicePopupBorder = { fg = border, bg = bg_lowest },
              NoiceCmdlinePopupTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              WhichKeyTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },

              SnacksInputNormal = { fg = colors.text, bg = bg_high },
              SnacksInputBorder = { fg = bg_high, bg = bg_lowest },
              SnacksInputIcon = { fg = ter, bg = bg_high },
              SnacksInputTitle = { fg = pri, bg = bg_high, style = { "bold" } },
              SnacksNotifierInfo = { fg = colors.text, bg = bg_mid },
              SnacksNotifierWarn = { fg = colors.text, bg = bg_mid },
              SnacksNotifierError = { fg = colors.text, bg = bg_mid },
              SnacksNotifierDebug = { fg = colors.subtext0, bg = bg_mid },
              SnacksNotifierTrace = { fg = colors.subtext0, bg = bg_mid },
              SnacksNotifierBorderInfo = { fg = pri, bg = bg_lowest },
              SnacksNotifierBorderWarn = { fg = ter, bg = bg_lowest },
              SnacksNotifierBorderError = { fg = err, bg = bg_lowest },
              SnacksNotifierBorderDebug = { fg = border, bg = bg_lowest },
              SnacksNotifierBorderTrace = { fg = border, bg = bg_lowest },
              SnacksNotifierTitleInfo = { fg = pri, bg = bg_lowest, style = { "bold" } },
              SnacksNotifierTitleWarn = { fg = ter, bg = bg_lowest, style = { "bold" } },
              SnacksNotifierTitleError = { fg = err, bg = bg_lowest, style = { "bold" } },
              SnacksDashboardNormal = { fg = colors.text, bg = bg_lowest },
              SnacksDashboardDesc = { fg = colors.text },
              SnacksDashboardDir = { fg = colors.subtext0 },
              SnacksDashboardHeader = { fg = pri, style = { "bold" } },
              SnacksDashboardKey = { fg = pri, style = { "bold" } },
              SnacksDashboardIcon = { fg = ter },
              SnacksDashboardTitle = { fg = sec },
              TreesitterContext = { bg = bg_low },
              TreesitterContextLineNumber = { fg = sec, bg = bg_low },
              MiniHipatternsTodo = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              MiniHipatternsFixme = { fg = p.on_error_container or colors.base, bg = p.error_container or err, style = { "bold" } },
              MiniHipatternsHack = { fg = on_sec_c, bg = sec_c, style = { "bold" } },
              RenderMarkdownH1Bg = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              RenderMarkdownH2Bg = { fg = on_sec_c, bg = sec_c, style = { "bold" } },
              RenderMarkdownH3Bg = { fg = ter, bg = bg_high, style = { "bold" } },
              RenderMarkdownH4Bg = { fg = pri, bg = bg_mid },
              RenderMarkdownH5Bg = { fg = sec, bg = bg_mid },
              RenderMarkdownH6Bg = { fg = ter, bg = bg_mid },
              RenderMarkdownCode = { bg = bg_low },
              RenderMarkdownCodeInline = { fg = ter, bg = bg_mid },
              SnacksIndent = { fg = bg_highest },
              SnacksIndentScope = { fg = border },

              -- blink-cmp 补全 / 文档 / 函数签名浮窗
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

              -- 柔和诊断行内虚拟文本
              DiagnosticVirtualTextError = { fg = err, bg = bg_low, style = { "italic" } },
              DiagnosticVirtualTextWarn = { fg = ter, bg = bg_low, style = { "italic" } },
              DiagnosticVirtualTextInfo = { fg = pri, bg = bg_low, style = { "italic" } },
              DiagnosticVirtualTextHint = { fg = sec, bg = bg_low, style = { "italic" } },

              -- GitSigns
              GitSignsAdd = { fg = colors.green or sec },
              GitSignsChange = { fg = ter },
              GitSignsDelete = { fg = err },

              -- CodeDiff 根据这四个源组重建差异高亮，整行保留语法前景色。
              Md3eLineInsert = { bg = added },
              Md3eLineDelete = { bg = deleted },
              Md3eCharInsert = { bg = blend(bg_lowest, add, word), fg = colors.text, style = { "bold" } },
              Md3eCharDelete = { bg = blend(bg_lowest, err, word), fg = colors.text, style = { "bold" } },
              Md3eDiffOld = { fg = del, bg = deleted, style = { "bold" } },
              Md3eDiffNew = { fg = add, bg = added, style = { "bold" } },
              Md3eDiffOldCap = { fg = deleted, bg = bg_lowest },
              Md3eDiffNewCap = { fg = added, bg = bg_lowest },
              CodeDiffGutterInsert = { fg = add, style = { "bold" } },
              CodeDiffGutterDelete = { fg = del, style = { "bold" } },
              CodeDiffGutterInsertNumber = { fg = add },
              CodeDiffGutterDeleteNumber = { fg = del },
              CodeDiffFiller = { fg = border, bg = bg_low },
              Md3eDiffPanel = { fg = colors.text, bg = bg_low },
              Md3eDiffGroup = { fg = on_sec_c, bg = sec_c, style = { "bold" } },
              Md3eDiffGroupCap = { fg = sec_c, bg = bg_low },
              CodeDiffExplorerSelected = { fg = on_pri_c, bg = blend(bg_low, pri_c, 0.70) },
              CodeDiffHistoryTitle = { fg = pri, style = { "bold" } },
              CodeDiffStatusAdded = { fg = add },
              CodeDiffStatusUntracked = { fg = add },
              CodeDiffStatusModified = { fg = ter },
              CodeDiffStatusDeleted = { fg = del },
              CodeDiffStatusRenamed = { fg = pri },

              -- Snacks.explorer (<leader>e) 柔和 tonal 抽屉与 MD3E 文件树色阶
              SnacksExplorerNormal = { fg = colors.text, bg = bg_low },
              SnacksPickerList = { fg = colors.text, bg = bg_low },
              SnacksPickerListCursorLine = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              SnacksPickerSelected = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              SnacksPickerInput = { fg = colors.text, bg = bg_high },
              SnacksPickerPreview = { fg = colors.text, bg = bg_mid },
              Md3eInputCap = { fg = bg_high, bg = bg_lowest },
              SnacksPickerInputBorder = { fg = border, bg = bg_lowest },
              SnacksPickerPrompt = { fg = pri, bg = bg_high, style = { "bold" } },
              SnacksPickerTotals = { fg = colors.subtext0, bg = bg_high },
              SnacksPickerListTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              SnacksPickerPreviewTitle = { fg = sec, bg = bg_lowest, style = { "bold" } },
              SnacksPickerToggleHidden = { fg = ter, bg = bg_lowest },
              SnacksPickerMatch = { fg = pri, style = { "bold", "underline" } },
              Md3eListCap = { fg = pri_c, bg = bg_low },
              Md3eMenuCap = { fg = pri_c, bg = bg_mid },
              SnacksPickerDir = { fg = pri, style = { "bold" } },
              SnacksPickerDirectory = { fg = pri, style = { "bold" } },
              SnacksPickerFile = { fg = colors.text },
              SnacksPickerPathHidden = { fg = colors.subtext0, style = { "italic" } },
              SnacksPickerPathIgnored = { fg = border, style = { "italic" } },
              SnacksPickerGitStatusModified = { fg = ter, style = { "bold" } },
              SnacksPickerGitStatusAdded = { fg = colors.green or sec, style = { "bold" } },
              SnacksPickerGitStatusDeleted = { fg = err, style = { "bold" } },
              SnacksPickerGitStatusUntracked = { fg = sec },
              SnacksPickerIndent = { fg = border },

              -- 终端与辅助窗口
              SnacksTerminalNormal = { fg = colors.text, bg = bg_low },
              SnacksTerminalBorder = { fg = border, bg = bg_lowest },
              SnacksTerminalTitle = { fg = pri, bg = bg_lowest, style = { "bold" } },
              QuickFixLine = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              qfFileName = { fg = pri },
              qfLineNr = { fg = ter },
              Directory = { fg = pri, style = { "bold" } },
              Title = { fg = pri, style = { "bold" } },

            }
          end,
        })

        vim.o.background = background_for(custom_palette.base)

        vim.cmd.colorscheme(vim.o.background == "light" and "catppuccin-latte" or "catppuccin-mocha")

        -- 标签栏与状态栏共用同一组色阶，切换配色时一并刷新。
        local p = custom_palette
        local canvas = p.crust or p.base or "#0d0e13"
        local base = p.surface0 or "#1a1b21"
        local high = p.surface2 or "#292a30"
        local text = p.text or "#e3e1e9"
        local muted = p.subtext0 or "#c6c5d0"
        local function pill(name, bg, fg, bold)
          vim.api.nvim_set_hl(0, name, { bg = bg, fg = fg, bold = bold })
          vim.api.nvim_set_hl(0, name .. "Cap", { bg = canvas, fg = bg })
        end
        pill("Md3eTabActive", p.primary_container or "#334478", p.on_primary_container or text, true)
        pill("Md3eTabVisible", high, text, true)
        pill("Md3eTabInactive", base, muted)
        pill("Md3eInsert", p.secondary_container or high, p.on_secondary_container or text, true)
        pill("Md3eVisual", p.tertiary_container or high, p.on_tertiary_container or text, true)
        pill("Md3eError", p.error_container or high, p.on_error_container or text, true)
        -- 启动页用上半块绘制两行像素。配色变化时原地更新前景和背景。
        local function tint(color, amount)
          return blend(canvas, color, amount)
        end
        local primary, accent = p.primary or text, p.tertiary or text
        local lake = { [0] = canvas, tint(primary, 0.13), tint(primary, 0.23), tint(primary, 0.35),
          tint(primary, 0.48), tint(accent, 0.56), tint(accent, 0.71), primary, accent, text }
        for top, fg in pairs(lake) do
          for bottom, bg in pairs(lake) do
            vim.api.nvim_set_hl(0, "Md3eLake" .. top .. bottom, { fg = fg, bg = bg })
          end
        end
        local fill = { bg = canvas, fg = muted }
        for _, group in ipairs({ "TabLineFill", "Md3eTabFill", "StatusLine", "StatusLineNC", "WinBar", "WinBarNC" }) do
          vim.api.nvim_set_hl(0, group, fill)
        end
      end

      apply_palette()
      local group = vim.api.nvim_create_augroup("dot_dms_theme", { clear = true })
      -- 允许调色板切换触发 ColorScheme，供 CodeDiff 等插件重建派生高亮。
      vim.api.nvim_create_autocmd("FocusGained", { group = group, nested = true, callback = apply_palette })
      vim.api.nvim_create_autocmd("BufWritePost", {
        group = group,
        nested = true,
        pattern = vim.fn.expand("~/.cache/nvim_colors.lua"),
        callback = apply_palette,
      })
    '';
  };
}
