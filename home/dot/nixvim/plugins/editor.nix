# ---
# Module: NixVim Editor
# Description: 统一文件树、选择器、启动页和编辑辅助
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.plugins = {
    snacks = {
      enable = true;
      settings = {
        bigfile = {
          enabled = true;
          notify = false;
          size = 1048576;
          setup.__raw = ''
            function(ctx)
              vim.b[ctx.buf].completion = false
              vim.bo[ctx.buf].syntax = ""
              vim.wo.foldmethod = "manual"
              vim.wo.wrap = false
            end
          '';
        };
        dashboard = {
          enabled = true;
          width = 48;
          sections = [
            { text = [{ __unkeyed-1 = "󰕷   N E O V I M"; hl = "Title"; }]; align = "center"; padding = 1; }
            { section = "keys"; gap = 0; padding = 1; }
            { section = "recent_files"; title = "最近文件"; limit = 5; }
          ];
          preset.keys = [
            { key = "f"; icon = " "; desc = "查找文件"; action = "<leader>ff"; }
            { key = "g"; icon = " "; desc = "搜索文本"; action = "<leader>fg"; }
            { key = "e"; icon = "󰙅 "; desc = "浏览目录"; action = "<leader>e"; }
            { key = "r"; icon = "󰋚 "; desc = "恢复项目"; action = "<leader>pr"; }
            { key = "n"; icon = " "; desc = "新建文件"; action = ":ene | startinsert"; }
            { key = "?"; icon = "󰌌 "; desc = "快捷键"; action = "<leader>?"; }
            { key = "q"; icon = "󰗼 "; desc = "退出"; action = ":q"; }
          ];
        };
        explorer = { enabled = true; replace_netrw = true; };
        input.enabled = true;
        lazygit.enabled = true;
        picker = {
          enabled = true;
          layout.preset = "default";
          sources.files.hidden = true;
          sources.grep.hidden = true;
          sources.explorer.hidden = true;
        };
        notifier = { enabled = true; timeout = 2500; style = "fancy"; };
        styles = {
          notification.border = [ "" "" "" "" "" "" "" "▎" ];
          terminal.border = "rounded";
        };
        indent.enabled = true;
        words.enabled = true;
        zen.enabled = true;
      };
    };
    mini = {
      enable = true;
      modules = { ai = { }; pairs = { }; };
    };
    nvim-surround.enable = true;
    persistence.enable = true;
  };
}
