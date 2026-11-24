# ---
# Module: EasyTier 2.4.5 Package
# Description: Package the migration-pinned EasyTier release for x86_64 Linux
# Scope: System
# ---
{
  fetchurl,
  lib,
  stdenvNoCC,
  unzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "easytier";
  version = "2.4.5";

  src = fetchurl {
    url = "https://github.com/EasyTier/EasyTier/releases/download/v${finalAttrs.version}/easytier-linux-x86_64-v${finalAttrs.version}.zip";
    hash = "sha256-0z0f5uBvrmFVynpuohRlfejSnE7dXhb7UfEovvKdOuw=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = "easytier-linux-x86_64";
  dontPatchELF = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    for program in easytier-cli easytier-core easytier-web easytier-web-embed; do
      install -Dm755 "$program" "$out/bin/$program"
    done

    runHook postInstall
  '';

  meta = {
    description = "Simple, decentralized mesh VPN with WireGuard support";
    homepage = "https://easytier.cn";
    license = lib.licenses.lgpl3Only;
    mainProgram = "easytier-core";
    platforms = [ "x86_64-linux" ];
  };
})
