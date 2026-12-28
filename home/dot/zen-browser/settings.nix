# ---
# Module: Zen Browser - Settings
# Description: Performance, behavior, locale, and typography overrides for Zen Browser
# Scope: Home Manager
# ---

{ ... }: {
  programs.zen-browser.profiles.dot.settings = {
    # [Locale & UI]
    "intl.locale.requested" = "zh-CN";
    "intl.locale.matchOS" = true;
    "browser.startup.page" = 3; # Restore previous session
    "browser.tabs.loadInBackground" = false; # Switch to new tabs immediately
    "browser.tabs.insertRelatedAfterCurrent" = true;

    # [Theme & Contrast]
    "browser.theme.content-theme" = 2; # 2 = Follow system
    "browser.theme.toolbar-theme" = 2; # 2 = Follow system
    "layout.css.prefers-color-scheme.content-override" = 2; # 2 = Follow system
    "extensions.activeThemeID" = "default-theme@mozilla.org";
    "zen.view.window.scheme" = 2; # 2 = Follow system (Auto)
    "zen.theme.use-system-colors" = true;
    # 允许本地 MD3 扩展通过 theme.update 更新现有窗口。
    "zen.theme.disable-lightweight" = false;
    "devtools.chrome.enabled" = true;

    # [Typography]
    # Matching Warden's system-wide fonts
    "font.name.sans-serif.zh-CN" = "FZYJHK B";
    "font.name-list.sans-serif.zh-CN" = "FZYJHK B, Maple Mono NF";
    "font.name.serif.zh-CN" = "FZYJHK B";
    "font.name.monospace.zh-CN" = "Maple Mono NF";
    "font.name-list.monospace.zh-CN" = "Maple Mono NF, FZYJHK B, Sarasa Mono SC";
    "font.default.zh-CN" = "sans-serif";

    "font.name.sans-serif.x-western" = "Maple Mono NF";
    "font.name.serif.x-western" = "FZYJHK B";
    "font.name.monospace.x-western" = "Maple Mono NF";
    "font.default.x-western" = "sans-serif";

    "font.name.sans-serif.x-unicode" = "Maple Mono NF";
    "font.name.serif.x-unicode" = "FZYJHK B";
    "font.name.monospace.x-unicode" = "Maple Mono NF";
    "font.name-list.monospace.x-unicode" = "Maple Mono NF, FZYJHK B, Sarasa Mono SC";
    "font.default.x-unicode" = "sans-serif";

    # [Downloads]
    "browser.download.dir" = "/home/dot/Downloads";
    "browser.download.folderList" = 2;

    # [Wayland / Mixed DPI]
    "widget.wayland.fractional-scale.enabled" = true;

    # [Privacy & Password Management]
    "general.autoScroll" = true;
    "signon.rememberSignons" = false; # Handled by 1Password
    "signon.autofillForms" = false;
    "signon.generation.enabled" = false;
    "signon.management.page.breach-alerts.enabled" = false;
    "signon.firefoxRelay.feature" = "disabled";
    "extensions.formautofill.addresses.enabled" = false;
    "extensions.formautofill.creditCards.enabled" = false;
    "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
    "zen.window-sync.enabled" = false; # Keep windows independent instead of mirroring all tabs

    # [WebRTC Privacy & Functionality (RFC 8828)]
    # Prevent local LAN IP leaks without disabling WebRTC functionality
    "media.peerconnection.enabled" = true;
    "media.peerconnection.ice.default_address_only" = true;
    "media.peerconnection.ice.no_host" = true;
    "media.peerconnection.ice.proxy_only" = false;

    # [Performance]
    "gfx.webrender.all" = true; # Force hardware acceleration
    "media.ffmpeg.vaapi.enabled" = true; # Video hardware decoding

    # [Media & MPRIS Integration]
    "media.hardwaremediakeys.enabled" = true;
    "dom.media.mediasession.enabled" = true;

    # [Extensions]
    # Zen 构建已关闭 MOZ_REQUIRE_SIGNING，允许通过策略安装本地打包的未签名扩展（如 google-qr-sms-helper）
    "xpinstall.signatures.required" = false;

    # [Containers & Workspaces]
    "privacy.userContext.enabled" = true;
    "privacy.userContext.ui.enabled" = true;
    "zen.workspaces.separate-essentials" = true;
  };
}
