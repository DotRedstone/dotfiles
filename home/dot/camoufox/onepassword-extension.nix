# ---
# Module: Camoufox Extension - 1Password
# Description: Package the official Mozilla-signed 1Password Firefox XPI for Camoufox profiles
# Scope: Home Manager
# ---

{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  addonId = "{d634138d-c276-4fc8-924b-40a0ea21d284}";
  version = "8.12.46.29";

  xpi = fetchurl {
    url = "https://addons.mozilla.org/firefox/downloads/file/5266358/1password_x_password_manager-${version}.xpi";
    # Mozilla AMO rejects curl's default User-Agent with HTTP 406.
    curlOptsList = [ "-A" "Mozilla/5.0" ];
    hash = "sha256-wQQm1/CRpRjsbJMVJAnJmi1EVE5IeniEwAwrNt9CwTQ=";
  };
in
stdenvNoCC.mkDerivation {
  pname = "camoufox-1password-extension";
  inherit version;

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp "${xpi}" "$out/${addonId}.xpi"
    runHook postInstall
  '';

  passthru = {
    inherit addonId;
    xpiName = "${addonId}.xpi";
  };

  meta = {
    description = "Official 1Password browser extension XPI for Camoufox";
    homepage = "https://addons.mozilla.org/firefox/addon/1password-x-password-manager/";
    platforms = lib.platforms.all;
  };
}
