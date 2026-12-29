# ---
# Module: NixVim - Formatting and Linting
# Description: Conform.nvim for formatting and nvim-lint for static analysis
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  web = {
    __unkeyed-1 = "prettierd";
    __unkeyed-2 = "prettier";
    stop_after_first = true;
  };
in
{
  # bashls 接管前可能已经保存过，清除独立 ShellCheck 留下的旧诊断。
  programs.nixvim.autoCmd = [
    {
      event = "LspAttach";
      callback.__raw = ''
        function(ev)
          local client = vim.lsp.get_client_by_id(ev.data.client_id)
          if client and client.name == "bashls" then
            vim.diagnostic.reset(require("lint").get_namespace("shellcheck"), ev.buf)
          end
        end
      '';
    }
  ];

  programs.nixvim.plugins = {
    conform-nvim = {
      enable = true;
      autoInstall.enable = true;
      settings = {
        format_on_save.__raw = ''
          function(bufnr)
            if not vim.b[bufnr].autoformat or vim.bo[bufnr].buftype ~= "" then
              return
            end
            return { timeout_ms = 1500, lsp_format = "never" }
          end
        '';
        formatters_by_ft = {
          lua = [ "stylua" ];
          nix = [ "nixfmt" ];
          python = [ "ruff_format" ];
          sh = [ "shfmt" ];
          bash = [ "shfmt" ];
          zsh = [ "shfmt" ];
          fish = [ "fish_indent" ];
          javascript = web;
          javascriptreact = web;
          typescript = web;
          typescriptreact = web;
          vue = web;
          css = web;
          html = web;
          json = web;
          jsonc = web;
          yaml = web;
          markdown = web;
          typst = [ "typstyle" ];
          toml = [ "taplo" ];
          cmake = [ "cmake_format" ];
        };
        notify_on_error = true;
        notify_no_formatters = false;
      };
    };

    lint = {
      enable = true;
      autoInstall = {
        enable = true;
        # 锁定的 nixpkgs 中 Hadolint 的 Haskell 依赖无法构建，暂用同版本的官方静态二进制。
        overrides.hadolint = pkgs.runCommand "hadolint-2.15.1" { meta.mainProgram = "hadolint"; } ''
          install -Dm755 ${pkgs.fetchurl {
            url = "https://github.com/hadolint/hadolint/releases/download/v2.15.1/hadolint-linux-x86_64";
            sha256 = "01y5r2bzd076yrhpjxqy3aa56563mmqz2slsa5bakv7f9swps667";
          }} "$out/bin/hadolint"
        '';
      };
      autoCmd.callback.__raw = ''
        function(ev)
          if #vim.lsp.get_clients({ bufnr = ev.buf, name = "bashls" }) == 0 then
            vim.api.nvim_buf_call(ev.buf, function() require("lint").try_lint() end)
          end
        end
      '';
      lintersByFt = {
        markdown = [ "markdownlint" ];
        sh = [ "shellcheck" ];
        bash = [ "shellcheck" ];
        zsh = [ "shellcheck" ];
        dockerfile = [ "hadolint" ];
      };
    };
  };
}
