# ---
# Module: Fish Shell Configuration
# Description: Interactive shell settings, abbreviations, and plugins
# Scope: Home Manager
# ---

{ pkgs, lib, ... }:
let
  privateHosts = [ "conduit" "hopper" ];
  hosts = privateHosts ++ [ "repeater" ];
  hostNames = lib.concatStringsSep " " hosts;
  deployment = ''
    if not set -q argv[1]; or not contains -- "$argv[1]" ${hostNames}
        echo "用法: <命令> <${hostNames}> [--switch] [额外参数]" >&2
        return 2
    end
    set -l host $argv[1]
    set -e argv[1]
    set -l action test
    if test "$argv[1]" = --switch
        set action switch
        set -e argv[1]
    end

    set -l flake "$HOME/.dotfiles/servers"
    if contains -- "$host" ${lib.concatStringsSep " " privateHosts}
        if not set -q DOTFILES_SERVER_OVERLAY; or not string match -q '/*' -- "$DOTFILES_SERVER_OVERLAY"
            echo "请将 DOTFILES_SERVER_OVERLAY 设为私有 overlay 的绝对路径" >&2
            return 2
        end
        set flake "$DOTFILES_SERVER_OVERLAY"
    end
    if not test -f "$flake/flake.nix"
        echo "找不到 $flake/flake.nix" >&2
        return 2
    end
    echo "==> $action $host ($flake)"
  '';
in {
  programs.fish = {
    enable = true;

    # [Plugins]
    plugins = [
      { name = "autopair"; src = pkgs.fishPlugins.autopair.src; }
      {
        name = "done";
        # Ghostty 创建 Shell 时窗口可能尚未映射。命令开始时仍由 done 记录实际焦点。
        src = pkgs.runCommand "fish-done-niri" { } ''
          cp -R ${pkgs.fishPlugins.done.src} "$out"
          chmod u+w "$out/conf.d" "$out/conf.d/done.fish"
          substituteInPlace "$out/conf.d/done.fish" \
            --replace-fail 'and count (__done_get_focused_window_id) >/dev/null' \
              'and begin
              test "$TERM_PROGRAM" = ghostty; and test -S "$NIRI_SOCKET"; and command -sq niri; and command -sq jq
              or count (__done_get_focused_window_id) >/dev/null
          end'
        '';
      }
      { name = "colored-man-pages"; src = pkgs.fishPlugins.colored-man-pages.src; }
    ];

    # [Interactive Init]
    interactiveShellInit = ''
      set -g fish_greeting
      set -q NH_FLAKE; or set -gx NH_FLAKE "$HOME/.dotfiles"
      set -q NH_ROM; or set -gx NH_ROM 1
      fish_vi_key_bindings
      bind -M insert -m default jk backward-char repaint-mode

      # [Server Deployment Completions]
      for cmd in deploy-server rebuild-server
          complete -c $cmd -f
          complete -c $cmd -n __fish_is_first_arg -a "${hostNames}" -d "受管服务器（默认 test，临时激活）"
          # 部署函数只在主机名后的第一个位置解析 --switch。
          complete -c $cmd -n 'test (count (commandline -pxc)) -eq 2; and contains -- (commandline -pxc)[2] ${hostNames}' \
              -a "--switch" -d "持久切换远端配置"
      end
    '';

    # [Functions]
    functions = {
      deploy-server = {
        description = "使用 nh 部署到远端，默认临时激活";
        body = deployment + ''
          nh os $action "path:$flake" -H $host \
              --target-host "dot@$host" --build-host "dot@$host" \
              -d never -e passwordless $argv
        '';
      };

      rebuild-server = {
        description = "使用 nixos-rebuild 部署到远端，默认临时激活";
        body = deployment + ''
          nixos-rebuild $action --flake "path:$flake#$host" \
              --target-host "dot@$host" --build-host "dot@$host" \
              --elevate sudo $argv
        '';
      };
    };

    # [Abbreviations]
    shellAbbrs = builtins.listToAttrs (map (host: {
      name = "nrs-${host}";
      value = "deploy-server ${host}";
    }) hosts) // {
      # --- Search & Help ---
      ns   = "nix search nixpkgs";
      nd = {
        setCursor = true;
        expansion = "nix develop % --command fish";
      };
      tl   = "tldr";

      # --- Git Operations ---
      # Status
      gst   = "git status";
      gss   = "git status --short";

      # Add
      ga    = "git add";
      gaa   = "git add -A";
      gap   = "git add -p";

      # Commit
      gcm   = "git commit -m";
      gca   = "git commit --amend";
      gcan  = "git commit --amend --no-edit";

      # Diff
      gd    = "git diff";
      gds   = "git diff --staged";
      gdt   = "git -c diff.external=difft diff";
      gdts  = "git -c diff.external=difft diff --staged";

      # Branch
      gb    = "git branch";
      gba   = "git branch -a";
      gbd   = "git branch -d";
      gbD   = "git branch -D";

      # Switch
      gsw   = "git switch";
      gsc   = "git switch -c";

      # Fetch / Pull / Push
      gf    = "git fetch";
      gfa   = "git fetch --all --prune";
      gpl   = "git pull --ff-only";
      gps   = "git push";
      gpsu  = "git push -u origin HEAD";
      gpf   = "git push --force-with-lease";

      # Rebase / Merge
      grb   = "git rebase";
      grbi  = "git rebase -i";
      grbc  = "git rebase --continue";
      grba  = "git rebase --abort";
      gm    = "git merge";

      # Stash
      gsta  = "git stash push";
      gstaa = "git stash push -u";
      gstl  = "git stash list";
      gstp  = "git stash pop";

      # Log
      gl    = "git log --oneline --graph --decorate";
      gla   = "git log --oneline --graph --decorate --all";
      gls   = "git log --stat";

      # Undo
      git-uncommit = "git reset --soft HEAD~1";

      # --- NixOS Management (nh/nrs) ---
      nrs    = "warden-build nh os switch -H warden ~/.dotfiles";
      nrb    = "warden-build nh os boot -H warden ~/.dotfiles";
      nsl    = "sudo nix-env -p /nix/var/nix/profiles/system --list-generations";
      nsd    = "sudo nix-env -p /nix/var/nix/profiles/system --delete-generations";
      nclean = "nh clean all --keep 5";
      nconf  = "cd ~/.dotfiles && nvim";

      # --- Server Deployment (nh) ---
      nrss        = "deploy-server";

      # --- Home Manager (nh/hms) ---
      # 与人工和代理部署共用锁，避免后台服务继承锁描述符。
      hms = ''warden-build flock --nonblock --close "$XDG_RUNTIME_DIR/warden-desktop-deploy.lock" nh home switch ~/.dotfiles'';
      hml = "home-manager generations";
      hm-expire-old = "home-manager expire-generations \"-0 days\"";

      # --- Zellij ---
      zn  = "zellij --new-session-with-layout";
      zs  = "zellij attach --create";
      za  = "zellij attach";
      zl  = "zellij list-sessions";
      zk  = "zellij kill-session";
      z-kill-all = "zellij kill-all-sessions";
      zd  = "zellij delete-session";
      z-delete-all = "zellij delete-all-sessions";

      # --- Btrfs Maintenance ---
      bmt = "sudo mount /dev/nvme0n1p5 /mnt -o subvolid=5";
      bsl = "sudo btrfs subvolume list /";
      btrfs-delete-tree = "sudo btrfs subvolume delete --recursive";
      bq  = "sudo btrfs qgroup show -re --human-readable /";
      bqr = "sudo btrfs quota rescan /";
    };
  };
}
