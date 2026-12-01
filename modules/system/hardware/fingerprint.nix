# ---
# Module: Hardware - Fingerprint
# Description: Enables fprintd biometric authentication service
# Scope: System
# ---

{ ... }: {
  services.fprintd.enable = true;

  # NixOS 的 sddm PAM 默认 substack login，仅禁用 sddm.fprintAuth 不会生效；
  # 在 login 上禁用指纹可保持密码登录并自动解锁 gnome-keyring（sudo 等仍保留指纹）
  security.pam.services.login.fprintAuth = false;
}
