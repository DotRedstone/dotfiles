# ---
# Module: 1Password
# Description: System integration for 1Password GUI and CLI
# Scope: System
# ---

{ ... }:

{
  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = [ "dot" ];
  };

  # 允许 Camoufox 与本机 1Password 桌面端通过 Native Messaging 联动解锁。
  environment.etc."1password/custom_allowed_browsers" = {
    text = ''
      camoufox
      camoufox-bin
    '';
    mode = "0755";
  };
}
