# ---
# Module: Zen Browser Standby
# Description: 在 Niri 中准备可由快捷键一次性取回的浏览器窗口
# Scope: Home Manager
# ---

{ pkgs, ... }:

let
  helper = pkgs.writeScript "warden-zen-launch" ''
    #!${pkgs.python3}/bin/python3
    ${builtins.readFile ./standby.py}
  '';
in
{
  programs.appPrewarm.apps.zen.standby = {
    description = "Prepare a Zen window on a separate Niri workspace";
    timerDescription = "Delay Zen standby until after login";
    start = pkgs.writeShellScript "warden-zen-prepare" "exec ${helper} prepare";
    stop = pkgs.writeShellScript "warden-zen-release" "exec ${helper} stop";
  };
}
