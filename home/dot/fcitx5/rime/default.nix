# ---
# Module: Rime Entry
# Description: Main entry point for Rime input method and schema management
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  # 只比较部署输入，用户词库、同步文件和候选框主题的变化不触发重启。
  rimeFile = name: config.home.file.".local/share/fcitx5/rime/${name}".source;
  deployInputs = pkgs.writeText "warden-rime-inputs" ''
    ${pkgs.librime}
    ${pkgs.rime-data}
    ${pkgs.rime-ice}
    ${rimeFile "default.custom.yaml"}
    ${rimeFile "rime_ice.custom.yaml"}
    ${rimeFile "rime.lua"}
  '';
in
{
  imports = [
    ./data.nix
    ./schema.nix
    ./lua
  ];

  home.file.".local/share/fcitx5/rime/rime_ice.custom.yaml".source =
    (pkgs.formats.yaml { }).generate "rime_ice.custom.yaml" {
      patch = import ./patches { inherit lib; };
    };

  home.activation.fcitx5RimeSyncPermissions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    sync_dir="$HOME/.local/share/fcitx5/rime/sync"
    if [ -d "$sync_dir" ]; then
      ${pkgs.findutils}/bin/find "$sync_dir" -type f -name '*.custom.yaml' -exec ${pkgs.coreutils}/bin/chmod u+w {} +
    fi
  '';

  home.activation.fcitx5RimeDeploy = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    rime_dir="$HOME/.local/share/fcitx5/rime"
    stamp="$rime_dir/build/.warden-inputs"
    if ! cmp -s ${deployInputs} "$stamp" ||
       [ ! -s "$rime_dir/build/default.yaml" ] ||
       [ ! -s "$rime_dir/build/rime_ice.schema.yaml" ] ||
       [ ! -s "$rime_dir/build/rime_ice.table.bin" ] ||
       [ ! -s "$rime_dir/build/rime_ice.prism.bin" ]; then
      (
        shared_dir="$(mktemp -d)"
        trap 'rm -rf "$shared_dir"' EXIT
        ln -sf ${pkgs.rime-data}/share/rime-data/* "$shared_dir/"
        ln -sf ${pkgs.rime-ice}/share/rime-data/* "$shared_dir/"
        ${pkgs.librime}/bin/rime_deployer --build "$rime_dir" "$shared_dir" "$rime_dir/build"
        install -m 600 ${deployInputs} "$stamp"
      )
      if [ -x /run/current-system/sw/bin/fcitx5 ] &&
         ${pkgs.procps}/bin/pgrep -u "$UID" -x 'fcitx5|[.]fcitx5-wrapped' >/dev/null; then
        /run/current-system/sw/bin/fcitx5 -r -d >/dev/null 2>&1 || true
      fi
    fi
  '';
}
