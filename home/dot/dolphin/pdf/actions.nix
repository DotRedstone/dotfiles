# ---
# Module: Dolphin PDF Actions
# Description: 为本地图片和 PDF 提供按文件名排序的合并菜单
# Scope: Home Manager
# ---

{ pkgs, ... }:

let
  python = pkgs.python3.withPackages (ps: [ ps.pyqt6 ]);
  merge = pkgs.writeShellScript "dolphin-pdf" ''
    export PATH="${pkgs.poppler-utils}/bin"
    export QT_PLUGIN_PATH="${pkgs.qt6.qtbase}/lib/qt-6/plugins''${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
    exec ${python}/bin/python3 -sP ${import ../local-action.nix pkgs.lib ./merge.py} "$@"
  '';
  menu = mode: mime: label: {
    name = "kio/servicemenus/warden-pdf-${mode}.desktop";
    value = {
      executable = true;
      text = ''
        [Desktop Entry]
        Type=Service
        MimeType=${mime}
        X-KDE-Protocols=file
        X-KDE-MinNumberOfUrls=2
        X-KDE-Submenu=处理文件
        Actions=combine;

        [Desktop Action combine]
        Name=${label}…
        Icon=application-pdf
        Exec=${merge} ${mode} %U
      '';
    };
  };
in
{
  xdg.dataFile = builtins.listToAttrs [
    (menu "images" "image/png;image/jpeg;" "图片生成 PDF")
    (menu "pdf" "application/pdf;" "合并 PDF")
  ];
}
