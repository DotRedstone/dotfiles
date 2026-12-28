# ---
# Module: Cava
# Description: Console-based Audio Visualizer
# Scope: Home Manager
# ---

{ ... }: {
  programs.cava = {
    enable = true;
    settings = {
      general = {
        # High-resolution bars
        framerate = 60;
        bars = 0; # Auto width
        bar_width = 2;
        bar_spacing = 1;
      };
      
      input = {
        method = "pipewire";
        source = "auto";
      };
      
      color = {
        theme = ''"noctalia"'';
      };
      
      smoothing = {
        integral = 77;
        monstercat = 1;
        waves = 0;
      };
    };
  };

  # Resolve activation conflict with existing regular file
  xdg.configFile."cava/config".force = true;
}
