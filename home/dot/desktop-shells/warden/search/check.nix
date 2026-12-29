# ---
# Module: Warden Search Checks
# Description: 使用锁定的 Home Manager 在合成账户上求值检索选项。
# Scope: Script
# ---

let
  inputs = (builtins.getFlake (toString ../../../../..)).inputs;
  pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
  evaluate = settings: (inputs.home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ./search.nix
      {
        home = {
          username = "sample";
          homeDirectory = "/home/sample";
          stateVersion = "24.11";
        };
        warden.search = settings;
      }
    ];
  }).config;
  disabled = evaluate { };
  enabled = evaluate { enable = true; directories = [ "Study/计算机网络" "Local Notes" ]; };
  rejected = directories: !(builtins.tryEval
    (evaluate { enable = true; inherit directories; }).warden.search.enable).success;
  names = cfg: map (p: p.name) cfg.home.packages;
in
assert !(disabled.systemd.user.services ? warden-search);
assert !(builtins.elem "dsearch" (names disabled));
assert builtins.elem "dsearch" (names enabled);
assert !(builtins.elem pkgs.dux-search.name (names enabled));
assert builtins.all rejected [
  [ ] [ "" ] [ "." ] [ "a/.." ] [ "/tmp" ] [ "a//b" ] [ ".ssh" ] [ "a" "a/b" ] [ "a" "a" ]
];
{
  dsearch = pkgs.lib.getExe pkgs.dux-search;
  python = "${pkgs.python3}/bin/python3";
  service = enabled.systemd.user.services.warden-search.Service;
}
