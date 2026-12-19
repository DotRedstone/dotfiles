# ---
# Module: Beacon Remote Desktop
# Description: 安装共享浏览器并启用 macOS 原生屏幕共享 (VNC)
# Scope: Host
# Notes:
# - GUI 应用通过 Homebrew 装入 /Applications/，由 dot 与 dawn 等本地用户共享。
# - VNC 并发多用户会话依赖 macOS 原生 Screen Sharing；访问权限限定在 access_screensharing 组。
# ---

{ ... }:

{
  homebrew = {
    enable = true;
    user = "dot";
    casks = [
      "google-chrome"
      "google-drive"
      "google-gemini"
      "rustdesk"
    ];
    onActivation.cleanup = "none";
  };

  system.activationScripts.postActivation.text = ''
    /bin/launchctl enable system/com.apple.screensharing
    if ! /bin/launchctl print system/com.apple.screensharing >/dev/null 2>&1; then
      /bin/launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist || true
    fi
    /usr/sbin/dseditgroup -o edit -a dot -t user com.apple.access_screensharing >/dev/null 2>&1 || true
    if /usr/bin/id dawn >/dev/null 2>&1; then
      /usr/sbin/dseditgroup -o edit -a dawn -t user com.apple.access_screensharing >/dev/null 2>&1 || true
    fi
  '';
}
