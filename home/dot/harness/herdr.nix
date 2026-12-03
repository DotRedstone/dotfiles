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

  # 让请求 Maple Mono NF 的终端（如 herdr-app）中文缺字时优先回退到系统 FZYJHK B
  xdg.configFile."fontconfig/conf.d/60-maple-mono-cjk.conf".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
    <fontconfig>
      <match target="pattern">
        <test qual="any" name="family">
          <string>Maple Mono NF</string>
        </test>
        <edit name="family" mode="append" binding="strong">
          <string>FZYJHK B</string>
        </edit>
      </match>
    </fontconfig>
  '';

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
