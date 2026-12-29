# ---
# Module: Dolphin
# Description: Dolphin 和 KDE 文件选择器共用 Breeze 与 DMS 配色
# Scope: Home Manager
# ---

{
  imports = [
    ./packages.nix
    ./theme.nix
    ./settings.nix
    ./admin-actions.nix
    ./archives/archives.nix
    ./media/media.nix
    ./pdf/actions.nix
    ./kded.nix
  ];
}
