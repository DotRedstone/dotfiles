# ---
# Module: Yazi
# Description: 提供 Fish 目录联动和圆角多标签文件浏览
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  programs.yazi = {
    enable = true;
    # [Integrations]
    # Type 'y' in Fish to launch yazi and auto-cd on exit
    shellWrapperName = "y";
    enableFishIntegration = true;
    initLua = ./tabs.lua;

    # [Configuration]
    settings = {
      mgr = {
        show_hidden = true;
        sort_by = "natural";
        sort_sensitive = false;
        sort_dir_first = true;
        linemode = "size";
      };
      
      preview = {
        max_width = 1000;
        max_height = 1000;
        cache_dir = "~/.cache/yazi";
      };
    };

    # [Keybindings]
    # Keep it minimal, matching Warden's ethos
    keymap = {
      mgr.prepend_keymap = [
        { on = [ "g" "d" ]; run = "cd ~/.dotfiles"; desc = "进入 dotfiles"; }
        { on = [ "g" "p" ]; run = "cd ~/Projects"; desc = "进入项目目录"; }
        { on = [ "g" "D" ]; run = "cd ~/Downloads"; desc = "进入下载目录"; }
      ];
    };
  };

  # [Dependencies]
  # 文件识别和归档工具由 cli-tools 提供。
  home.packages = with pkgs; [
    poppler      # PDF preview
    ffmpegthumbnailer # Video thumb
  ];
}
