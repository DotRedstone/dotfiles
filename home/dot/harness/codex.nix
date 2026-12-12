# ---
# Module: Codex CLI
# Description: OpenAI Codex terminal coding agent from official musl release (coexists with codex-desktop GUI)
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  version = "0.177.3";

  codexCli = pkgs.stdenvNoCC.mkDerivation {
    pname = "codex";
    inherit version;

    src = pkgs.fetchurl {
      url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-vZg/KgUlzvc2KH6G7Mx0G1GGclLuqJHswpZ61sg+GRo=";
    };

    sourceRoot = ".";
    dontStrip = true;
    dontPatchELF = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 codex-x86_64-unknown-linux-musl "$out/bin/codex"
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
