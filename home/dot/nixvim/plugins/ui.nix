# ---
# Module: NixVim UI
# Description: 为文件图标和命令行提供界面组件
# Scope: Home Manager
# ---

{ ... }: {
  # 仅装饰可见行，不改动插件的文本和匹配位置。
  programs.nixvim.extraConfigLuaPost = ''
    do
      local api = vim.api
      local ns = api.nvim_create_namespace("md3e_selection")
      local groups = { snacks_picker_list = "Md3eListCap", ["blink-cmp-menu"] = "Md3eMenuCap" }
      api.nvim_set_decoration_provider(ns, {
        on_win = function(_, win, buf, top, bottom)
          local ft = vim.bo[buf].filetype
          -- Which-key 的格式化接口只接受纯文本，给键帽中间的标签单独上色。
          if ft == "wk" then
            for i, line in ipairs(api.nvim_buf_get_lines(buf, top, bottom, false)) do
              for first, label in line:gmatch("()( .- )") do
                api.nvim_buf_set_extmark(buf, ns, top + i - 1, first - 1, {
                  ephemeral = true, priority = 300, virt_text_pos = "overlay",
                  virt_text = { { label, "Md3eKey" } },
                })
              end
            end
            return false
          end
          local group = groups[ft]
          if not group or not vim.wo[win].cursorline then return false end
          local row = api.nvim_win_get_cursor(win)[1] - 1
          if row < top or row >= bottom then return false end
          local width = api.nvim_win_get_width(win)
          local function cap(col, char)
            api.nvim_buf_set_extmark(buf, ns, row, 0, {
              ephemeral = true, priority = 20000, virt_text_win_col = col,
              virt_text = { { char, group } }, hl_mode = "replace",
            })
          end
          cap(0, "")
          cap(width - 1, "")
          return false
        end,
      })
    end
  '';

  programs.nixvim.plugins = {
    web-devicons.enable = true;
    noice = {
      enable = true;
      settings = {
        # 命令行使用浮窗，消息、补全和 LSP 文档保留各自的原生行为。
        messages.enabled = false;
        notify.enabled = false;
        popupmenu.enabled = false;
        lsp = {
          progress.enabled = false;
          hover.enabled = false;
          signature.enabled = false;
          message.enabled = false;
        };
        presets.bottom_search = true;
        cmdline.format.cmdline = { pattern = "^:"; icon = "   "; lang = "vim"; title = ""; };
        views.cmdline_popup.border = {
          style = [ "" "" "" "" "" "" "" "" ];
          padding = [ 0 0 ];
        };
      };
    };
  };
}
