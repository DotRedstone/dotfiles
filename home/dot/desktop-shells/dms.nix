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
  noctaliaAssets = "${config.programs.noctalia.package}/share/noctalia/assets";
  homeDir = config.home.homeDirectory;


  # Ghostty 主题文件只接受 key=value，不能带段落式元数据。
  ghosttyNoctaliaTemplate = pkgs.writeText "ghostty-noctalia.template" ''
    palette = 0={{dank16term.color0.default.hex}}
    palette = 1={{dank16term.color1.default.hex}}
    palette = 2={{dank16term.color2.default.hex}}
    palette = 3={{dank16term.color3.default.hex}}
    palette = 4={{dank16term.color4.default.hex}}
    palette = 5={{dank16term.color5.default.hex}}
    palette = 6={{dank16term.color6.default.hex}}
    palette = 7={{dank16term.color7.default.hex}}
    palette = 8={{dank16term.color8.default.hex}}
    palette = 9={{dank16term.color9.default.hex}}
    palette = 10={{dank16term.color10.default.hex}}
    palette = 11={{dank16term.color11.default.hex}}
    palette = 12={{dank16term.color12.default.hex}}
    palette = 13={{dank16term.color13.default.hex}}
    palette = 14={{dank16term.color14.default.hex}}
    palette = 15={{dank16term.color15.default.hex}}
    background = {{colors.background.default.hex}}
    foreground = {{colors.on_surface.default.hex}}
    cursor-color = {{colors.primary.default.hex}}
    cursor-text = {{colors.on_primary.default.hex}}
    selection-background = {{colors.primary_container.default.hex}}
    selection-foreground = {{colors.on_primary_container.default.hex}}
  '';

  dmsObsidianSync = pkgs.writeShellScript "dms-obsidian-sync" ''
    set -eu
    bash "${homeDir}/.local/state/noctalia/community-templates/obsidian/apply.sh" output 2>/dev/null | while IFS= read -r dst; do
      if [ -n "$dst" ]; then
        mkdir -p "$(dirname "$dst")"
        cp -f "${homeDir}/.cache/noctalia/obsidian-snippet.css" "$dst" || true
      fi
    done
  '';

  dmsPrepareCommunityTemplates = pkgs.writeShellScript "dms-prepare-community-templates" ''
    set -eu
    mkdir -p "${homeDir}/.cache/dms/templates"
    if [ -f "${homeDir}/.local/state/noctalia/community-templates/yazi/yazi.toml" ]; then
      ${pkgs.gnused}/bin/sed 's/{{{/[fold-start]/g; s/}}}/[fold-end]/g' \
        "${homeDir}/.local/state/noctalia/community-templates/yazi/yazi.toml" \
        > "${homeDir}/.cache/dms/templates/yazi.toml"
    fi
    if [ -f "${homeDir}/.local/state/noctalia/community-templates/obsidian/obsidian.css" ]; then
      ${pkgs.gnused}/bin/sed -E \
        -e 's/\| set_alpha:? /| set_alpha: /g' \
        -e 's/ \| (lighten|darken):? [0-9.]+//g' \
        -e 's/\{\{colors\.([a-z0-9_]+)\.(default|light|dark)\.rgb_csv\}\}/{{colors.\1.\2.red}}, {{colors.\1.\2.green}}, {{colors.\1.\2.blue}}/g' \
        "${homeDir}/.local/state/noctalia/community-templates/obsidian/obsidian.css" \
        > "${homeDir}/.cache/dms/templates/obsidian.css"
    fi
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

  noctaliaUserTemplates = builtins.replaceStrings
    [ "[theme.templates.user." ]
    [ "[templates." ]
    (builtins.readFile ../noctalia/config/user-templates.toml);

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
    pkgs.quickshell
  ];

  # [Matugen User Templates Bridge]
  xdg.configFile."matugen/config.toml".text = ''
    [config]

    ${noctaliaUserTemplates}

    # Noctalia Built-in & Community App Templates Bridge
    [templates.niri_noctalia]
    input_path = "${noctaliaAssets}/templates/niri/niri.kdl"
    output_path = "${homeDir}/.config/niri/noctalia.kdl"

    [templates.gtk3_noctalia]
    input_path = "${noctaliaAssets}/templates/gtk/gtk3.css"
    output_path = "${homeDir}/.config/gtk-3.0/noctalia.css"
    post_hook = "bash '${noctaliaAssets}/templates/gtk/apply.sh' {{ mode }} >/dev/null 2>&1 || true"

    [templates.gtk4_noctalia]
    input_path = "${noctaliaAssets}/templates/gtk/gtk4.css"
    output_path = "${homeDir}/.config/gtk-4.0/noctalia.css"

    [templates.qt5_noctalia]
    input_path = "${noctaliaAssets}/templates/qt/qtct.conf"
    output_path = "${homeDir}/.config/qt5ct/colors/noctalia.conf"

    [templates.qt6_noctalia]
    input_path = "${noctaliaAssets}/templates/qt/qtct.conf"
    output_path = "${homeDir}/.config/qt6ct/colors/noctalia.conf"

    [templates.ghostty_noctalia]
    input_path = "${ghosttyNoctaliaTemplate}"
    output_path = "${homeDir}/.config/ghostty/themes/Noctalia"

    [templates.kitty_noctalia]
    input_path = "${dms-shell}/share/quickshell/dms/matugen/templates/kitty.conf"
    output_path = "${homeDir}/.config/kitty/themes/noctalia.conf"
    post_hook = "pkill -USR1 kitty >/dev/null 2>&1 || true"

    [templates.btop_noctalia]
    input_path = "${noctaliaAssets}/templates/btop/btop.theme"
    output_path = "${homeDir}/.config/btop/themes/noctalia.theme"

    [templates.cava_noctalia]
    input_path = "${noctaliaAssets}/templates/cava/cava.ini"
    output_path = "${homeDir}/.config/cava/themes/noctalia"
    post_hook = "pkill -USR2 cava >/dev/null 2>&1 || true"

    [templates.telegram_noctalia]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/telegram/telegram.tdesktop-theme"
    output_path = "${homeDir}/.config/telegram-desktop/themes/noctalia.tdesktop-theme"

    [templates.obsidian_noctalia]
    input_path = "${homeDir}/.cache/dms/templates/obsidian.css"
    output_path = "${homeDir}/.cache/noctalia/obsidian-snippet.css"
    post_hook = "${dmsObsidianSync} >/dev/null 2>&1 || true"

    [templates.obs_noctalia]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/obs/matugen.obt"
    output_path = "${homeDir}/.config/obs-studio/themes/matugen.obt"

    [templates.zathura_noctalia]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/zathura/zathurarc"
    output_path = "${homeDir}/.config/zathura/noctaliarc"

    [templates.yazi_noctalia]
    input_path = "${homeDir}/.cache/dms/templates/yazi.toml"
    output_path = "${homeDir}/.config/yazi/flavors/noctalia.yazi/flavor.toml"

    [templates.zen_browser_chrome]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/zen-browser/zen-userChrome.css"
    output_path = "${homeDir}/.cache/noctalia/zen-browser/zen-userChrome.css"

    [templates.zen_browser_content]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/zen-browser/zen-userContent.css"
    output_path = "${homeDir}/.cache/noctalia/zen-browser/zen-userContent.css"
    post_hook = "bash '${homeDir}/.local/state/noctalia/community-templates/zen-browser/apply.sh' >/dev/null 2>&1 || true"
  '';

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
      ExecStartPre = "${dmsPrepareCommunityTemplates}";
      ExecStart = "${dmsLauncher}";
      ExecStartPost = [ "${dmsTraySync}" ];
      Restart = "on-failure";
      RestartForceExitStatus = "TEMPFAIL";
      SuccessExitStatus = "TEMPFAIL";
    };

    Install.WantedBy = [ "graphical-session.target" ];
  };
}
