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
        win = { border = "rounded"; padding = [ 1 2 ]; };
        spec = [
          { __unkeyed-1 = "<leader>a"; group = "AI"; }
          { __unkeyed-1 = "<leader>b"; group = "缓冲区"; }
          { __unkeyed-1 = "<leader>c"; group = "代码"; }
          { __unkeyed-1 = "<leader>f"; group = "查找"; }
          { __unkeyed-1 = "<leader>g"; group = "Git"; }
          { __unkeyed-1 = "<leader>gh"; group = "改动块"; }
          { __unkeyed-1 = "<leader>p"; group = "项目"; }
          { __unkeyed-1 = "<leader>u"; group = "显示"; }
          { __unkeyed-1 = "<leader>x"; group = "诊断"; }
        ];
      };
    };
  };
}
