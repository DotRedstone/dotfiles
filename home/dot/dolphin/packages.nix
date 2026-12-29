# ---
# Module: Dolphin Packages
# Description: Wrapped Dolphin binary with Breeze 6 style, thumbnailers and modern icon integration
# Scope: Home Manager
# ---

{ config, lib, pkgs, customPapirus, ... }:

let
  prewarm = config.programs.appPrewarm;
  useStandby = prewarm.enable && prewarm.apps.dolphin.enable && prewarm.apps.dolphin.mode == "standby";
  dataDirs = "${customPapirus}/share:${pkgs.kdePackages.breeze-icons}/share:${pkgs.kdePackages.breeze}/share:${pkgs.kdePackages.plasma-integration}/share:${pkgs.kdePackages.kio-extras}/share:${pkgs.kdePackages.ark}/share:${pkgs.kdePackages.kio-admin}/share";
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
    patches = (old.patches or [ ]) ++ [ ./context-menu.patch ]
      # KDE !1650 已合入 master。升级时复核稳定版是否已过滤退格等控制字符。
      ++ lib.optional (old.version == "26.12.0") (pkgs.fetchpatch {
        name = "dolphin-type-ahead-control-characters.patch";
        url = "https://invent.kde.org/system/dolphin/-/commit/83e316fe46193f275267da3c51cb1c5b8530aea0.patch";
        hash = "sha256-6Dly5Ekf1u78b3lQ7lgwBNPiYOaMheET4G6VzDzlpL4=";
      });
    postPatch = (old.postPatch or "") + ''
      cp ${./standby.h} src/warden-standby.h
      substituteInPlace src/main.cpp \
        --replace-fail '#include "dolphinmainwindow.h"' '#include "dolphinmainwindow.h"
      #include "warden-standby.h"' \
        --replace-fail 'QApplication app(argc, argv);' \
        'const bool standby = qEnvironmentVariableIsSet("WARDEN_DOLPHIN_STANDBY_REQUEST");
          qunsetenv("WARDEN_DOLPHIN_STANDBY_REQUEST");
          QApplication app(argc, argv);' \
        --replace-fail 'DolphinMainWindow *mainWindow = new DolphinMainWindow();' \
        'DolphinMainWindow *mainWindow = new DolphinMainWindow();
          if (standby && !startedWithURLs && !WardenStandby().waitForLaunch()) {
              return 0;
          }'

      # 与 Dolphin 使用同一套 Qt 包装参数。KSycoca 按语言和 XDG 数据目录区分索引。
      cat > src/warden-prewarm.cpp <<'EOF'
      #include <QCoreApplication>
      #include <KSycoca>

      int main(int argc, char **argv)
      {
          QCoreApplication app(argc, argv);
          KSycoca::self()->ensureCacheValid();
          return KSycoca::isAvailable() ? 0 : 1;
      }
      EOF
      cat >> src/CMakeLists.txt <<'EOF'

      find_package(KF6Service REQUIRED)
      add_executable(warden-dolphin-prewarm warden-prewarm.cpp)
      target_link_libraries(warden-dolphin-prewarm PRIVATE Qt6::Core KF6::Service)
      install(TARGETS warden-dolphin-prewarm DESTINATION libexec)
      EOF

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
  # 仅无参数启动走待命接口。未就绪或会话总线无响应时继续执行原入口。
  revealStandby = pkgs.writeText "warden-dolphin-reveal.sh" ''
    if [[ $# == 0 && -n ''${NIRI_SOCKET:-} && -n ''${WAYLAND_DISPLAY:-} && -z ''${WARDEN_DOLPHIN_STANDBY_REQUEST:-} ]]; then
      revealed=false
      if ${pkgs.systemd}/bin/busctl --user --auto-start=no --timeout=150ms call \
        in.warden.DolphinStandby /Standby in.warden.DolphinStandby Reveal s \
        "''${XDG_ACTIVATION_TOKEN:-}" 2>/dev/null; then
        revealed=true
      fi
      ${pkgs.systemd}/bin/systemctl --user --no-block reload warden-dolphin-standby.service 2>/dev/null || true
      if "$revealed"; then exit 0; fi
    fi
  '';
  prepareStandby = pkgs.writeShellScript "warden-dolphin-standby" ''
    set -eu
    if [[ $(${pkgs.systemd}/bin/busctl --user --timeout=1s call org.freedesktop.DBus \
      /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s in.warden.DolphinStandby) == "b true" ]]; then
      exit 0
    fi
    niri msg action spawn -- ${pkgs.coreutils}/bin/env -u XDG_ACTIVATION_TOKEN -u DESKTOP_STARTUP_ID \
      WARDEN_DOLPHIN_STANDBY_REQUEST=1 ${dolphinWrapped}/bin/dolphin --new-window
    ${pkgs.glib.bin}/bin/gdbus wait --session --timeout=10 in.warden.DolphinStandby
  '';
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
      wrapProgram $out/libexec/warden-dolphin-prewarm \
        --prefix XDG_DATA_DIRS : "${dataDirs}"
      wrapProgram $out/bin/dolphin \
        ${lib.optionalString useStandby "--run 'source ${revealStandby}'"} \
        --prefix QT_PLUGIN_PATH : "${stylePlugins}:${cloudPlugins}:${pkgs.kdePackages.qtsvg}/lib/qt-6/plugins:${pkgs.kdePackages.plasma-integration}/lib/qt-6/plugins:${pkgs.kdePackages.breeze}/lib/qt-6/plugins:${pkgs.kdePackages.kdegraphics-thumbnailers}/lib/qt-6/plugins:${pkgs.kdePackages.ffmpegthumbs}/lib/qt-6/plugins:${pkgs.kdePackages.kimageformats}/lib/qt-6/plugins:${pkgs.kdePackages.kio-extras}/lib/qt-6/plugins:${pkgs.kdePackages.ark}/lib/qt-6/plugins:${pkgs.kdePackages.kio-admin}/lib/qt-6/plugins" \
        --prefix XDG_DATA_DIRS : "${dataDirs}" \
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
  # 窗口由 Niri 持有。停止服务只撤销尚未显示的窗口。
  programs.appPrewarm.apps.dolphin.standby = {
    description = "Prepare one hidden Dolphin window for Niri";
    timerDescription = "Delay Dolphin standby until after login";
    cache = {
      description = "Check KDE service cache for Dolphin";
      timerDescription = "Schedule Dolphin service cache check";
      start = "${dolphinWrapped}/libexec/warden-dolphin-prewarm";
    };
    start = prepareStandby;
    stop = pkgs.writeShellScript "warden-dolphin-cancel" ''
      # 正常唤出后接口已释放，只有手动停用或更新时才需要撤销待命。
      bus=(${pkgs.systemd}/bin/busctl --user --auto-start=no --timeout=1s call)
      if [[ $("''${bus[@]}" org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s in.warden.DolphinStandby) == "b true" ]]; then
        "''${bus[@]}" in.warden.DolphinStandby /Standby in.warden.DolphinStandby Cancel
      fi
    '';
  };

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
