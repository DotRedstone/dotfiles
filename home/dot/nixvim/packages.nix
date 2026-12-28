# ---
# Module: NixVim - Packages
# Description: External Home Manager packages for editor tooling (formatters, linters)
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  # 命令名是 cmake-format，Python wheel 的发行名是 cmakelang。
  cmakeFormat = pkgs.cmake-format.overridePythonAttrs { pname = "cmakelang"; };
in
{
  # Conform 自动安装和语言服务器的构建测试都需要使用同一个包。
  programs.nixvim.plugins.conform-nvim.autoInstall.overrides.cmake_format = cmakeFormat;
  programs.nixvim.plugins.lsp.servers.cmake.package = pkgs.cmake-language-server.override {
    cmake-format = cmakeFormat;
  };

  home.packages = with pkgs; [
    tree-sitter

    # Formatters and linters used by conform.nvim / nvim-lint.
    alejandra
    nixfmt
    prettierd
    prettier
    stylua
    shfmt
    shellcheck
    markdownlint-cli
    taplo
    black
    isort
    cmakeFormat
    typst
    typstyle
    tinymist
  ];
}
