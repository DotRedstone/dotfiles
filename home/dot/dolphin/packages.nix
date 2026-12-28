# ---
# Module: Dolphin Packages
# Description: Wrapped Dolphin binary with Breeze 6 style, thumbnailers and modern icon integration
# Scope: Home Manager
# ---

{ pkgs, customPapirus, ... }:

let
  styleSheet = ./theme/files.qss;
  # 私有 Qt 样式插件只对 Dolphin 和文件选择器可见。
  stylePlugins = pkgs.runCommandCC "warden-files-style" {
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.qt6.qtbase ];
    dontWrapQtApps = true;
  } ''
    cp ${./theme/warden.cpp} warden.cpp
    cp ${./theme/warden.json} warden.json
    ${pkgs.qt6.qtbase}/libexec/moc warden.cpp -o warden.moc
    mkdir -p "$out/styles"
    c++ -std=c++20 -shared -fPIC warden.cpp -o "$out/styles/libwardenfiles.so" \
      $(pkg-config --cflags --libs Qt6Widgets)
  '';
  filePortal = pkgs.writeShellScript "warden-kde-file-portal" ''
    export QT_PLUGIN_PATH="${stylePlugins}:${pkgs.kdePackages.plasma-integration}/lib/qt-6/plugins:${pkgs.kdePackages.breeze}/lib/qt-6/plugins''${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
    exec ${pkgs.kdePackages.xdg-desktop-portal-kde}/libexec/xdg-desktop-portal-kde \
      -style WardenFiles -stylesheet ${styleSheet}
  '';
  # 复用标签页时，外部程序可能没有可用的 Wayland 激活令牌。
  # 只定位接收请求的 Dolphin 进程，遇到歧义时不切换窗口。
  focusDolphin = pkgs.writeShellScript "warden-focus-dolphin" ''
    set -eu -o pipefail
    id=$(niri msg -j windows | ${pkgs.jq}/bin/jq -er --argjson pid "$1" '
      [.[] | select(.pid == $pid and .app_id == "org.kde.dolphin")]
      | select(length == 1 and (.[0].is_focused | not)) | .[0].id // empty
    ') || exit 0
    exec niri msg action focus-window --id "$id"
  '';
  dolphin = pkgs.kdePackages.dolphin.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/dolphinmainwindow.cpp \
        --replace-fail '#include <QTimer>' '#include <QTimer>
      #include <QProcess>' \
        --replace-fail 'KWindowSystem::activateWindow(window()->windowHandle());' \
        'KWindowSystem::activateWindow(window()->windowHandle());
          if (KWindowSystem::isPlatformWayland() && !qEnvironmentVariableIsEmpty("NIRI_SOCKET")) {
              QTimer::singleShot(100, this, [this] {
                  if (isVisible() && !isActiveWindow() && !QApplication::activeModalWidget()) {
                      QProcess::startDetached(QStringLiteral("${focusDolphin}"),
                                              {QString::number(QCoreApplication::applicationPid())});
                  }
              });
          }'
    '';
  });
  cloudPlugins = pkgs.stdenv.mkDerivation {
    name = "warden-cloud-plugins";
    src = ./cloud;
    nativeBuildInputs = [
      pkgs.cmake
      pkgs.kdePackages.extra-cmake-modules
    ];
    buildInputs = [
      pkgs.kdePackages.kio
      pkgs.qt6.qtbase
    ];
    doInstallCheck = true;
    installCheckPhase = ''
      export HOME="$TMPDIR/test-home" XDG_RUNTIME_DIR="$TMPDIR/test-run" QT_QPA_PLATFORM=offscreen
      mkdir -m 700 "$HOME" "$XDG_RUNTIME_DIR"
      ./checkcloud "$out"
    '';
    dontWrapQtApps = true;
  };
  dolphinWrapped = pkgs.symlinkJoin {
    name = "dolphin-wrapped";
    paths = [ dolphin ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/dolphin \
        --prefix QT_PLUGIN_PATH : "${stylePlugins}:${cloudPlugins}:${pkgs.kdePackages.qtsvg}/lib/qt-6/plugins:${pkgs.kdePackages.plasma-integration}/lib/qt-6/plugins:${pkgs.kdePackages.breeze}/lib/qt-6/plugins:${pkgs.kdePackages.kdegraphics-thumbnailers}/lib/qt-6/plugins:${pkgs.kdePackages.ffmpegthumbs}/lib/qt-6/plugins:${pkgs.kdePackages.kimageformats}/lib/qt-6/plugins:${pkgs.kdePackages.kio-extras}/lib/qt-6/plugins:${pkgs.kdePackages.ark}/lib/qt-6/plugins:${pkgs.kdePackages.kio-admin}/lib/qt-6/plugins" \
        --prefix XDG_DATA_DIRS : "${customPapirus}/share:${pkgs.kdePackages.breeze-icons}/share:${pkgs.kdePackages.breeze}/share:${pkgs.kdePackages.plasma-integration}/share:${pkgs.kdePackages.kio-extras}/share:${pkgs.kdePackages.ark}/share:${pkgs.kdePackages.kio-admin}/share" \
        --set QT_STYLE_OVERRIDE Breeze \
        --set QT_QPA_PLATFORMTHEME kde \
        --add-flags "-style WardenFiles -stylesheet ${styleSheet}"

      # 文件管理器 D-Bus 激活和 systemd 守护进程也要使用同一入口。
      for unit in share/dbus-1/services/org.kde.dolphin.FileManager1.service share/systemd/user/plasma-dolphin.service; do
        unlink "$out/$unit"
        substitute "${dolphin}/$unit" "$out/$unit" \
          --replace-fail "${dolphin}/bin/dolphin" "$out/bin/dolphin"
      done
    '';
  };
in
{
  # 目录选择使用 QFileDialog。让 KDE 后端加载本机平台插件，避免回退到 Qt 通用选择器。
  xdg.configFile."systemd/user/plasma-xdg-desktop-portal-kde.service.d/warden.conf".text = ''
    [Service]
    Environment=QT_QPA_PLATFORMTHEME=kde
    Environment=QT_STYLE_OVERRIDE=Breeze
    ExecStart=
    ExecStart=${filePortal}
  '';

  home.packages = [
    dolphinWrapped
    pkgs.kdePackages.breeze
    pkgs.kdePackages.breeze-icons
    pkgs.kdePackages.plasma-integration
    pkgs.kdePackages.kdegraphics-thumbnailers
    pkgs.kdePackages.ffmpegthumbs
    pkgs.kdePackages.kimageformats
    pkgs.kdePackages.qtsvg
    pkgs.kdePackages.kio-extras
    pkgs.kdePackages.ark
    pkgs.kdePackages.kio-admin
    pkgs.kdePackages.kdialog
    pkgs.kdePackages.kded
  ];
}
