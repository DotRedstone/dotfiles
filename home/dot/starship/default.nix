# ---
# Module: Starship
# Description: Minimalist shell prompt with Noctalia dynamic theme integration
# Scope: Home Manager
# ---

{ ... }: {

  programs.starship = {
    enable = true;
    enableFishIntegration = true;
  };

}
