# ---
# Module: Starship
# Description: Minimalist shell prompt with DMS dynamic theme integration
# Scope: Home Manager
# ---

{ ... }: {

  programs.starship = {
    enable = true;
    enableFishIntegration = true;
  };

}
