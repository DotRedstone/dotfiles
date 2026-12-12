# ---
# Module: Codex CLI
# Description: OpenAI Codex terminal coding agent from official musl package (coexists with codex-desktop GUI)
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  version = "0.177.3";

  codexCli = pkgs.stdenvNoCC.mkDerivation {
    pname = "codex";
    inherit version;

    src = pkgs.fetchurl {
      url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-OFrSO6blyD/s09uo4B8Dsao/htGD4IKKDnr4aZ8NuFA=";
    };

    sourceRoot = ".";
    dontStrip = true;
    dontPatchELF = true;

    # 保留完整 codex-package 目录结构，使 codex 通过 /proc/self/exe 找到同级 codex-package.json 与 daemon 组件。
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/lib/codex" "$out/bin"
      cp -a bin codex-package.json codex-path codex-resources "$out/lib/codex/"
      chmod +x "$out/lib/codex/bin/"* "$out/lib/codex/codex-path/rg" "$out/lib/codex/codex-resources/bwrap"
      ln -s ../lib/codex/bin/codex "$out/bin/codex"
      runHook postInstall
    '';

    meta = with pkgs.lib; {
      description = "OpenAI Codex CLI";
      homepage = "https://github.com/openai/codex";
      platforms = [ "x86_64-linux" ];
      mainProgram = "codex";
    };
  };
in
{
  home.packages = [
    codexCli
  ];
}
