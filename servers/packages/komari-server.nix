# ---
# Module: Komari Server Package
# Description: Package the pinned Komari monitoring server release for x86_64 Linux
# Scope: System
# ---
{
  fetchurl,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "komari-server";
  version = "1.1.9";

  src = fetchurl {
    url = "https://github.com/komari-monitor/komari/releases/download/${finalAttrs.version}/komari-linux-amd64";
    hash = "sha256-jk9L0zorHLnEwGt4MlXPZJJ3eRA/JugpRlZZShZRXR8=";
  };

  dontUnpack = true;
  dontPatchELF = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/komari"
    runHook postInstall
  '';

  meta = {
    description = "Self-hosted server monitoring tool";
    homepage = "https://github.com/komari-monitor/komari";
    license = lib.licenses.mit;
    mainProgram = "komari";
    platforms = [ "x86_64-linux" ];
  };
})
