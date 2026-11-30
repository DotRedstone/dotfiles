# ---
# Module: Codex CLI
# Description: OpenAI Codex terminal coding agent (coexists with codex-desktop GUI)
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.packages = [
    pkgs.codex
  ];
}
