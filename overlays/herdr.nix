# ---
# Module: Herdr Overlay
# Description: Override herdr-core and herdr-desktop with latest upstream source builds
# Scope: Flake
# ---

final: prev: {
  herdr-core = final.callPackage ../pkgs/herdr-core/package.nix { };
  herdr-desktop = final.callPackage ../pkgs/herdr-desktop/package.nix {
    inherit (final) herdr-core;
  };
}
