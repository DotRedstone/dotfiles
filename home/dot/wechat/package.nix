# ---
# Module: WeChat - Base Package
# Description: Low-level derivation for WeChat UOS and its bridge
# Scope: Home Manager
# ---

{ pkgs }:
let
  wechatVersion = "4.1.13.29";
  wechatSource = {
    url = "https://dldir1.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb";
    hash = "sha256-1bIcbiEYaliywv1BcSpO+Q+UUnNZMaa4UA6FxbCROws=";
  };

  wechatDeb = pkgs.fetchurl wechatSource;

  # 4.1.13.23 moved its payload from /opt/apps/com.tencent.wechat to
  # /opt/wechat. Keep the current Nixpkgs FHS wrapper working while it still
  # expects the previous path; the compatibility links do not alter WeChat.
  wechatCompatDeb = pkgs.runCommand "wechat-uos-${wechatVersion}-compat.deb" {
    nativeBuildInputs = [ pkgs.dpkg pkgs.gnutar ];
  } ''
    test "$(dpkg-deb -f ${wechatDeb} Version)" = "${wechatVersion}"
    mkdir -p package
    # 新版微信 deb 内含 SUID 的 WeChatAppEx_sandbox，沙箱内用 tar --no-same-permissions 剥离 SUID，
    # 既避免解包报错，也保证重打包后下游 nixpkgs 的 dpkg -x 不再触发 SUID 失败。
    dpkg-deb --fsys-tarfile ${wechatDeb} | tar -x --no-same-owner --no-same-permissions -C package
    dpkg-deb -e ${wechatDeb} package/DEBIAN
    mkdir -p package/opt/apps/com.tencent.wechat/entries/applications
    ln -s ../../wechat package/opt/apps/com.tencent.wechat/files
    ln -s ../../../../usr/share/icons package/opt/apps/com.tencent.wechat/entries/icons
    cp package/usr/share/applications/wechat.desktop \
      package/opt/apps/com.tencent.wechat/entries/applications/com.tencent.wechat.desktop
    dpkg-deb -b package "$out"
  '';

  # 微信局部 Fontconfig：屏蔽 Noto CJK / Sarasa / WQY / LXGWWenKai，防止 Qt6 FcFontList 绕过别名直接命中默认字体
  wechatFontsConf = pkgs.writeText "wechat-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include>/etc/fonts/fonts.conf</include>
      <selectfont>
        <rejectfont>
          <glob>/nix/store/*noto-fonts-cjk*</glob>
          <glob>/nix/store/*sarasa-gothic*</glob>
          <glob>/nix/store/*wqy-*</glob>
          <glob>*LXGWWenKai*</glob>
        </rejectfont>
      </selectfont>
    </fontconfig>
  '';

  wechat-uos = pkgs.callPackage (pkgs.path + "/pkgs/by-name/we/wechat-uos/package.nix") {
    # nixpkgs still pins 4.1.1.7. Keep the official Universal package on the
    # latest verified upstream release until nixpkgs catches up.
    fetchurl = _: wechatCompatDeb;
    buildFHSEnv = args: pkgs.buildFHSEnv (args // { version = wechatVersion; });
    writeShellScript = name: text:
      pkgs.writeShellScript name (
        if name == "wechat-uos-launcher" then
          builtins.replaceStrings
            [ "export QT_AUTO_SCREEN_SCALE_FACTOR=1" ]
            [ ''
              export QT_AUTO_SCREEN_SCALE_FACTOR=''${QT_AUTO_SCREEN_SCALE_FACTOR:-0}
              export QT_ENABLE_HIGHDPI_SCALING=''${QT_ENABLE_HIGHDPI_SCALING:-0}
              export QT_SCALE_FACTOR=''${QT_SCALE_FACTOR:-1}
              # XWayland 重建后 Fcitx5 可能已丢失连接。须在微信创建输入上下文之前补接。
              if [[ -n "''${DISPLAY:-}" && "''${XMODIFIERS:-}" == *fcitx* ]]; then
                # 已连接会返回错误，输入法未启动时也不阻塞微信。
                ${pkgs.coreutils}/bin/timeout 2s ${pkgs.fcitx5}/bin/fcitx5-remote --check -x >/dev/null 2>&1 || true
              fi
              # 微信内置 Qt 无法使用系统 qt6ct，直接交给桌面选取文件。
              export QT_QPA_PLATFORMTHEME=xdgdesktopportal
              export QT_USE_PORTAL=1
              export FONTCONFIG_FILE="''${FONTCONFIG_FILE:-${wechatFontsConf}}"
            '' ]
            text
        else
          text
      );
  };

  notifyBridge = pkgs.stdenv.mkDerivation {
    pname = "wechat-notify-bridge";
    version = "0.1.0";

    src = ./bridge-rs;

    nativeBuildInputs = [
      pkgs.makeWrapper
      pkgs.rustc
    ];

    buildPhase = ''
      runHook preBuild
      rustc --edition=2021 -O src/main.rs -o wechat-notify-bridge
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 wechat-notify-bridge $out/bin/wechat-notify-bridge
      wrapProgram $out/bin/wechat-notify-bridge \
        --prefix PATH : ${
          pkgs.lib.makeBinPath [
            pkgs.libnotify
            pkgs.sqlcipher
          ]
        }
      runHook postInstall
    '';
  };
in
{
  inherit
    notifyBridge
    wechat-uos
    ;
}
