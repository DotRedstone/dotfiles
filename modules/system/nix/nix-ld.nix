# ---
# Module: Dynamic Linker Compatibility
# Description: Enable nix-ld with common shared libraries for prebuilt Linux binaries such as Ovis
# Scope: System
# ---

{ pkgs, ... }: {
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc.lib
      zlib
      openssl
      curl
      glib
      icu
      nss
      nspr
      expat
      libxcrypt-legacy
    ];
  };
}
