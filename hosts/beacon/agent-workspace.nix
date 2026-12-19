# ---
# Module: Beacon Agent Workspace
# Description: 提供 Herdr Core 和仅本机监听的 Ovis 用户服务
# Scope: Home Manager
# Notes:
# - Ovis 固定版本与发布资产哈希同步更新，升级前核对其运行时协议。
# - 手机接入另行设置 HTTPS 与设备配对，不在此模块开放网络端口。
# ---

{ pkgs, ... }:

let
  ovisVersion = "0.5.13";
  ovisRelease = "https://github.com/devswha/ovis/releases/download/v${ovisVersion}";
  ovisServer = pkgs.fetchurl {
    url = "${ovisRelease}/ovis-server-darwin-arm64";
    hash = "sha256-sYPieDIWJQ5nj0dXIPeqxKqsBxQU/5EXRVZKjMUHd8o=";
  };
  ovisClient = pkgs.fetchurl {
    url = "${ovisRelease}/ovis-dist.tar.gz";
    hash = "sha256-4zySoLYr64b8XVwoW7KhXbILYgDebaqhEKXI45pVfqw=";
  };
  ovisPty = pkgs.fetchurl {
    url = "${ovisRelease}/ovis-pty-sidecar-darwin-universal";
    hash = "sha256-4R5LlRVoUzEjKgbuzKhTmRz7CLnAucblA+W1BbmWx7c=";
  };
  ovisAcpKeeper = pkgs.fetchurl {
    url = "${ovisRelease}/ovis-acp-keeper-darwin-universal";
    hash = "sha256-tIWTXtLNjy9ZJsNdbY1d5ecUR7mV2XyVhIf6myG2UUc=";
  };
  ovis = pkgs.runCommand "ovis-server-${ovisVersion}" { } ''
    mkdir -p "$out/bin" "$out/dist"
    install -m 755 ${ovisServer} "$out/bin/ovis-server"
    install -m 755 ${ovisPty} "$out/bin/ovis-pty-sidecar"
    install -m 755 ${ovisAcpKeeper} "$out/bin/ovis-acp-keeper"
    printf '{"sha256":"e11e4b9515685331232a06eecca853991cfb08b9c0b9c6e503e5b505b996c7b7","version":"${ovisVersion}"}\n' > "$out/bin/ovis-pty-sidecar.json"
    printf '{"sha256":"b485935ed2cd8f2f5926c35d6d8d5de5e71447b995d97c958487fa9b21b65147","version":"${ovisVersion}"}\n' > "$out/bin/ovis-acp-keeper.json"
    tar -xzf ${ovisClient} -C "$out/dist"
    test -f "$out/dist/index.html"
  '';
in
{
  home.packages = [
    pkgs.herdr-core
    ovis
    pkgs.claude-code
  ];

  launchd.agents.ovis = {
    enable = true;
    domain = "user";
    config = {
      Label = "sh.ovis.server";
      ProgramArguments = [ "${ovis}/bin/ovis-server" "plugin" "start" ];
      EnvironmentVariables = {
        PATH = "${pkgs.herdr-core}/bin:${pkgs.git}/bin:${pkgs.openssh}/bin:/usr/bin:/bin";
        HERDR_PLUGIN_CONFIG_DIR = "/Users/dot/.config/ovis";
        HERDR_PLUGIN_STATE_DIR = "/Users/dot/.local/state/ovis";
        OVIS_RUNTIME = "herdr-core";
        OVIS_HC_BIN = "${pkgs.herdr-core}/bin/hc";
        HOST = "127.0.0.1";
        PORT = "7317";
        OVIS_AUTO_UPDATE = "0";
      };
      RunAtLoad = true;
      AbandonProcessGroup = true;
    };
  };
}
