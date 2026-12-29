# ---
# Module: App Prewarm Schedule
# Description: 选择登录后预热的应用、模式与延时（秒）
# Scope: Home Manager
# ---

{
  programs.appPrewarm = {
    enable = true;
    apps = {
      dolphin = {
        enable = true;
        mode = "standby";
        cacheDelay = 3;
        delay = 5;
      };
      ghostty = {
        enable = true;
        mode = "daemon";
        delay = 7;
      };
      zen = {
        enable = true;
        mode = "standby";
        delay = 10;
      };
    };
  };
}
