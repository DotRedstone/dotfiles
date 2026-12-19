# ---
# Module: Chrome - Native Theme Injector
# Description: Injects Noctalia colors directly into Chrome's native Preferences
# Scope: Home Manager
# Notes:
# - Chrome 在 Linux 上只认 Preferences 里的 browser.theme.* 这组 pref，没有其它
#   公开注入路径；DMS 的 matugen 模板也不含 Chrome。
# - 该文件只在 Chrome 未运行时写入：Chrome 退出时会回写 Preferences，运行中写入
#   会被覆盖，因此不在这里强杀浏览器。需要立即生效时设 CHROME_THEME_RESTART=1。
# ---

{ pkgs, ... }:

let
  themeInjector = pkgs.writeShellScriptBin "chrome-theme-injector" ''
    set -eu
    exec ${pkgs.python3}/bin/python3 ${./theme/inject.py}
  '';
in {
  home.packages = [ themeInjector ];
}
