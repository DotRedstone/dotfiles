# ---
# Module: BedrockOnLinux
# Description: Minecraft Bedrock Edition (Windows GDK) launcher via WineGDK/GDK-Proton
# Scope: Home Manager
# ---

{ inputs, lib, pkgs, ... }:
let
  source = inputs.bedrock-on-linux;
  entry = source + "/flake.nix";
  # 仅在启动器的独立 nixpkgs 导入中映射旧目标名，保持 Windows 辅助程序使用 MSVCRT。
  flake = builtins.scopedImport {
    import = path:
      if toString path != toString source.inputs.nixpkgs then builtins.import path
      else args:
        let upstream = builtins.import path args;
        in upstream // {
          pkgsCross = upstream.pkgsCross // { mingwW64 = upstream.pkgsCross.mingw-msvcrt-x86_64; };
        };
  } entry;
  launcher =
    if lib.hasInfix "pkgsCross.mingwW64" (builtins.readFile entry)
    then flake.outputs (source.inputs // { self = source; })
    else source;
in {
  home.packages = [ launcher.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
