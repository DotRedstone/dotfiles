# ---
# Module: DMS 2 Shell
# Description: Package Dux Modular Shell (DMS 2) and declare default desktop user service
# Scope: Home Manager
# ---
# Notes:
# - Enabled by default via Install.WantedBy for graphical-session.target.
# - Switch between shells at runtime via `desktop-shell <dms|clavis>`.

{ pkgs, lib, config, ... }:
let
  homeDir = config.home.homeDirectory;

  wardenMd3 = pkgs.writeShellScriptBin "warden-md3" ''
    exec ${pkgs.python3}/bin/python3 ${./warden}/profile.py "$@"
  '';

  dmsPrepareBindings = pkgs.writeShellScript "dms-prepare-bindings" ''
    set -eu
    PATH="${lib.makeBinPath [ pkgs.coreutils pkgs.diffutils ]}" \
      ${pkgs.bash}/bin/bash ${./switch-binds.sh} dms "${homeDir}/.config/niri/dms" \
      ${./dms-binds.kdl} ${./clavis-binds.kdl}
  '';

  dmsTraySync = pkgs.writeShellScript "dms-tray-sync" ''
    set -u
    busctl="${pkgs.systemd}/bin/busctl"
    awk="${pkgs.gawk}/bin/awk"
    grep="${pkgs.gnugrep}/bin/grep"
    sleep="${pkgs.coreutils}/bin/sleep"
    seq="${pkgs.coreutils}/bin/seq"

    for _ in $("$seq" 1 20); do
      "$busctl" --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 && break
      "$sleep" 0.25
    done

    for name in $("$busctl" --user list --no-legend 2>/dev/null | "$awk" '{print $1}' | "$grep" -E '^org\.(kde|freedesktop|ayatana)\.StatusNotifierItem-'); do
      "$busctl" --user call org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisterStatusNotifierItem s "$name" >/dev/null 2>&1 || true
    done
  '';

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
    pkgs.cliphist
    pkgs.brightnessctl
  ];

  dmsNotificationPatch = pkgs.writeText "dms-patch-notifications.py" (builtins.readFile ./dms-patch-notifications.py);

  dms-shell = (pkgs.buildGoModule.override { go = pkgs.go_1_27; }) {
    pname = "dms-shell";
    version = "2.0.0-git-9f39bde";
    src = "${dmsRootSrc}/core";
    vendorHash = "sha256-TZVq/BHFu6brw8MMdGDZWUiZUxtjNjKRKxR8SSV7W50=";

    postPatch = ''
      sed -i 's/^go 1\.27\.[0-9]*/go 1.27.1/' go.mod
    '';

    subPackages = [ "cmd/dms" ];

    ldflags = [
      "-s"
      "-w"
      "-X 'main.Version=2.0.0-git-9f39bde'"
    ];

    nativeBuildInputs = [
      pkgs.makeWrapper
      pkgs.python3
    ];

    postInstall = ''
      mkdir -p $out/share/quickshell/dms
      tar -C ${dmsRootSrc}/quickshell --mode=u+w --exclude-from=${dmsRootSrc}/scripts/shell-test-excludes.txt -cf - . \
        | tar -C $out/share/quickshell/dms -xf -

      rm -f $out/share/quickshell/dms/DCommon
      tar -C ${dankQmlCommon} --mode=u+w --exclude-from=${dmsRootSrc}/scripts/shell-test-excludes.txt -cf - DCommon \
        | tar -C $out/share/quickshell/dms -xf -

      python3 ${dmsNotificationPatch} "$out/share/quickshell/dms"
      ${pkgs.gnupatch}/bin/patch --batch --fuzz=0 -p1 -d "$out/share/quickshell/dms" < ${./warden/expressive.patch}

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

  dmsLauncher = pkgs.writeShellScript "dms-launcher" ''
    # 从 systemd credential 读入 DeepSeek API key，仅注入给 dms 外壳及其插件，
    # 不再依赖 environment.d 把密钥广播给整个会话。
    export DEEPSEEK_API_KEY="$(cat "$CREDENTIALS_DIRECTORY/deepseek_api_key" 2>/dev/null || true)"
    exec ${dms-shell}/bin/dms run --session
  '';
in
{
  # [Packages]
  home.packages = [
    dms-shell
    wardenMd3
    pkgs.quickshell
  ];

  # 供编辑器在可写的用户扩展目录安装，DMS 直接更新扩展内的配色文件。
  xdg.dataFile."dms/dms-theme.vsix".source = "${dms-shell}/share/quickshell/dms/matugen/dms-theme.vsix";

  # [Service]
  systemd.user.services.dms = {
    Unit = {
      Description = "Dux Modular Shell (DMS 2)";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };

    Service = {
      Type = "notify";
      BusName = "org.freedesktop.Notifications";
      NotifyAccess = "main";
      Environment = [ "QS_DISABLE_CRASH_HANDLER=1" ];
      # 仅把 DeepSeek API key 以 credential 形式注入给 dms，不再全局广播。
      LoadCredential = "deepseek_api_key:${config.sops.secrets."deepseek_api_key".path}";
      ExecStartPre = [
        "${dmsPrepareBindings}"
        "-${wardenMd3}/bin/warden-md3 init"
      ];
      ExecStart = "${dmsLauncher}";
      ExecStartPost = [ "${dmsTraySync}" ];
      Restart = "on-failure";
      RestartForceExitStatus = "TEMPFAIL";
      SuccessExitStatus = "TEMPFAIL";
    };

    Install.WantedBy = [ "graphical-session.target" ];
  };
}
