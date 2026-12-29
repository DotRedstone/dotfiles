# ---
# Module: NixVim Completion
# Description: 使用 Blink 与原生片段补全，显式选择后才接受候选
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.plugins = {
    friendly-snippets.enable = true;
    blink-cmp = {
      enable = true;
      setupLspCapabilities = true;
      settings = {
        enabled.__raw = ''function() return vim.bo.buftype == "" and vim.bo.filetype ~= "bigfile" and vim.b.completion ~= false end'';
        keymap = {
          preset = "none";
          "<Tab>" = [ "select_next" "snippet_forward" "fallback" ];
          "<S-Tab>" = [ "select_prev" "snippet_backward" "fallback" ];
          "<C-n>" = [ "select_next" "show" "fallback" ];
          "<C-p>" = [ "select_prev" "fallback" ];
          "<C-e>" = [ "cancel" "fallback" ];
          "<C-y>" = [ "accept" "fallback" ];
          "<CR>" = [ "accept" "fallback" ];
        };
        completion = {
          menu = {
            auto_show = true;
            border = "rounded";
            draw = { padding = 2; gap = 2; };
          };
          list.selection = { preselect = false; auto_insert = false; };
          documentation = {
            auto_show = true;
            auto_show_delay_ms = 250;
            window.border = "rounded";
          };
          ghost_text.enabled = false;
        };
        signature = { enabled = true; window.border = "rounded"; };
        sources.default = [ "lsp" "path" "snippets" "buffer" ];
      };
    };
  };
}
