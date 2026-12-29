# ---
# Module: NixVim - Git Plugins
# Description: Git integration and diff visualization tools
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  # nixpkgs 同时提供差异库和文件监视器，首次审查无需联网下载。
  programs.nixvim.extraPlugins = [ pkgs.vimPlugins.codediff-nvim ];
  programs.nixvim.extraConfigLuaPost = ''
    require("codediff").setup({
      highlights = {
        line_insert = "Md3eLineInsert", line_delete = "Md3eLineDelete",
        char_insert = "Md3eCharInsert", char_delete = "Md3eCharDelete",
        conflict_sign_accepted = "CodeDiffGutterInsert",
        conflict_sign_rejected = "CodeDiffGutterDelete",
      },
      diff = {
        gutter_signs = { insert_text = "+", delete_text = "−", highlight_numbers = true },
        filler_text = "·",
        highlight_added_deleted_files = true,
      },
      explorer = {
        width = 32,
        formatters = {
          group = function(ctx)
            local label = ({ unstaged = "改动", staged = "已暂存", conflicts = "冲突" })[ctx.name] or ctx.label
            local group = ctx.name == "conflicts" and "Md3eError" or "Md3eDiffGroup"
            return { left = { { segments = {
              { text = " ", hl = group .. "Cap" },
              { text = (ctx.expanded and "󰅀 " or "󰅂 ") .. label .. "  " .. ctx.file_count, hl = group },
              { text = "", hl = group .. "Cap" },
            } } }, right = {}, min_gap = 1 }
          end,
        },
      },
    })
  '';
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
