# ---
# Module: Usage summaries
# Description: Independent CLI summaries for model usage and ActivityWatch
# Scope: Home Manager
# ---

{ pkgs, ... }:

let
  antigravity-usage-json = pkgs.writeShellApplication {
    name = "antigravity-usage-json";
    runtimeInputs = with pkgs; [ coreutils jq nodejs pnpm ];
    text = builtins.readFile ./usage/antigravity-usage-json;
  };

  codex-usage-json = pkgs.writeShellScriptBin "codex-usage-json" ''
    exec ${pkgs.nodejs}/bin/node ${./usage/codex-usage-json} "$@"
  '';

  screen-time-json = pkgs.writeShellScriptBin "screen-time-json" ''
    exec ${pkgs.nodejs}/bin/node ${./usage/screen-time-json} "$@"
  '';
in
{
  home.packages = [
    antigravity-usage-json
    codex-usage-json
    screen-time-json
  ];
}
