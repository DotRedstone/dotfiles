# ---
# Module: NixVim Navigation
# Description: 提供 Flash 跳转和基于实际映射的分组提示
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.plugins = {
    flash = {
      enable = true;
      settings.modes = {
        search.enabled = false;
        char.enabled = false;
      };
    };
    which-key = {
      enable = true;
      settings = {
        delay = 220;
        preset = "modern";
        win = { border = "rounded"; padding = [ 1 2 ]; title = " 󰌌   快捷键 "; title_pos = "left"; };
        icons = { separator = " "; group = "󰉋 "; mappings = false; };
        replace.key = [
          { __raw = ''
              function(key)
                local label = require("which-key.view").format(key)
                return " " .. (label == "Bar" and "|" or label) .. " "
              end
            '';
          }
        ];
        show_help = false;
        show_keys = false;
        spec = [
          { __unkeyed-1 = "<leader>a"; group = "AI"; }
          { __unkeyed-1 = "<leader>b"; group = "缓冲区"; }
          { __unkeyed-1 = "<leader>c"; group = "代码"; }
          { __unkeyed-1 = "<leader>f"; group = "查找"; }
          { __unkeyed-1 = "<leader>g"; group = "Git"; }
          { __unkeyed-1 = "<leader>gh"; group = "改动块"; }
          { __unkeyed-1 = "<leader>p"; group = "项目"; }
          { __unkeyed-1 = "<leader>r"; group = "重命名"; }
          { __unkeyed-1 = "<leader>u"; group = "显示"; }
          { __unkeyed-1 = "<leader>x"; group = "诊断"; }
        ];
      };
    };
  };
}
