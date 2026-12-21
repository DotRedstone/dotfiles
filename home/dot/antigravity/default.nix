# ---
# Module: Google Antigravity Entry
# Description: 安装上游 no-fhs 客户端并接入 GNOME 密钥环
# Scope: Home Manager
# ---

{ inputs, pkgs, ... }:

let
  antigravity = inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-no-fhs;
in
{
  home.packages = [
    (pkgs.symlinkJoin {
      name = "google-antigravity-with-keyring";
      paths = [ antigravity ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        rm -f $out/bin/antigravity
        launcher=${antigravity}/bin/antigravity
        app=${antigravity}/lib/google-antigravity2/antigravity
        renamed=${antigravity}/lib/google-antigravity2/antigravity-app
        # 2.42 的可执行文件改名，部分 no-fhs 启动器仍传入旧路径。
        if [ ! -e "$app" ] && [ -x "$renamed" ] && grep -qF "$app " "$launcher"; then
          mkdir -p "$out/libexec"
          substitute "$launcher" "$out/libexec/antigravity-launcher" \
            --replace-fail "$app " "$renamed "
          launcher="$out/libexec/antigravity-launcher"
          chmod +x "$launcher"
        fi
        makeWrapper "$launcher" $out/bin/antigravity \
          --add-flags "--password-store=gnome-libsecret"
      '';
    })
  ];
}
