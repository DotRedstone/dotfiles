# ---
# Module: Coding2API Package
# Description: Build RobbsLuo/Coding2API multi-provider gateway and web frontend from source
# Scope: System
# ---
{
  fetchFromGitHub,
  fetchPnpmDeps,
  lib,
  nodejs,
  pnpm_10,
  pnpmConfigHook,
  python3Packages,
  stdenv,
}:
let
  version = "0.14.1-unstable-2026-11-21";
  src = fetchFromGitHub {
    owner = "RobbsLuo";
    repo = "Coding2API";
    rev = "22f072bcb6e17b9bc568f11cd90d843d9572ad3d";
    hash = "sha256-/xoukUFL7MiwfMoBw0l5NPmo67BBsicoN6DA/lb+YBo=";
  };

  web = stdenv.mkDerivation {
    pname = "coding2api-web";
    inherit version src;
    sourceRoot = "${src.name}/web";

    pnpmDeps = fetchPnpmDeps {
      pname = "coding2api-web";
      inherit version src;
      sourceRoot = "${src.name}/web";
      pnpm = pnpm_10;
      fetcherVersion = 3;
      hash = "sha256-PKqEpaMhEEVJyxJ7zkkSGkddB18ql8RklWTaUBlMwFg=";
    };

    nativeBuildInputs = [
      nodejs
      pnpmConfigHook
      pnpm_10
    ];

    buildPhase = ''
      runHook preBuild
      pnpm build
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r dist "$out/dist"
      runHook postInstall
    '';
  };
in
python3Packages.buildPythonApplication {
  pname = "coding2api";
  inherit version src;
  pyproject = true;

  build-system = with python3Packages; [
    hatchling
  ];

  dependencies = with python3Packages; [
    cryptography
    defusedxml
    fastapi
    httpx
    itsdangerous
    pydantic-settings
    socksio
    uvicorn
  ];

  doCheck = false;

  postInstall = ''
    mkdir -p "$out/share/coding2api/web"
    cp -r "${web}/dist" "$out/share/coding2api/web/dist"
  '';

  meta = with lib; {
    description = "Multi-provider AI coding gateway with OpenAI/Anthropic compatible API and quota panel";
    homepage = "https://github.com/RobbsLuo/Coding2API";
    mainProgram = "coding2api";
    platforms = [ "x86_64-linux" ];
  };
}
