# ---
# Module: Ovis Companion Server
# Description: Package Ovis v0.5.16 on herdr-core and run it as a systemd user service
# Scope: Home Manager
# Notes:
# - ovis-server is a Bun single-file dynamic ELF and relies on host programs.nix-ld (modules/system/nix/nix-ld.nix)
# ---

{ pkgs, ... }:
let
  version = "0.5.16";

  serverBin = pkgs.fetchurl {
    url = "https://github.com/devswha/ovis/releases/download/v${version}/ovis-server-linux-x64";
    hash = "sha256-sTmoFHS3LUcvCru8u5YAK07MqEn12c7chvvGg77cp00=";
  };

  distArchive = pkgs.fetchurl {
    url = "https://github.com/devswha/ovis/releases/download/v${version}/ovis-dist.tar.gz";
    hash = "sha256-cbywITER4M0CeAhfrb/8Dl9iwg8wXrA1MK3LgFx/rMs=";
  };

  ptySidecar = pkgs.fetchurl {
    url = "https://github.com/devswha/ovis/releases/download/v${version}/ovis-pty-sidecar-linux-x64";
    hash = "sha256-iz44pu9SLWFG02Ooj7XC6pKh9MmtnOTf43gTGSWD9/U=";
  };

  acpKeeper = pkgs.fetchurl {
    url = "https://github.com/devswha/ovis/releases/download/v${version}/ovis-acp-keeper-linux-x64";
    hash = "sha256-lAaru7qf5OBaORYuWvS5TS8ajqXw5dT96RyFLp1k/MY=";
  };

  # Bun single-file executable 禁止 strip / patchelf，否则内嵌资源索引会损坏
  ovisUnwrapped = pkgs.stdenvNoCC.mkDerivation {
    pname = "ovis-unwrapped";
    inherit version;
    dontUnpack = true;
    dontStrip = true;
    dontPatchELF = true;
    dontFixup = true;

    nativeBuildInputs = [ pkgs.gnutar pkgs.gzip ];

    installPhase = ''
      mkdir -p $out/libexec/ovis/dist
      install -m755 ${serverBin} $out/libexec/ovis/ovis-server
      install -m755 ${ptySidecar} $out/libexec/ovis/ovis-pty-sidecar
      install -m755 ${acpKeeper} $out/libexec/ovis/ovis-acp-keeper

      tmpdir=$(mktemp -d)
      tar -xzf ${distArchive} -C "$tmpdir"
      if [ -f "$tmpdir/dist/index.html" ]; then
        cp -r "$tmpdir/dist/." $out/libexec/ovis/dist/
      elif [ -f "$tmpdir/index.html" ]; then
        cp -r "$tmpdir/." $out/libexec/ovis/dist/
      else
        echo "Unexpected ovis-dist layout:" >&2
        find "$tmpdir" -maxdepth 3 >&2
        exit 1
      fi
    '';
  };

  ovis = pkgs.writeShellScriptBin "ovis" ''
    export PATH="$PATH:${pkgs.lib.makeBinPath [
      pkgs.herdr-core
      pkgs.git
      pkgs.openssh
      pkgs.curl
      pkgs.procps
      pkgs.coreutils
      pkgs.bash
    ]}"
    export OVIS_RUNTIME="''${OVIS_RUNTIME:-herdr-core}"
    export OVIS_HC_BIN="''${OVIS_HC_BIN:-${pkgs.herdr-core}/bin/hc}"
    export OVIS_PTY_SIDECAR_BIN="''${OVIS_PTY_SIDECAR_BIN:-${ovisUnwrapped}/libexec/ovis/ovis-pty-sidecar}"
    export OVIS_ACP_KEEPER_BIN="''${OVIS_ACP_KEEPER_BIN:-${ovisUnwrapped}/libexec/ovis/ovis-acp-keeper}"
    export HERDR_PLUGIN_CONFIG_DIR="''${HERDR_PLUGIN_CONFIG_DIR:-$HOME/.config/ovis}"
    export HERDR_PLUGIN_STATE_DIR="''${HERDR_PLUGIN_STATE_DIR:-$HOME/.local/state/ovis}"
    mkdir -p "$HERDR_PLUGIN_CONFIG_DIR" "$HERDR_PLUGIN_STATE_DIR"
    exec "${ovisUnwrapped}/libexec/ovis/ovis-server" plugin "$@"
  '';
in {
  home.packages = [ ovis ];

  systemd.user.services.ovis = {
    Unit = {
      Description = "Ovis companion server on herdr-core";
      After = [ "network-online.target" ];
    };

    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${ovis}/bin/ovis start";
      ExecStop = "${ovis}/bin/ovis stop";
      TimeoutStartSec = 120;
    };

    Install.WantedBy = [ "default.target" ];
  };
}
