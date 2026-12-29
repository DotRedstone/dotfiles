# ---
# Module: Fcitx5 Theming
# Description: Classic UI configuration with dynamic rounded and compatibility themes.
# Scope: Home Manager
# ---

{ config, inputs, lib, pkgs, ... }:
# let
#   # 1. Fetch Mellow themes
#   mellowThemes = pkgs.fetchFromGitHub {
#     owner = "sanweiya";
#     repo = "fcitx5-mellow-themes";
#     rev = "a66028fe22daa81df20e7aac1575918347b60a40";
#     sha256 = "0zg2c42lqbng8kb36w5basjj52jmk9ra050kzh011czp25k8k59m";
#   };
#
#   # 2. Fetch Inflex themes
#   inflexThemes = pkgs.fetchFromGitHub {
#     owner = "sanweiya";
#     repo = "fcitx5-inflex-themes";
#     rev = "master";
#     sha256 = "12rngpcv3ly2d38vcvi9gja5rdfgy2rjhndf0g3y8jp7pn49dh43";
#   };
# in
let
  # Matugen 不保证各模板的生成顺序。用一个渲染结果同步所有明暗主题。
  rounded = mode:
    lib.genAttrs [ "panel.svg" "selected.svg" "previous.svg" "next.svg" "check.svg" "arrow.svg" "theme.conf" ]
      (file: builtins.replaceStrings
        [ ".default.hex}}" "Name=MD3 Expressive" ]
        [ ".${mode}.hex}}" "Name=fcitx5-dynamic-rounded-${mode}" ]
        (builtins.readFile "${inputs.fcitx5-theme-md3e}/templates/${file}.tmpl"));
  classic = source:
    lib.genAttrs [ "panel.svg" "highlight.svg" "theme.conf" ]
      (file: builtins.readFile (./templates + "/${source}/${file}.template"));
  themes = {
    fcitx5-dynamic-rounded-light = rounded "light";
    fcitx5-dynamic-rounded-dark = rounded "dark";
    noctalia-mellow-sync = classic "noctalia-mellow-sync";
    noctalia-mellow-dark-sync = classic "noctalia-mellow-dark-sync";
    noctalia-inflex-sync = classic "noctalia-inflex-sync";
    noctalia-inflex-dark-sync = classic "noctalia-inflex-dark-sync";
  };
  template = pkgs.writeText "fcitx5-themes.json.template" (builtins.toJSON themes);
  syncPython = pkgs.python3.withPackages (ps: [ ps.python-xlib ]);
  sync = pkgs.writeShellScript "fcitx5-theme-sync" ''
    exec ${syncPython}/bin/python3 -IB ${./sync-theme.py} \
      ${pkgs.systemd}/bin/busctl "$1" ${lib.escapeShellArgs (builtins.attrNames themes)}
  '';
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
          name = "noctalia-mellow";
          source = ./custom-themes/noctalia-mellow;
        }
        {
          name = "noctalia-mellow-dark";
          source = ./custom-themes/noctalia-mellow-dark;
        }
        {
          name = "noctalia-inflex";
          source = ./custom-themes/noctalia-inflex;
        }
        {
          name = "noctalia-inflex-dark";
          source = ./custom-themes/noctalia-inflex-dark;
        }
      ]
  );
in
{
  xdg.configFile."matugen/config.toml".text = lib.mkAfter ''
    [templates.warden_fcitx5]
    input_path = "${template}"
    output_path = "${config.home.homeDirectory}/.cache/dms/fcitx5-themes.json"
    post_hook = "${sync} {{ mode }}"
  '';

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
        'Font="FZYJHK B 14"' \
        'MenuFont="FZYJHK B 14"' \
        'TrayFont="FZYJHK B 11"' \
        > "$conf"
    fi

    # Ensure required keys exist and migrate to new font
    grep -q '^Vertical Candidate List=' "$conf" || printf '%s\n' 'Vertical Candidate List=False' >> "$conf"
    # 旧默认值把浅色槽也指向了深色。保留手动选用的其他主题和显式关闭的自动切换。
    if grep -qx 'Theme=fcitx5-dynamic-rounded-dark' "$conf" &&
       ! grep -qi '^UseDarkTheme=false$' "$conf" &&
       { ! grep -q '^DarkTheme=' "$conf" || grep -qx 'DarkTheme=fcitx5-dynamic-rounded-dark' "$conf"; }; then
      sed -i 's/^Theme=.*/Theme=fcitx5-dynamic-rounded-light/' "$conf"
    fi
    grep -q '^Theme=' "$conf" || printf '%s\n' 'Theme=fcitx5-dynamic-rounded-light' >> "$conf"
    if grep -qx 'Theme=fcitx5-dynamic-rounded-light' "$conf"; then
      grep -q '^DarkTheme=' "$conf" || printf '%s\n' 'DarkTheme=fcitx5-dynamic-rounded-dark' >> "$conf"
      grep -q '^UseDarkTheme=' "$conf" || printf '%s\n' 'UseDarkTheme=True' >> "$conf"
    fi
    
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
    # Matugen 需要可写的主题目录。
    ".local/share/fcitx5/themes/noctalia-mellow-sync/.hm-keep".text = "";
    ".local/share/fcitx5/themes/noctalia-mellow-dark-sync/.hm-keep".text = "";
    ".local/share/fcitx5/themes/noctalia-inflex-sync/.hm-keep".text = "";
    ".local/share/fcitx5/themes/noctalia-inflex-dark-sync/.hm-keep".text = "";
  }
  // staticThemes;
}
