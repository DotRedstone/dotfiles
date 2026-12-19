# ---
# Module: Desktop - Environment
# Description: 登录前与系统会话的默认光标
# Scope: System
# ---

{ pkgs, ... }: {
  environment.systemPackages = [ pkgs.bibata-cursors ];

  environment.variables = {
    XCURSOR_THEME = "Bibata-Modern-Classic";
    XCURSOR_SIZE = "24";
  };
}
