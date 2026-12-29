# ---
# Module: NixVim - Treesitter
# Description: Incremental parsing and syntax highlighting with Treesitter
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.plugins = {
    treesitter = {
      enable = true;
      nixGrammars = true;
      settings = {
        highlight.enable = true;
        indent.enable = true;
        ensure_installed = [
          "bash" "c" "cmake" "cpp" "css" "dockerfile" "gitcommit" "gitignore"
          "html" "java" "javascript" "json" "jsonc" "lua" "markdown"
          "markdown_inline" "nix" "python" "query" "regex" "rust" "sql"
          "toml" "tsx" "typescript" "vim" "vimdoc" "vue" "yaml"
        ];
      };
    };
    ts-autotag.enable = true;
    treesitter-context = {
      enable = true;
      settings = {
        max_lines = 2;
        multiline_threshold = 2;
        min_window_height = 16;
        on_attach.__raw = ''
          function(buf)
            return vim.bo[buf].buftype == "" and vim.bo[buf].filetype ~= "bigfile"
          end
        '';
      };
    };
    render-markdown = {
      enable = true;
      settings = {
        heading = { width = "block"; left_pad = 1; right_pad = 2; sign = false; };
        code = { width = "block"; left_pad = 1; right_pad = 2; border = "thin"; };
      };
    };
  };
}
