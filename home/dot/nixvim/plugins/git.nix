# ---
# Module: NixVim - Git Plugins
# Description: Git integration and diff visualization tools
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  # nixpkgs 同时提供差异库和文件监视器，首次审查无需联网下载。
  programs.nixvim.extraPlugins = [ pkgs.vimPlugins.codediff-nvim ];
  programs.nixvim.plugins = {
    gitsigns = {
      enable = true;
      settings = {
        signs = {
          add.text = "▎";
          change.text = "▎";
          delete.text = "";
          topdelete.text = "";
          changedelete.text = "▎";
          untracked.text = "▎";
        };
        current_line_blame = false;
        current_line_blame_opts.delay = 500;
      };
    };
  };
}
