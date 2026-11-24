# ---
# Module: Komari Agent Package
# Description: Package the pinned Komari monitoring agent release for x86_64 Linux
# Scope: System
# ---
{
  fetchurl,
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "komari-agent";
  version = "1.2.60";

  src = fetchurl {
    url = "https://github.com/komari-monitor/komari-agent/releases/download/${finalAttrs.version}/komari-agent-linux-amd64";
    hash = "sha256-ETrxEqkUuRjzFfps06mOjA+TKQD3dsTEErKnlHcYCFk=";
  };

  dontUnpack = true;
  dontPatchELF = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/komari-agent"
    runHook postInstall
  '';

  meta = {
    description = "Host metrics agent for Komari";
    homepage = "https://github.com/komari-monitor/komari-agent";
    license = lib.licenses.mit;
    mainProgram = "komari-agent";
    platforms = [ "x86_64-linux" ];
  };
})
