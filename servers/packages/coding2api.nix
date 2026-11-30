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
  version = "0.14.3";
  src = fetchFromGitHub {
    owner = "RobbsLuo";
    repo = "Coding2API";
    rev = "ba9fc6e86fbb0fc80cef393e6ee4e62b90ff55df";
    hash = "sha256-vuJbcDP4oAbiaeoubp3e5vRW6/8+MhxmGrV/sdXqoP8=";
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
      hash = "sha256-i+PTI0MrixE2lZCf+PlTKbBqR5CyAbJk1uCqZALIxkg=";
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

  # 上游修复线程退出后的 SQLite 连接回收后移除此补丁。
  patches = [ ./coding2api/reap-exited-thread-connections.patch ];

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
