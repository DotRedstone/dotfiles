# ---
# Module: NixVim - UI Plugins
# Description: Visual interface enhancements (MD3E Pill Lualine, Tabline, Split Winbar, Noice)
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.plugins = {
    lualine = {
      enable = true;
      settings = {
        options = {
          theme.__raw = ''
            (function()
              local ok, p = pcall(dofile, vim.fn.expand("~/.cache/nvim_colors.lua"))
              if ok and _G.build_md3e_lualine_theme then
                return _G.build_md3e_lualine_theme(p)
              end
              return "auto"
            end)()
          '';
          globalstatus = true;
          component_separators = { left = ""; right = ""; };
          section_separators = { left = ""; right = ""; };
          disabled_filetypes.statusline = [ "dashboard" "alpha" "starter" ];
        };
        sections = {
          lualine_a = [{ __unkeyed-1 = "mode"; separator = { left = ""; right = ""; }; padding = 1; }];
          # NixVim 会省略空列表，显式传入空表以关闭 Lualine 的默认组件。
          lualine_b.__raw = "{}";
          lualine_c = [
            {
              __unkeyed-1.__raw = "function() return _G.md3e_ll_git and _G.md3e_ll_git() or \"\" end";
              padding = { left = 1; right = 1; };
            }
            {
              __unkeyed-1 = "filename";
              path = 1;
              symbols = { modified = " ●"; readonly = " "; unnamed = "[No Name]"; };
              cond.__raw = "function() return vim.bo.filetype ~= 'TelescopePrompt' end";
              padding = { left = 1; right = 0; };
            }
          ];
          lualine_x = [
            {
              __unkeyed-1.__raw = "function() return _G.md3e_ll_search_macro and _G.md3e_ll_search_macro() or \"\" end";
              padding = { left = 0; right = 1; };
            }
            {
              __unkeyed-1.__raw = "function() return _G.md3e_ll_lsp_diag and _G.md3e_ll_lsp_diag() or \"\" end";
              padding = { left = 0; right = 1; };
            }
          ];
          lualine_y.__raw = "{}";
          lualine_z = [
            {
              __unkeyed-1.__raw = ''
                function()
                  local cur = vim.fn.line(".")
                  local total = vim.fn.line("$")
                  local pct = cur == 1 and "Top" or (cur == total and "Bot" or string.format("%d%%%%", math.floor(cur * 100 / math.max(total, 1))))
                  return string.format("%s  %d:%d", pct, cur, vim.fn.col("."))
                end
              '';
              separator = { left = ""; right = ""; };
              padding = 1;
            }
          ];
        };
      };
    };

    # colorscheme.nix 统一绘制 MD3E 缓冲区标签栏。
    bufferline.enable = false;
    noice = {
      enable = true;
      settings = {
        lsp.override = {
          "vim.lsp.util.convert_input_to_markdown_lines" = true;
          "vim.lsp.util.stylize_markdown" = true;
        };
        cmdline.format.cmdline = {
          pattern = "^:";
          icon = "";
          lang = "vim";
          title = "";
        };
        views.cmdline_popup = {
          border = {
            style = "rounded";
            padding = [ 0 1 ];
          };
        };
        presets = {
          bottom_search = true;
          command_palette = true;
          long_message_to_split = true;
          inc_rename = false;
          lsp_doc_border = true;
        };
      };
    };

    smear-cursor = {
      enable = true;
      # Settings are managed dynamically in colorscheme.nix to sync with DMS colors
    };

    # 通知由 Snacks 统一显示，保留 <leader>un 清除操作。
    notify.enable = false;
    dressing.enable = true;
    nui.enable = true;
    web-devicons.enable = true;
    illuminate.enable = true;
    aerial.enable = true;

    indent-blankline = {
      enable = true;
      settings = {
        indent.char = "│";
        scope = { enabled = true; show_start = false; show_end = false; };
        exclude.filetypes = [
          "help" "alpha" "dashboard" "neo-tree" "Trouble" "lazy" "mason" "notify"
        ];
      };
    };
  };
}
