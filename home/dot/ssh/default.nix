# ---
# Module: SSH Client
# Description: Self-contained SSH module with Sops-encrypted hostnames
# Scope: Home Manager
# ---

{ config, inputs, lib, pkgs, ... }: {
  imports = [ inputs.sops-nix.homeManagerModules.sops ];

  sops = {
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
    defaultSopsFile = ../../../secrets.yaml;

    secrets = {
      "vps/beacon"   = {};
      "vps/conduit"  = {};
      "vps/hopper"   = {};
      "vps/repeater" = {};
    };

    templates."ssh-config".content = ''
      Host beacon
        HostName ${config.sops.placeholder."vps/beacon"}
        User dot

      Host conduit
        HostName ${config.sops.placeholder."vps/conduit"}
        User dot

      Host hopper
        HostName ${config.sops.placeholder."vps/hopper"}
        User dot
        ServerAliveInterval 30
        ServerAliveCountMax 5
        ControlMaster auto
        ControlPath ~/.ssh/sockets/%r@%h:%p
        ControlPersist 1h
        TCPKeepAlive yes
        IPQoS throughput

      Host repeater
        HostName ${config.sops.placeholder."vps/repeater"}
        User dot
    '';
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    settings = {
      "*" = {
        ServerAliveInterval = 60;
      };

      horizon = {
        HostName = "10.8.0.250";
        User = "dawn";
        Port = 520;
      };
    };

    # [Redstone Link]
    extraConfig = ''
      Include ${config.sops.templates."ssh-config".path}

      # 仅在 Ghostty 下为 SSH 指定通用终端类型，兼容缺少专用 terminfo 的远端。
      Match exec "test \"$TERM\" = xterm-ghostty"
          SetEnv TERM=xterm-256color
    '';
  };

  # 部分 SSH 客户端拒绝指向 Nix store 的配置；每次激活后将生成的
  # 配置原子替换为用户所有的 0600 普通文件，保留 SOPS Include。
  home.file.".ssh/config".force = true;
  home.activation.sshConfigPermissions = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    target="$HOME/.ssh/config"
    if [ -L "$target" ] && [ -z "''${DRY_RUN_CMD:-}" ]; then
      tmp="$(${pkgs.coreutils}/bin/mktemp "$target.XXXXXX")"
      ${pkgs.coreutils}/bin/install -m 0600 "$target" "$tmp"
      ${pkgs.coreutils}/bin/mv -T "$tmp" "$target"
    fi
  '';
  home.file.".ssh/sockets/.keep".text = "";
}
