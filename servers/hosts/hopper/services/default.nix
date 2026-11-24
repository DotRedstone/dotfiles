# ---
# Module: Entry
# Description: Imports Hopper-specific optional application services
# Scope: Host
# ---

{ ... }: {
  imports = [ ./dsh.nix ./dsh-coding-agents.nix ./aws-quick2api.nix ];
}
