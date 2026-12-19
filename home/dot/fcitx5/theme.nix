# ---
# Module: Fcitx5 Theming
# Description: Classic UI configuration with dynamic rounded and compatibility themes.
# Scope: Home Manager
# ---

{ lib, ... }:
let
  staticThemes = lib.listToAttrs (
    map
      (theme: {
        name = ".local/share/fcitx5/themes/${theme.name}";
        value = {
          source = theme.source;
          recursive = true;
        };
      })
      [
        {
          name = "OriDark";
          source = ./ori-theme/OriDark;
        }
        {
          name = "OriLight";
          source = ./ori-theme/OriLight;
        }
        {
          name = "dms-mellow";
          source = ./custom-themes/dms-mellow;
        }
        {
          name = "dms-mellow-dark";
          source = ./custom-themes/dms-mellow-dark;
        }
        {
          name = "dms-inflex";
          source = ./custom-themes/dms-inflex;
        }
        {
          name = "dms-inflex-dark";
          source = ./custom-themes/dms-inflex-dark;
        }
      ]
  );
in
{
  home.activation.fcitx5ClassicUiConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    conf="$HOME/.config/fcitx5/conf/classicui.conf"
    mkdir -p "$(dirname "$conf")"

    # Convert symlink to real file to allow Fcitx5 GUI to save changes
    if [ -L "$conf" ]; then
      tmp="$(mktemp "$conf.XXXXXX")"
      cat "$conf" > "$tmp" || true
      rm -f "$conf"
      mv "$tmp" "$conf"
    fi

    # Initialize file with defaults if it doesn't exist
    if [ ! -f "$conf" ]; then
      printf '%s\n' \
        'Vertical Candidate List=False' \
        'Theme=fcitx5-dynamic-rounded-dark' \
        'Font="FZYJHK B 14"' \
        'MenuFont="FZYJHK B 14"' \
        'TrayFont="FZYJHK B 11"' \
        > "$conf"
    fi

    # Ensure required keys exist and migrate to new font
    grep -q '^Vertical Candidate List=' "$conf" || printf '%s\n' 'Vertical Candidate List=False' >> "$conf"
    grep -q '^Theme=' "$conf" || printf '%s\n' 'Theme=fcitx5-dynamic-rounded-dark' >> "$conf"
    
    if grep -q '^Font=' "$conf"; then
      sed -i 's/^Font=.*/Font="FZYJHK B 14"/' "$conf"
    else
      printf '%s\n' 'Font="FZYJHK B 14"' >> "$conf"
    fi
    
    if grep -q '^MenuFont=' "$conf"; then
      sed -i 's/^MenuFont=.*/MenuFont="FZYJHK B 14"/' "$conf"
    else
      printf '%s\n' 'MenuFont="FZYJHK B 14"' >> "$conf"
    fi
    
    if grep -q '^TrayFont=' "$conf"; then
      sed -i 's/^TrayFont=.*/TrayFont="FZYJHK B 11"/' "$conf"
    else
      printf '%s\n' 'TrayFont="FZYJHK B 11"' >> "$conf"
    fi
  '';

  home.file = {
    # Keep generated theme directories as normal writable directories for
    # DMS user templates.
    ".local/share/fcitx5/themes/dms-mellow-sync/.hm-keep".text = "";
    ".local/share/fcitx5/themes/dms-mellow-dark-sync/.hm-keep".text = "";
    ".local/share/fcitx5/themes/dms-inflex-sync/.hm-keep".text = "";
    ".local/share/fcitx5/themes/dms-inflex-dark-sync/.hm-keep".text = "";
  }
  // staticThemes;
}
