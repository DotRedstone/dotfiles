# ---
# Module: Zen Browser - Extensions
# Description: Enterprise policy-based declarative extensions for Zen Browser
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  googleQrSmsHelper = pkgs.callPackage ../camoufox/google-qr-sms-helper.nix { };
in
{
  programs.zen-browser.policies = {
    PasswordManagerEnabled = false;
    AutofillAddressEnabled = false;
    AutofillCreditCardEnabled = false;
    OfferToSaveLogins = false;

    ExtensionSettings = {
      # Zen 1.24+ 已完整内置 zh-CN，屏蔽过时的外部 Firefox 语言包避免版本错位
      "langpack-zh-CN@firefox.mozilla.org" = {
        installation_mode = "blocked";
      };
      # 1Password
      "{d634138d-c276-4fc8-924b-40a0ea21d284}" = {
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/1password-x-password-manager/latest.xpi";
        installation_mode = "force_installed";
      };
      # Dark Reader
      "addon@darkreader.org" = {
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/darkreader/latest.xpi";
        installation_mode = "force_installed";
      };
      # Immersive Translate
      "{5efceaa7-f3a2-4e59-a54b-85319448e305}" = {
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/immersive-translate/latest.xpi";
        installation_mode = "force_installed";
      };
      # Google QR 自动降级短信助手（允许在扩展管理中按需开关）
      "${googleQrSmsHelper.addonId}" = {
        install_url = "file://${googleQrSmsHelper}/${googleQrSmsHelper.xpiName}";
        installation_mode = "normal_installed";
      };
    };
  };
}
