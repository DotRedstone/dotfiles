# ---
# Module: CCode CLI
# Description: Package @ccode-si/cli v1.12.8 native Linux binary for Home Manager
# Scope: Home Manager
# Notes:
# - ccode 是 Bun 单文件动态链接 ELF，禁止 strip / patchelf，运行时依赖宿主机 programs.nix-ld (modules/system/nix/nix-ld.nix)。
# ---

{ pkgs, ... }:
let
  version = "1.12.8";

  ccodeTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/@ccode-si/cli-linux-x64/-/cli-linux-x64-${version}.tgz";
    hash = "sha512-0kaAod9jOQzijsMfnuNHGhFpocRxf9MYbD9lWG/RHix4QEx2W9DvK97s5nyQrg8+B/SubYeyIjlNn2E6kL05OQ==";
  };

  # Bun single-file executable 禁止 strip / patchelf，否则内嵌资源索引会损坏
  ccode = pkgs.stdenvNoCC.mkDerivation {
    pname = "ccode";
    inherit version;
    dontUnpack = true;
    dontStrip = true;
    dontPatchELF = true;
    dontFixup = true;

    nativeBuildInputs = [ pkgs.gnutar pkgs.gzip ];

    installPhase = ''
      tmpdir=$(mktemp -d)
      tar -xzf ${ccodeTarball} -C "$tmpdir"
      install -Dm755 "$tmpdir/package/bin/ccode" "$out/bin/ccode"
      install -Dm644 "$tmpdir/package/LICENSE" "$out/share/licenses/ccode/LICENSE"
      install -Dm644 "$tmpdir/package/THIRD_PARTY_NOTICES.txt" "$out/share/licenses/ccode/THIRD_PARTY_NOTICES.txt"
    '';

    meta = {
      description = "CCode terminal coding agent CLI";
      homepage = "https://ccode.si";
      mainProgram = "ccode";
    };
  };
in
{
  home.packages = [
    ccode
  ];
}
