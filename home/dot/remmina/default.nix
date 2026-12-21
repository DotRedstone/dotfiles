# ---
# Module: App - Remmina
# Description: 管理 Remmina 的登录行为、动态配色及 Fcitx5 输入模块
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  paletteModule = pkgs.runCommand "remmina-gtk-palette" {
    nativeBuildInputs = [ pkgs.stdenv.cc pkgs.pkg-config ];
    buildInputs = [ pkgs.gtk3 ];
  } ''
    mkdir -p "$out/lib"
    $CC -shared -fPIC -O2 ${./theme.c} -o "$out/lib/libremmina-palette.so" $(pkg-config --cflags --libs gtk+-3.0)
  '';
in
{
  # 缺少该文件时 Remmina 会自行生成 Hidden=false 的登录自启项。
  xdg.configFile."autostart/remmina-applet.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Remmina Applet
    Exec=remmina -i
    Hidden=true
  '';

  home.packages = [
    (pkgs.symlinkJoin {
      name = "remmina-fcitx-${pkgs.remmina.version}";
      paths = [ pkgs.remmina ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        # GTK 3 的 Wayland 输入模块在连接表单切换焦点后可能重复提交组合文本。
        for tool in remmina remmina-file-wrapper; do
          wrapProgram "$out/bin/$tool" --set-default GTK_IM_MODULE fcitx \
            --prefix GTK3_MODULES : "${paletteModule}/lib/libremmina-palette.so"
        done

        # 新建、编辑等桌面动作使用绝对路径，也应经过同一入口。
        for entry in "$out"/share/applications/org.remmina.*.desktop; do
          unlink "$entry"
          substitute "${pkgs.remmina}/share/applications/''${entry##*/}" "$entry" \
            --replace-fail "${pkgs.remmina}/bin/remmina" "$out/bin/remmina"
        done
      '';
    })
  ];
}
