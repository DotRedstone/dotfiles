# ---
# Module: Zen Browser - Live Theme
# Description: 将 DMS 当前色板同步到已打开的 Zen 窗口
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  id = "md3-palette@zen.local";
  manifest = pkgs.writeText "manifest.json" (builtins.toJSON {
    manifest_version = 2;
    name = "MD3 Color Sync";
    version = "1.2.1";
    browser_specific_settings.gecko.id = id;
    permissions = [ "theme" "nativeMessaging" "https://gemini.google.com/*" ];
    optional_permissions = [ "http://*/*" "https://*/*" "https://chatgpt.com/*" "https://github.com/*" "https://www.youtube.com/*" ];
    options_ui.page = "options.html";
    background.scripts = [ "sites.js" "web.js" "background.js" ];
  });
  extension = pkgs.runCommand "zen-md3-color-sync.xpi" { nativeBuildInputs = [ pkgs.zip ]; } ''
    cp ${manifest} manifest.json
    cp ${./background.js} background.js
    cp ${./sites.js} sites.js
    cp ${./web.js} web.js
    cp ${./options.js} options.js
    cp ${./options.html} options.html
    zip -X -q "$out" manifest.json *.js options.html
  '';
  host = pkgs.writeShellScript "zen-md3-palette" ''
    exec ${pkgs.python3}/bin/python3 -I ${./host.py}
  '';
in
{
  programs.zen-browser.policies.ExtensionSettings."${id}" = {
    install_url = "file://${extension}";
    installation_mode = "normal_installed";
  };

  home.file.".mozilla/native-messaging-hosts/org.md3.zen_palette.json".text = builtins.toJSON {
    name = "org.md3.zen_palette";
    description = "DMS palette for Zen";
    path = "${host}";
    type = "stdio";
    allowed_extensions = [ id ];
  };
}
