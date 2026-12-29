# ---
# Module: NixVim - Colorscheme
# Description: 将 DMS 界面色与编辑语义色应用到 Catppuccin 和插件
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  programs.nixvim = {
    extraPlugins = [ pkgs.vimPlugins.catppuccin-nvim ];

    extraConfigLuaPre = ''
      ${builtins.readFile ./palette.lua}

      local applied_palette
      local function apply_palette()
        local custom_palette = read_dms_palette()
        if applied_palette and (not custom_palette.base or vim.deep_equal(custom_palette, applied_palette)) then
          return
        end
        applied_palette = vim.deepcopy(custom_palette)
        local ink = semantic_palette(custom_palette)
        -- 输入框和可见标签需要与编辑区分层，不能再复用 surface2。
        local raised = custom_palette.surface3 or blend(ink.canvas, ink.text, 0.12)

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
              blue = ink.info, sapphire = ink.info, sky = ink.teal, teal = ink.teal,
              green = ink.ok, red = ink.error, maroon = ink.error, yellow = ink.warn,
              pink = ink.pink, mauve = ink.hint, peach = ink.peach,
              rosewater = ink.peach, flamingo = ink.pink, lavender = ink.hint,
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
            local bg_lowest = ink.canvas
            local bg_low = p.surface0 or colors.surface0
            local bg_mid = p.surface1 or colors.surface1
            local bg_high = raised
            local pri = ink.primary
            local pri_c = p.primary_container or blend(bg_lowest, pri, 0.28)
            local on_pri_c = p.on_primary_container or ink.text
            local sec = p.secondary or colors.teal
            local sec_c = p.secondary_container or bg_high
            local on_sec_c = p.on_secondary_container or colors.text
            local ter = p.tertiary or colors.pink
            local add, err, light = ink.ok, ink.error, ink.light
            local line, word = light and 0.12 or 0.17, light and 0.27 or 0.37
            local added, deleted = blend(bg_lowest, add, line), blend(bg_lowest, err, line)

            local highlights = {
              -- 编辑区
              Normal = { fg = colors.text, bg = bg_lowest },
              NormalNC = { link = "Normal" },
              CursorLine = { bg = blend(bg_lowest, pri, 0.08) },
              CursorLineNr = { fg = pri, style = { "bold" } },
              WinSeparator = { fg = border },

              -- 独立圆角浮窗（柔和 outline_variant 边框 + tonal 底色）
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
              SnacksNotifierBorderDebug = { fg = border, bg = bg_lowest },
              SnacksNotifierBorderTrace = { fg = border, bg = bg_lowest },
              SnacksDashboardNormal = { fg = colors.text, bg = bg_lowest },
              SnacksDashboardDesc = { fg = colors.text },
              SnacksDashboardDir = { fg = colors.subtext0 },
              SnacksDashboardHeader = { fg = pri, style = { "bold" } },
              SnacksDashboardKey = { fg = pri, style = { "bold" } },
              SnacksDashboardIcon = { fg = ter },
              SnacksDashboardTitle = { fg = sec },
              TreesitterContext = { bg = bg_low },
              TreesitterContextLineNumber = { fg = sec, bg = bg_low },
              MiniHipatternsTodo = { fg = bg_lowest, bg = ink.info, bold = true },
              MiniHipatternsFixme = { fg = bg_lowest, bg = err, bold = true },
              MiniHipatternsHack = { fg = bg_lowest, bg = ink.warn, bold = true },
              RenderMarkdownH1Bg = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              RenderMarkdownH2Bg = { fg = on_sec_c, bg = sec_c, style = { "bold" } },
              RenderMarkdownH3Bg = { fg = ter, bg = bg_high, style = { "bold" } },
              RenderMarkdownH4Bg = { fg = pri, bg = bg_mid },
              RenderMarkdownH5Bg = { fg = sec, bg = bg_mid },
              RenderMarkdownH6Bg = { fg = ter, bg = bg_mid },
              RenderMarkdownCode = { bg = bg_low },
              RenderMarkdownCodeInline = { fg = ink.teal, bg = bg_mid },
              SnacksIndent = { fg = blend(bg_lowest, border, 0.50) },
              SnacksIndentScope = { fg = border },

              -- blink-cmp 补全 / 文档 / 函数签名浮窗
              BlinkCmpMenu = { fg = colors.text, bg = bg_mid },
              BlinkCmpMenuBorder = { fg = border, bg = bg_lowest },
              BlinkCmpMenuSelection = { fg = on_pri_c, bg = pri_c, style = { "bold" } },
              BlinkCmpLabel = { fg = colors.text },
              BlinkCmpLabelMatch = { fg = ink.warn, bold = true, underline = true },
              BlinkCmpDoc = { fg = colors.text, bg = bg_low },
              BlinkCmpDocBorder = { fg = border, bg = bg_lowest },
              BlinkCmpSignatureHelp = { fg = colors.text, bg = bg_mid },
              BlinkCmpSignatureHelpBorder = { fg = border, bg = bg_lowest },
              BlinkCmpGhostText = { fg = ink.subtle, italic = true },
              BlinkCmpLabelDescription = { fg = ink.muted },
              BlinkCmpLabelDetail = { fg = ink.muted },
              BlinkCmpSignatureHelpActiveParameter = { fg = ink.warn, bold = true, underline = true },

              -- 符号列和行内差异使用相同的增删改语义。
              Added = { fg = add },
              Changed = { fg = ink.warn },
              Removed = { fg = err },
              DiffAdd = { bg = added },
              DiffDelete = { fg = err, bg = deleted },
              DiffChange = { bg = blend(bg_lowest, ink.warn, line) },
              DiffText = { fg = colors.text, bg = blend(bg_lowest, ink.warn, word), bold = true },
              GitSignsAdd = { fg = add },
              GitSignsChange = { fg = ink.warn },
              GitSignsDelete = { fg = err },
              GitSignsChangedelete = { fg = ink.warn },
              GitSignsUntracked = { fg = add },
              GitSignsCurrentLineBlame = { fg = ink.muted, italic = true },

              -- CodeDiff 根据这四个源组重建差异高亮，整行保留语法前景色。
              Md3eLineInsert = { bg = added },
              Md3eLineDelete = { bg = deleted },
              Md3eCharInsert = { bg = blend(bg_lowest, add, word), fg = colors.text, style = { "bold" } },
              Md3eCharDelete = { bg = blend(bg_lowest, err, word), fg = colors.text, style = { "bold" } },
              Md3eDiffOld = { fg = err, bg = deleted, style = { "bold" } },
              Md3eDiffNew = { fg = add, bg = added, style = { "bold" } },
              Md3eDiffOldCap = { fg = deleted, bg = bg_lowest },
              Md3eDiffNewCap = { fg = added, bg = bg_lowest },
              CodeDiffGutterInsert = { fg = add, style = { "bold" } },
              CodeDiffGutterDelete = { fg = err, style = { "bold" } },
              CodeDiffGutterInsertNumber = { fg = add },
              CodeDiffGutterDeleteNumber = { fg = err },
              CodeDiffFiller = { fg = border, bg = bg_low },
              Md3eDiffPanel = { fg = colors.text, bg = bg_low },
              Md3eDiffGroup = { fg = on_sec_c, bg = sec_c, style = { "bold" } },
              Md3eDiffGroupCap = { fg = sec_c, bg = bg_low },
              CodeDiffExplorerSelected = { fg = on_pri_c, bg = blend(bg_low, pri_c, 0.70) },
              CodeDiffHistoryTitle = { fg = pri, style = { "bold" } },
              CodeDiffStatusAdded = { fg = add },
              CodeDiffStatusUntracked = { fg = add },
              CodeDiffStatusModified = { fg = ink.warn },
              CodeDiffStatusDeleted = { fg = err },
              CodeDiffStatusRenamed = { fg = ink.info },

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
              SnacksPickerMatch = { fg = ink.warn, style = { "bold", "underline" } },
              Md3eListCap = { fg = pri_c, bg = bg_low },
              Md3eMenuCap = { fg = pri_c, bg = bg_mid },
              SnacksPickerDir = { fg = pri, style = { "bold" } },
              SnacksPickerDirectory = { fg = pri, style = { "bold" } },
              SnacksPickerFile = { fg = colors.text },
              SnacksPickerPathHidden = { fg = colors.subtext0, style = { "italic" } },
              SnacksPickerPathIgnored = { fg = ink.subtle, style = { "italic" } },
              SnacksPickerGitStatusModified = { fg = ink.warn, bold = true },
              SnacksPickerGitStatusAdded = { fg = add, bold = true },
              SnacksPickerGitStatusDeleted = { fg = err, bold = true },
              SnacksPickerGitStatusUntracked = { fg = add },
              SnacksPickerGitStatusStaged = { fg = add, bold = true },
              SnacksPickerGitStatusRenamed = { fg = ink.info },
              SnacksPickerGitStatusUnmerged = { fg = err, bold = true },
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
              LspInlayHint = { fg = ink.muted, bg = bg_low, italic = true },
              LspReferenceText = { bg = blend(bg_lowest, ink.info, line) },
              LspReferenceRead = { bg = blend(bg_lowest, ink.info, line) },
              LspReferenceWrite = { bg = blend(bg_lowest, ink.info, line), underline = true, sp = ink.info },
            }

            for severity, color in pairs({ Error = err, Warn = ink.warn, Info = ink.info, Hint = ink.hint, Ok = add }) do
              local group = "Diagnostic" .. severity
              highlights[group] = { fg = color }
              highlights["DiagnosticSign" .. severity] = { link = group }
              highlights["DiagnosticFloating" .. severity] = { link = group }
              highlights["DiagnosticVirtualLines" .. severity] = { link = group }
              highlights["DiagnosticUnderline" .. severity] = { sp = color, undercurl = true }
              highlights["DiagnosticVirtualText" .. severity] = {
                fg = color, bg = blend(bg_lowest, color, light and ink.emphasis or 0.10), italic = true,
              }
            end
            for severity, color in pairs({ Error = err, Warn = ink.warn, Info = ink.info }) do
              highlights["SnacksNotifierIcon" .. severity] = { fg = color }
              highlights["SnacksNotifierBorder" .. severity] = { fg = color, bg = bg_lowest }
              highlights["SnacksNotifierTitle" .. severity] = { fg = color, bg = bg_lowest, bold = true }
            end
            -- 补全图标与插入后的代码使用相同颜色。
            for kind, target in pairs({
              Function = "Function", Method = "Function", Constructor = "Function",
              Keyword = "Keyword", Field = "Md3eField", Property = "Md3eField", Variable = "Identifier",
              Class = "Type", Interface = "Type", Module = "Type", Enum = "Type", Struct = "Type",
              TypeParameter = "Type", EnumMember = "Constant", Constant = "Constant", Value = "Constant",
              Snippet = "PreProc", Text = "String", File = "Directory", Folder = "Directory",
            }) do
              highlights["BlinkCmpKind" .. kind] = { link = target }
            end
            return vim.tbl_extend("force", highlights, editor_highlights(ink))
          end,
        })

        vim.o.background = ink.light and "light" or "dark"

        vim.cmd.colorscheme(vim.o.background == "light" and "catppuccin-latte" or "catppuccin-mocha")

        -- 标签栏与状态栏共用同一组色阶，切换配色时一并刷新。
        local p = custom_palette
        local canvas = ink.canvas
        local base = p.surface0 or blend(canvas, ink.text, 0.05)
        local text = ink.text
        local muted = ink.muted
        local function pill(name, bg, fg, bold)
          vim.api.nvim_set_hl(0, name, { bg = bg, fg = fg, bold = bold })
          vim.api.nvim_set_hl(0, name .. "Cap", { bg = canvas, fg = bg })
        end
        pill("Md3eTabActive", p.primary_container or blend(canvas, ink.primary, 0.28), p.on_primary_container or text, true)
        pill("Md3eTabVisible", raised, text, true)
        pill("Md3eTabInactive", base, muted)
        pill("Md3eInsert", p.secondary_container or raised, p.on_secondary_container or text, true)
        pill("Md3eVisual", p.tertiary_container or raised, p.on_tertiary_container or text, true)
        pill("Md3eError", blend(canvas, ink.error, ink.emphasis), ink.error, true)
        pill("Md3eWarn", blend(canvas, ink.warn, ink.emphasis), ink.warn, true)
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
