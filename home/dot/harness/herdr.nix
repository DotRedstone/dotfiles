# ---
# Module: Herdr Runtime & Desktop
# Description: Agent-native terminal multiplexer runtime and desktop GUI frontend
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.packages = [
    pkgs.herdr-core
    pkgs.herdr-desktop
  ];

  # 将自定义 Agent（如 CCode）注册到 herdr-app 的新建菜单与程序识别表
  xdg.configFile."herdr-app/programs.json".text = builtins.toJSON {
    programs = {
      ccode = {
        name = "CCode";
        icon = "icons/agent.svg";
        tint = true;
        tile = "#1c1d21";
        color = "#ffffff";
        run = [ "ccode" ];
      };
    };
  };
}
