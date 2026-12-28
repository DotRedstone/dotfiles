# ---
# Module: Orca IDE Package
# Description: 从官方 GitHub Release AppImage 封装 Orca IDE 桌面端与资源入口
# Scope: Home Manager
# Notes:
# - 上游未提供官方 flake，升级时从 Release 的 latest-linux.yml 同步 version 与 sha512。
# - 通过 appimageTools.wrapType2 运行，不再依赖 ~/.local/share/agent-workspaces 下的手工软链。
# ---

{ pkgs }:
let
  pname = "orca-ide";
  version = "1.4.322";

  src = pkgs.fetchurl {
    url = "https://github.com/stablyai/orca/releases/download/v${version}/orca-linux.AppImage";
    hash = "sha512-iXdmdyDAapIEsJNnG+QD89k7ZtYnKTJWUmFeVizlf2hR0/fAobbgGzHB16O9206Ox1+ueVrh+rofZhDQkUW8hA==";
  };
  extracted = pkgs.appimageTools.extract {
    inherit pname version src;
  };
in
pkgs.appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    mkdir -p "$out/share/applications" "$out/share/icons/hicolor"
    substitute "${extracted}/orca-ide.desktop" "$out/share/applications/orca-ide.desktop" \
      --replace-fail 'Exec=AppRun' 'Exec=orca-ide'
    if [ -d "${extracted}/usr/share/icons/hicolor" ]; then
      cp -r "${extracted}/usr/share/icons/hicolor/." "$out/share/icons/hicolor/"
    else
      install -Dm444 "${extracted}/orca-ide.png" "$out/share/icons/hicolor/512x512/apps/orca-ide.png"
    fi
  '';

  meta = with pkgs.lib; {
    description = "Orca IDE for parallel agentic development";
    homepage = "https://github.com/stablyai/orca";
    platforms = [ "x86_64-linux" ];
    mainProgram = "orca-ide";
  };
}
