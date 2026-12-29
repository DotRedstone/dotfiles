# ---
# Module: NixVim - Git Plugins
# Description: Git integration and diff visualization tools
# Scope: Home Manager
# ---

{ ... }: {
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
