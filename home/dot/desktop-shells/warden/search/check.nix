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
        systemd.user.services.dms.Service = {
          ExecStart = "/bin/false";
          Environment = [ "QS_DISABLE_CRASH_HANDLER=1" ];
        };
      }
    ];
  }).config;
  disabled = evaluate { };
  enabled = evaluate { enable = true; directories = [ "课程 A" "课程 B" ]; };
  rejected = directories: !(builtins.tryEval
    (evaluate { enable = true; inherit directories; }).warden.search.enable).success;
  names = cfg: map (p: p.name) cfg.home.packages;
  env = cfg: cfg.systemd.user.services.dms.Service.Environment;
  client = builtins.head (builtins.filter (p: p.name == "dsearch") enabled.home.packages);
in
assert !(disabled.systemd.user.services ? warden-search);
assert !(builtins.elem "dsearch" (names disabled));
assert env disabled == [ "QS_DISABLE_CRASH_HANDLER=1" ];
assert builtins.elem "QS_DISABLE_CRASH_HANDLER=1" (env enabled);
assert builtins.elem "WARDEN_DSEARCH=${client}/bin/dsearch" (env enabled);
assert builtins.elem "dsearch" (names enabled);
assert !(builtins.elem pkgs.dux-search.name (names enabled));
assert builtins.all rejected [
  [ ] [ "" ] [ "." ] [ "a/.." ] [ "/tmp" ] [ "a//b" ] [ ".ssh" ] [ "a" "a/b" ] [ "a" "a" ]
];
{
  dsearch = pkgs.lib.getExe pkgs.dux-search;
  python = "${pkgs.python3}/bin/python3";
  clientScript = client.text;
  service = enabled.systemd.user.services.warden-search.Service;
}
