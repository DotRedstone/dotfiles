# ---
# Module: Dolphin Archives
# Description: 为 Ark 提供 RAR 读取后端和独立的旧编码 ZIP 解压菜单
# Scope: Home Manager
# ---

{ pkgs, ... }:

{
  # Ark 的 kerfuffle_clirar 从会话 PATH 查找 unrar。7z 仍由 cli-tools 的 p7zip 提供。
  home.packages = [ pkgs.unrar ];

  xdg.dataFile."kio/servicemenus/extract-gbk.desktop" = {
    executable = true;
    text = ''
      [Desktop Entry]
      Type=Service
      MimeType=application/zip;
      X-KDE-Protocol=file
      X-KDE-RequiredNumberOfUrls=1
      Actions=extractGbk;

      [Desktop Action extractGbk]
      Name=按 GBK 解压到新目录
      Icon=archive-extract
      Exec=${pkgs.python3}/bin/python3 -IB ${import ../local-action.nix pkgs.lib ./extract_gbk.py} ${pkgs.libnotify}/bin/notify-send %f
    '';
  };
}
