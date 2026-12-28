# ---
# Module: Antigravity Manager Package
# Description: 封装上游 Manager 的图形界面和独立命令行程序
# Scope: Home Manager
# ---

{ pkgs }:
let
  pname = "antigravity-manager";
  version = "0.0.23";

  # Manager 与 Tools 共用仓库，普通 v* 标签发布的是带反代网关的 Tools。
  src = pkgs.fetchurl {
    url = "https://github.com/lbjlaq/Antigravity-Manager/releases/download/am-v${version}/Antigravity.Manager_${version}_amd64.AppImage";
    hash = "sha256-XwA8JBQmHGikLyNtTfwVndeBWiDpkgTEpKmhKNJ1/JQ=";
  };
  extracted = pkgs.appimageTools.extract {
    inherit pname version src;
  };
in
pkgs.appimageTools.wrapType2 {
  inherit pname version src;

  extraPkgs = pkgs: [
    pkgs.libgpg-error
    pkgs.libayatana-appindicator
  ];

  extraInstallCommands = ''
    ln -s antigravity-manager "$out/bin/am-gui"
    install -Dm444 "${extracted}/Antigravity Manager.desktop" "$out/share/applications/am-gui.desktop"
    install -Dm444 "${extracted}/Antigravity Manager.png" "$out/share/icons/hicolor/256x256/apps/am-gui.png"

    # am 是独立 ELF，直接使用 Nix 的加载器，避免每次调用都启动图形程序的 FHS 环境。
    install -Dm755 "${extracted}/usr/bin/am" "$out/bin/am"
    ${pkgs.patchelf}/bin/patchelf \
      --set-interpreter "$(cat ${pkgs.stdenv.cc}/nix-support/dynamic-linker)" \
      --set-rpath "${pkgs.lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib ]}" "$out/bin/am"
  '';
}
