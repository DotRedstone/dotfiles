# ---
# Module: Linux Kernel Research
# Description: Kernel build and debugging tools for local research
# Scope: Home Manager
# ---

{ lib, pkgs, ... }:
let
  pkgConfigDeps = with pkgs; [
    openssl.dev
    elfutils.dev
    ncurses.dev
  ];

  pkgConfigPath = lib.makeSearchPath "lib/pkgconfig" pkgConfigDeps;

  kernelPkgConfig = pkgs.symlinkJoin {
    name = "kernel-pkg-config";
    paths = [ pkgs.pkg-config ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/pkg-config" \
        --prefix PKG_CONFIG_PATH : "${pkgConfigPath}"
    '';
  };
in
{
  home.packages = with pkgs; [
    # [Kernel Build]
    gcc
    binutils
    gnumake
    bc
    flex
    bison
    perl
    python3
    kernelPkgConfig
    openssl
    openssl.dev
    elfutils
    elfutils.dev
    ncurses
    ncurses.dev
    pahole
    cpio
    rsync
    zstd
    xz
    gzip
    bzip2
    file
    dtc

    # [Kernel modules & networking]
    kmod
    iproute2

    # [Kernel Diagnostics]
    perf
    gdb
    trace-cmd
    strace
  ];

  # pkg-config is intentionally scoped to the headers required for kernel builds.
  home.sessionVariables.PKG_CONFIG_PATH = pkgConfigPath;
}
