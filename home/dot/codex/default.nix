# ---
# Module: Codex Desktop
# Description: ChatGPT Desktop unofficial client
# Scope: Home Manager
# ---

{ pkgs, inputs, lib, ... }:
let
  desktop = inputs.codex-desktop-linux.packages.${pkgs.stdenv.hostPlatform.system}.default;
  # 通过社区版的功能注册和补丁报告接入，保留上游已有的 Nix 专用功能。
  features = pkgs.writeText "warden-codex-features.json" (builtins.toJSON {
    enabled = desktop.effectiveLinuxFeatureIds ++ [ "warden-menus" ];
  });
  themedDesktop = desktop.overrideAttrs (old: {
    installPhase = lib.replaceStrings
      [ "export CODEX_INTERNAL_LINUX_FEATURE_IDS=" ]
      [ ''cp -R ${./warden-menus} "$source_dir/linux-features/warden-menus"
              export CODEX_LINUX_FEATURES_CONFIG="${features}"
              export CODEX_INTERNAL_LINUX_FEATURE_IDS='' ]
      old.installPhase;
    postInstall = (old.postInstall or "") + ''
      ${pkgs.jq}/bin/jq -e '
        [.patches[] | select(.featureId == "warden-menus") | {name, status}]
        | if (length == 3 and all(.status == "applied")) then true
          else error("Warden menu patch mismatch: " + tostring) end
      ' "$out/opt/codex-desktop/.codex-linux/patch-report.json" >/dev/null
    '';
  });
in
{
  imports = [ ./theme.nix ];
  home.packages = [ themedDesktop ];

  xdg.desktopEntries.codex-desktop = {
    name = "Codex";
    genericName = "ChatGPT AI 助手";
    comment = "OpenAI ChatGPT 桌面客户端";
    # 仅让此桌面入口启用启动器自带的 Wayland text-input-v3 参数组。
    exec = "env NIXOS_OZONE_WL=1 codex-desktop %u";
    icon = "codex-desktop";
    terminal = false;
    categories = [ "Development" "Utility" ];
    mimeType = [
      "x-scheme-handler/codex"
      "x-scheme-handler/codex-browser-sidebar"
    ];
    settings = {
      StartupWMClass = "codex-desktop";
      Keywords = "codex;chatgpt;openai;ai;";
    };
  };
}
