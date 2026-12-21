# ---
# Module: Project Development Shells
# Description: Optional Flutter SDK and Linux virtual machine test environments
# Scope: Warden devShells
# ---

{ pkgs }:
let
  inherit (pkgs) lib;
  guestRuntimeDeps = with pkgs; [
    bash
    busybox
    coreutils
    util-linux
    gnugrep
    gnused
    iproute2
    kmod
    kbd
    shadow
    socat
    systemd
  ];

  guestRuntimePath = lib.makeBinPath guestRuntimeDeps;

  virtme-ng = pkgs.python3Packages.buildPythonApplication rec {
    pname = "virtme-ng";
    version = "1.42";
    pyproject = true;

    src = pkgs.fetchFromGitHub {
      owner = "arighi";
      repo = "virtme-ng";
      rev = "v${version}";
      hash = "sha256-GcsX51DC4W79HGD7DRLt1ZlubNul9zi/SJVnzUN40Ok=";
    };

    patches = [ ./virtme-ng-nixos-init.patch ];

    # The guest runs this script as PID 1 and NixOS has no /bin/bash.
    # /nix/store remains visible in virtme-ng's copy-on-write host root.
    postPatch = ''
      substituteInPlace virtme/guest/virtme-init \
        --replace-fail '#!/usr/bin/env bash' '#!${pkgs.bash}/bin/bash'
      substituteInPlace virtme/guest/virtme-init \
        --replace-fail '@guestRuntimePath@' '${guestRuntimePath}'
    '';

    build-system = with pkgs.python3Packages; [
      argparse-manpage
      setuptools
    ];

    dependencies = with pkgs.python3Packages; [
      argcomplete
      requests
    ];

    doCheck = false;
  };
in
{
  flutter = pkgs.mkShellNoCC {
    packages = [ pkgs.flutter ];
    FLUTTER_ROOT = "${pkgs.flutter}";
  };

  kernel-vm = pkgs.mkShellNoCC {
    packages = with pkgs; [ qemu virtme-ng virtiofsd ];
  };
}
