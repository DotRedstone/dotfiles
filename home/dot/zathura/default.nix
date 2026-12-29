# ---
# Module: Zathura
# Description: Highly customizable document viewer with Vim-like bindings
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  # 核心与 PDF 插件共享当前渲染目标的保护区接口，不改变其他格式的插件。
  core = pkgs.zathuraPkgs.zathura_core.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./recolor.patch ];
  });
  pdf = (pkgs.zathuraPkgs.zathura_pdf_mupdf.override {
    zathura_core = core;
  }).overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./mupdf.patch ];
    postPatch = (old.postPatch or "") + ''
      cp ${./charts.h} zathura-pdf-mupdf/charts.h
    '';
  });
in
{
  programs.zathura = {
    enable = true;
    package = pkgs.zathura.override {
      zathura_core = core;
      zathura_pdf_mupdf = pdf;
    };
    options = {
      font = "Maple Mono NF 11";
      guioptions = "none"; # Clean look, no scrollbars
      recolor = true;
      recolor-keephue = true;
      # 保留嵌入图片与识别出的图表区域。
      recolor-reverse-video = true;
      selection-clipboard = "clipboard";
      statusbar-h-padding = 10;
      statusbar-v-padding = 10;
    };
    extraConfig = ''
      include warden-theme
    '';
  };
}
