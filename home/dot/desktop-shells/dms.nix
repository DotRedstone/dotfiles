# ---
# Module: DMS 2 Shell
# Description: 声明 DMS 用户服务、运行依赖及首次启动布局
# Scope: Home Manager
# ---

{ pkgs, lib, config, ... }:
let
  homeDir = config.home.homeDirectory;
  dms = import ./dms-package.nix { inherit pkgs lib; };

  dmsPrepareCommunityTemplates = pkgs.writeShellScript "dms-prepare-community-templates" ''
    set -eu
    mkdir -p "${homeDir}/.cache/dms/templates"
    if [ -f "${homeDir}/.local/state/noctalia/community-templates/yazi/yazi.toml" ]; then
      ${pkgs.python3}/bin/python3 ${../yazi/monetcraft.py} \
        "${homeDir}/.local/state/noctalia/community-templates/yazi/yazi.toml" \
        > "${homeDir}/.cache/dms/templates/yazi.toml.tmp"
      mv "${homeDir}/.cache/dms/templates/yazi.toml.tmp" "${homeDir}/.cache/dms/templates/yazi.toml"
    fi
    # 仅为新桌面提供初始布局，保留已有的个人布局和插件试用入口。
    layout="${homeDir}/.config/dms/config.d/90-warden-md3.json"
    if [ ! -e "$layout" ] && [ ! -L "$layout" ] && [ ! -e "${homeDir}/.config/dms/settings.json" ]; then
      ${pkgs.coreutils}/bin/install -Dm600 ${./warden/layout.json} "$layout"
    fi
    mkdir -p "${homeDir}/.config/niri/dms"
    touch "${homeDir}/.config/niri/dms/wpblur.kdl" "${homeDir}/.config/niri/dms/windowrules.kdl"
    if [ ! -s "${homeDir}/.config/niri/dms/binds.kdl" ] || ! ${pkgs.gnugrep}/bin/grep -q 'spawn "dms"' "${homeDir}/.config/niri/dms/binds.kdl" 2>/dev/null; then
      cat > "${homeDir}/.config/niri/dms/binds.kdl" << 'EOF'
${lib.removeSuffix "\n" (builtins.readFile ./dms-binds.kdl)}
EOF
    fi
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

  dmsLauncher = pkgs.writeShellScript "dms-launcher" ''
    # 从 systemd credential 读入 DeepSeek API key，仅注入给 dms 外壳及其插件，
    # 不再依赖 environment.d 把密钥广播给整个会话。
    export DEEPSEEK_API_KEY="$(cat "$CREDENTIALS_DIRECTORY/deepseek_api_key" 2>/dev/null || true)"
    exec ${dms.dms-shell}/bin/dms run --session
  '';
in
{
  # 编辑器主题与桌面共用锁定模板，构建时不读取用户 profile。
  _module.args.wardenDmsTemplates = dms.templates;

  # [Packages]
  fonts.fontconfig.enable = true;
  home.packages = [
    dms.dms-shell
    pkgs.quickshell
    pkgs.udiskie
    pkgs.evtest
    pkgs.material-symbols
    pkgs.lxgw-wenkai-screen
    pkgs.libqalculate
  ];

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
