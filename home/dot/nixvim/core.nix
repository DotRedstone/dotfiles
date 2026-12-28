# ---
# Module: NixVim - Core
# Description: Neovim enablement, aliases, and global variables
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  # Neovim 0.13 将 vim.F.if_nil 标为弃用。四个插件完成迁移后可移除此覆盖。
  pluginOverlay = _: prev: {
    vimPlugins = prev.vimPlugins.extend (_: plugins:
      pkgs.lib.genAttrs [
        "bufferline-nvim"
        "luasnip"
        "nvim-web-devicons"
        "plenary-nvim"
      ] (name: plugins.${name}.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          find lua -type f -name '*.lua' -exec sed -i 's/\bvim\.F\.if_nil\b/vim.nonnil/g' {} +
        '';
      }))
    );
  };
in
{
  programs.nixvim = {
    enable = true;
    nixpkgs.pkgs = pkgs;
    nixpkgs.overlays = [ pluginOverlay ];

    defaultEditor = true;
    viAlias = true;
    vimAlias = true;

    withPython3 = true;
    withRuby = false;
    withNodeJs = true;

    extraPackages = with pkgs; [
      gcc
      gnumake
      unzip
      ripgrep
      fd
      git
      curl
      nodejs
    ];

    globals = {
      mapleader = " ";
      maplocalleader = " ";
      loaded_netrw = 1;
      loaded_netrwPlugin = 1;
      markdown_recommended_style = 0;
    };
  };

  xdg.desktopEntries.nvim = {
    name = "Neovim";
    genericName = "文本编辑器";
    comment = "编辑文本文件";
    exec = "nvim %F";
    icon = "nvim";
    terminal = true;
    categories = [ "Utility" "TextEditor" "Development" ];
    mimeType = [ "text/plain" ];
  };
}
