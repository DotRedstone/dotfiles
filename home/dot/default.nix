# ---
# Module: Home Switchboard
# Description: Unified entry point for all Home Manager modules for user 'dot'
# Scope: Home Manager
# ---

{ ... }: {
  # [Imports]
  imports = [
    # --- Shell & Terminal ---
    ./fish
    ./starship
    ./zellij
    ./ghostty

    # --- Desktop & System UI ---
    ./niri
    ./desktop-shells
    ./default-apps
    ./app-prewarm
    ./activitywatch
    ./autoclicker
    ./theme
    ./fcitx5
    ./cli-tools
    ./monitoring
    ./maintenance

    # --- File Management & Networking ---
    ./yazi
    ./dolphin
    ./s3-mount
    ./ssh
    ./box-proxy
    ./secrets

    # --- Daily Applications ---
    ./chrome
    ./zen-browser
    ./camoufox
    ./wechat
    ./telegram
    ./qq
    ./zathura
    ./office
    ./obs
    ./multimedia
    ./rustdesk
    ./remmina
    ./codex
    ./univpn
    ./grok-bot
    ./kdeconnect
    ./downloads

    # --- Development ---
    ./nixvim
    ./vscode
    ./dev
    ./antigravity
    ./antigravity-manager
    ./harness

    # --- Game ---
    ./axolotl
    ./bedrock-on-linux
    ./mangohud
    ./steam
  ];

  # [Identity]
  home = {
    username = "dot";
    homeDirectory = "/home/dot";
    stateVersion = "24.11";
    sessionPath = [
      "$HOME/.local/npm-global/bin"
    ];
  };

  # [Home Services]
  programs.home-manager.enable = true;
  services.cliphist.enable = false;

  # [Packages]
  # Empty by design; generic tools are in cli-tools, apps are in their own modules.
  home.packages = [ ];
}
