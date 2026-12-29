# ---
# Module: DMS package
# Description: 锁定 Dux Shell 和公共组件源码，分层构建 Go 程序与 Warden 界面
# Scope: Home Manager
# ---

{ pkgs, lib, enableLake ? false, enableSearch ? false }:
let
  mkQmlImportPath = qmlPkgs:
    lib.concatStringsSep ":" (map (o: "${o}/${pkgs.qt6.qtbase.qtQmlPrefix}") qmlPkgs);

  mkQtPluginPath = qtPkgs:
    lib.concatStringsSep ":" (map (o: "${o}/${pkgs.qt6.qtbase.qtPluginPrefix}") qtPkgs);

  dmsRootSrc = pkgs.fetchFromGitHub {
    owner = "duxlabs-dev";
    repo = "dux-shell";
    rev = "9f39bde26340fbe1972b58a4e35ccf66cb4bd2d9";
    hash = "sha256-w2BtCMDjDjAmAKa831CsrPE/pYC0mAQDmor419YimKM=";
  };

  dankQmlCommon = pkgs.fetchFromGitHub {
    owner = "duxlabs-dev";
    repo = "dux-qml-common";
    rev = "be3e16ca62866a749b34cfefe1aaed81cfe21e94";
    hash = "sha256-A266EMSFs169/cqH+9elzMX/6N+ycuEBXFw4qXdTD7k=";
  };

  dmsQtPackages = with pkgs.kdePackages; [
    kirigami.unwrapped
    sonnet
    qtmultimedia
    qtimageformats
    kimageformats
    pkgs.qt6.qtbase
    pkgs.qt6.qtdeclarative
    pkgs.qt6.qt5compat
    pkgs.qt6.qtsvg
    pkgs.qt6.qtwayland
    pkgs.quickshell
  ];

  dmsRuntimeBins = [
    pkgs.quickshell
    pkgs.matugen
    pkgs.cava
    pkgs.glib
    pkgs.networkmanager
    pkgs.wl-clipboard
    pkgs.brightnessctl
  ];

  dmsBase = (pkgs.buildGoModule.override { go = pkgs.go_1_27; }) {
    pname = "dms-shell";
    version = "2.0.0-git-9f39bde";
    src = "${dmsRootSrc}/core";
    vendorHash = "sha256-TZVq/BHFu6brw8MMdGDZWUiZUxtjNjKRKxR8SSV7W50=";

    postPatch = ''
      sed -i 's/^go 1\.27\.[0-9]*/go 1.27.1/' go.mod
      cp ${./warden/palette.go} internal/matugen/warden_palette.go
      patch --batch --fuzz=0 -p1 < ${./warden/palette.patch}
    '';

    subPackages = [ "cmd/dms" ];

    ldflags = [
      "-s"
      "-w"
      "-X 'main.Version=2.0.0-git-9f39bde'"
    ];

    nativeBuildInputs = [ pkgs.makeWrapper ];

    postInstall = ''
      mkdir -p $out/share/quickshell/dms
      tar -C ${dmsRootSrc}/quickshell --mode=u+w --exclude-from=${dmsRootSrc}/scripts/shell-test-excludes.txt -cf - . \
        | tar -C $out/share/quickshell/dms -xf -

      rm -f $out/share/quickshell/dms/DCommon
      tar -C ${dankQmlCommon} --mode=u+w --exclude-from=${dmsRootSrc}/scripts/shell-test-excludes.txt -cf - DCommon \
        | tar -C $out/share/quickshell/dms -xf -

      echo "2.0.0-git-9f39bde" > $out/share/quickshell/dms/VERSION

      wrapProgram $out/bin/dms \
        --add-flags "-c $out/share/quickshell/dms" \
        --run 'export DMS_ORIG_NIXPKGS_QT6_QML_IMPORT_PATH="''${NIXPKGS_QT6_QML_IMPORT_PATH:-}"' \
        --run 'export DMS_ORIG_QT_PLUGIN_PATH="''${QT_PLUGIN_PATH:-}"' \
        --prefix PATH : "${lib.makeBinPath dmsRuntimeBins}" \
        --prefix NIXPKGS_QT6_QML_IMPORT_PATH : "${mkQmlImportPath dmsQtPackages}" \
        --prefix QML2_IMPORT_PATH : "${mkQmlImportPath dmsQtPackages}" \
        --prefix QT_PLUGIN_PATH : "${mkQtPluginPath dmsQtPackages}"
    '';

    meta = {
      description = "Dux Modular Shell (DMS 2) for Wayland compositors";
      homepage = "https://duxlabs.dev";
      license = lib.licenses.mit;
      mainProgram = "dms";
      platforms = lib.platforms.linux;
    };
  };

  iconIndex = pkgs.writeShellScript "warden-icon-index" ''
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.findutils ]}
    ${builtins.readFile ./warden/icon-index.sh}
  '';

  # 全部界面改动放在第二层，调整 QML 时复用 Go 程序和未修改的上游界面。
  dms-shell = pkgs.runCommand "dms-shell-${dmsBase.version}-monetcraft" {
    inherit (dmsBase) meta;
    nativeBuildInputs = [ pkgs.patch pkgs.python3 ];
  } ''
    mkdir -p "$out/bin"
    cp -r ${dmsBase}/share "$out/"
    ui="$out/share/quickshell/dms"
    chmod -R u+w "$ui"

    apply_ui_patch() {
      patch --batch --forward --fuzz=0 --no-backup-if-mismatch -d "$ui" -p1 < "$1"
    }

    # 托盘复用通知的窗口匹配逻辑，图标补丁依赖两者。
    apply_ui_patch ${./warden/notifications.patch}
    apply_ui_patch ${./warden/tray.patch}
    apply_ui_patch ${./warden/launcher.patch}
    apply_ui_patch ${./dms-clipboard.patch}

    cp -r ${./warden/ui}/. "$ui/"
    apply_ui_patch ${./warden/common.patch}
    apply_ui_patch ${./warden/shell.patch}
    apply_ui_patch ${./warden/controls/tile.patch}
    apply_ui_patch ${./warden/controls/motion.patch}
    apply_ui_patch ${./warden/controls/focus.patch}
    python3 ${./warden/settings.py} "$ui"

    cp ${./warden/monetcraft}/*.qml "$ui/DCommon/Widgets/"
    apply_ui_patch ${./warden/monetcraft.patch}
    apply_ui_patch ${./warden/screen-lifecycle.patch}
    apply_ui_patch ${./warden/surfaces.patch}
    apply_ui_patch ${./warden/notification-icons.patch}
    apply_ui_patch ${./warden/popup-performance.patch}
    apply_ui_patch ${./warden/icon-index.patch}
    substituteInPlace "$ui/Services/IconThemeService.qml" \
      --replace-fail '@iconIndex@' '${iconIndex}'
    apply_ui_patch ${./warden/charge.patch}
    apply_ui_patch ${./warden/layout/dock.patch}
    apply_ui_patch ${./warden/layout/media.patch}
    apply_ui_patch ${./warden/layout/page.patch}
    apply_ui_patch ${./warden/lock/lock.patch}
    apply_ui_patch ${./warden/osd/level.patch}
    apply_ui_patch ${./warden/keys/search.patch}
    ${lib.optionalString enableLake ''
      cp ${./warden/wallpaper/guard.js} "$ui/Services/WardenLake.js"
      apply_ui_patch ${./warden/wallpaper/guard.patch}
    ''}

    apply_ui_patch ${./warden/notices/header.patch}
    apply_ui_patch ${./warden/launcher/app-results.patch}
    apply_ui_patch ${./warden/launcher/floating-show.patch}
    apply_ui_patch ${./warden/quick/controller.patch}
    ${lib.optionalString enableSearch ''
      apply_ui_patch ${./warden/search/file-actions.patch}
    ''}
    substitute ${./warden/quick/QuickCalc.qml} "$ui/Modals/DLauncherV2/QuickCalc.qml" \
      --replace-fail '@qalc@' '${pkgs.libqalculate}/bin/qalc'

    # DMS 已设置 Qt 插件和 QML 路径，Home Manager 也提供 Quickshell 的桌面入口。
    # 通用包装器会把独立的 share 目录加到 XDG_DATA_DIRS，使 DesktopEntries
    # 监听 /nix/store 的所有增删。只在 DMS 的搜索路径内使用原程序。
    qs=${pkgs.quickshell}/bin/.quickshell-wrapped
    test -x "$qs"
    mkdir -p "$out/libexec"
    for name in qs quickshell; do
      ln -s "$qs" "$out/libexec/$name"
    done
    substitute ${dmsBase}/bin/dms "$out/bin/dms" \
      --replace-fail "${dmsBase}/share/quickshell/dms" "$ui" \
      --replace-fail "${pkgs.quickshell}/bin" "$out/libexec"
    chmod +x "$out/bin/dms"
  '';
in
{
  inherit dms-shell;
  templates = "${dmsRootSrc}/quickshell/matugen/templates";
}
