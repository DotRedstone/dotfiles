# ---
# Module: Dolphin Media Actions
# Description: 为单个本地图片或视频提供另存副本的服务菜单
# Scope: Home Manager
# ---

{ pkgs, ... }:

let
  convert = pkgs.writeShellScript "dolphin-media" ''
    exec ${pkgs.python3}/bin/python3 -I ${import ../local-action.nix pkgs.lib ./convert.py} \
      ${pkgs.ffmpeg-full.bin}/bin/ffmpeg ${pkgs.libnotify}/bin/notify-send "$@"
  '';
  menu = mime: actions: {
    executable = true;
    text = ''
      [Desktop Entry]
      Type=Service
      MimeType=${mime}
      X-KDE-Protocol=file
      X-KDE-RequiredNumberOfUrls=1
      ${actions}
    '';
  };
in
{
  xdg.dataFile = {
    "kio/servicemenus/warden-image.desktop" = menu "image/png;image/jpeg;image/webp;" ''
      Actions=webp;resize;
      X-KDE-Submenu=转换图片
      Icon=image-x-generic

      [Desktop Action webp]
      Name=另存为 WebP
      Icon=document-save-as
      Exec=${convert} webp %U

      [Desktop Action resize]
      Name=长边缩至 1920 像素（PNG）
      Icon=transform-scale
      Exec=${convert} resize %U
    '';
    "kio/servicemenus/warden-video.desktop" =
      menu "video/mp4;video/quicktime;video/x-matroska;video/webm;" ''
        Actions=mp4;

        [Desktop Action mp4]
        Name=另存为兼容 MP4
        Icon=video-x-generic
        Exec=${convert} mp4 %U
      '';
  };
}
