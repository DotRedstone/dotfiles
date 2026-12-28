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
      { name = "done"; src = pkgs.fishPlugins.done.src; }
      { name = "colored-man-pages"; src = pkgs.fishPlugins.colored-man-pages.src; }
    ];

    # [Interactive Init]
    interactiveShellInit = ''
      set -g fish_greeting
      fish_vi_key_bindings
      # [Environment Variables]
      set -gx NH_ROM 1     # Enable pretty output for NH
      set -gx NH_FLAKE /home/dot/.dotfiles # Standard flake for NH
      set -gx NH_SEARCH_CHANNEL nixpkgs-unstable # Try to fix nh search
      
      # FZF with Bat preview
      set -gx FZF_DEFAULT_OPTS "--height 40% --layout=reverse --border --preview 'bat --style=numbers --color=always --line-range :500 {}'"

      # Custom bind: jk to escape insert mode
      bind -M insert jk "set fish_bind_mode default; commandline -f backward-char force-repaint"

      # [Server Deployment Completions]
      complete -c deploy-server -f -a "${hostNames}" -d "受管服务器"
      complete -c rebuild-server -f -a "${hostNames}" -d "受管服务器"
    '';

    # [Functions]
    functions = {
      deploy-server = {
        description = "Deploy configuration to remote server using nh";
        body = deployment + ''
          nh os $action "path:$flake" -H $host \
              --target-host "dot@$host" --build-host "dot@$host" \
              -d never -e passwordless $argv
        '';
      };

      rebuild-server = {
        description = "Deploy configuration to remote server using nixos-rebuild";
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
      # --- Modern Replacements ---
      ns   = "nix search nixpkgs";
      cat  = "bat --paging=never --color=never --decorations=never";
      grep = "rg";
      df   = "duf";
      curl = "xh";
      tl   = "tldr";
      ds   = "dust";

      # --- Eza (ls enhancements) ---
      ls = "eza --icons --group-directories-first";
      ll = "eza -l --icons --group-directories-first --git";
      la = "eza -la --icons --group-directories-first --git";
      lt = "eza --tree --icons";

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
      gundo = "git reset --soft HEAD~1";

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
      hms = "warden-build nh home switch ~/.dotfiles";
      hml = "home-manager generations";
      hme = "home-manager expire-generations \"-0 days\"";

      # --- Zellij ---
      zn  = "zellij --new-session-with-layout";
      za  = "zellij attach";
      zl  = "zellij list-sessions";
      zk  = "zellij kill-session";
      zka = "zellij kill-all-sessions";
      zd  = "zellij delete-session";
      zda = "zellij delete-all-sessions";

      # --- Btrfs Maintenance ---
      bmt = "sudo mount /dev/nvme0n1p5 /mnt -o subvolid=5";
      bsl = "sudo btrfs subvolume list /";
      bsd = "sudo btrfs subvolume delete --recursive";
      bq  = "sudo btrfs qgroup show -re --human-readable /";
      bqr = "sudo btrfs quota rescan /";
    };
  };
}
