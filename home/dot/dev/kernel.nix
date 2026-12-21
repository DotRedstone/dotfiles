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
    # gcc、make、gdb 和 Python 由同级开发模块提供，归档与文件工具由 cli-tools 提供。
    binutils
    bc
    flex
    bison
    perl
    kernelPkgConfig
    openssl
    openssl.dev
    elfutils
    elfutils.dev
    ncurses
    ncurses.dev
    pahole
    cpio
    zstd
    gzip
    bzip2
    dtc

    # [Kernel modules & networking]
    kmod
    iproute2

    # [Kernel Diagnostics]
    perf
    trace-cmd
    strace
  ];

  # pkg-config is intentionally scoped to the headers required for kernel builds.
  home.sessionVariables.PKG_CONFIG_PATH = pkgConfigPath;
}
