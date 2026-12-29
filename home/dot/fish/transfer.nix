# ---
# Module: Fish Remote Files
# Description: 用 SSH 别名选择远程目录和收发文件
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  # 只提取声明中的单个 Host 别名，不在 Shell 启动或补全时解析私有配置。
  aliases = lib.unique (lib.filter (name: builtins.match "[A-Za-z0-9][A-Za-z0-9._-]*" name != null)
    (builtins.attrNames config.programs.ssh.settings
      ++ lib.concatMap (line:
        let match = builtins.match "[[:space:]]*Host[[:space:]]+([^[:space:]]+)" line;
        in lib.optionals (match != null) match
      ) (lib.splitString "\n" config.sops.templates."ssh-config".content)));
  browser = pkgs.writeShellApplication {
    name = "warden-remote-files";
    runtimeInputs = [ pkgs.sshfs pkgs.coreutils ];
    text = builtins.readFile ../../../pkgs/warden-remote/browse.sh;
  };
  commands = [ "yr" "send" "pull" ];
in
{
  programs.fish.functions = {
    __warden_remote_hosts.body = ''
      printf '%s\n' ${lib.escapeShellArgs aliases}
    '';

    __warden_remote_host.body = ''
      if not set -q argv[1]
          __warden_remote_hosts | fzf --no-multi --prompt=(__warden_prompt 远程主机)
          return
      end
      if not string match -rq '^(?:[a-zA-Z0-9_][a-zA-Z0-9_.-]*@)?[a-zA-Z0-9][a-zA-Z0-9_.-]*$' -- "$argv[1]"
          echo "请使用 SSH 别名、主机名或 user@host。端口在 SSH 配置中指定。" >&2
          return 2
      end
      printf '%s\n' "$argv[1]"
    '';

    yr = {
      description = "用 Yazi 或 Dolphin 双栏浏览本地和远程目录";
      body = ''
        argparse 'h/help' 'g/gui' -- $argv; or return 2
        if set -q _flag_help; or set -q argv[3]; or begin
            set -q _flag_gui; and set -q argv[2]
        end
            echo 'yr [主机 [远程目录]]    yr --gui [主机]'
            set -q _flag_help; and return 0
            return 2
        end
        set -l host (__warden_remote_host $argv[1]); or return
        test -n "$host"; or return 1
        if set -q _flag_gui
            command dolphin --split "$PWD" "sftp://$host"
        else
            ${lib.getExe browser} "$host" $argv[2]
        end
      '';
    };

    __warden_transfer.body = ''
      set -l action $argv[1]
      set -e argv[1]
      argparse -s 'h/help' 'n/dry-run' 'f/replace' -- $argv; or return 2
      if set -q _flag_help; or not set -q argv[1]; or set -q argv[4]
          echo "$action [--dry-run] [--replace] [主机] 源路径 [目标目录]"
          echo '只给源路径时选择主机。默认跳过同名文件，源目录末尾加 / 只传内容。'
          set -q _flag_help; and return 0
          return 2
      end
      set -l host
      if set -q argv[2]
          set host (__warden_remote_host "$argv[1]"); or return
          set -e argv[1]
      else
          set host (__warden_remote_host); or return
      end
      test -n "$host"; and test -n "$argv[1]"; or return 2
      set -l src "$argv[1]"
      set -l dest ./
      if set -q argv[2]
          test -n "$argv[2]"; or return 2
          set dest "$argv[2]/"
      end
      # 相对路径加 ./，避免文件名中的冒号被当成主机名或 rsync 守护进程语法。
      string match -q '/*' -- "$src"; or set src "./$src"
      string match -q '/*' -- "$dest"; or set dest "./$dest"
      if test "$action" = send
          set dest "$host:$dest"
      else
          set src "$host:$src"
      end
      set -l opts -rtsh --partial-dir=.rsync-partial --info=progress2,skip
      set -q _flag_replace; or set -a opts --ignore-existing
      set -q _flag_dry_run; and set -a opts --dry-run --itemize-changes
      command rsync $opts -- "$src" "$dest"
    '';

    send = { description = "上传文件或目录"; body = "__warden_transfer send $argv"; };
    pull = { description = "下载文件或目录"; body = "__warden_transfer pull $argv"; };
  };

  xdg.configFile = lib.genAttrs (map (name: "fish/completions/${name}.fish") commands)
    (file:
      let name = lib.removeSuffix ".fish" (baseNameOf file);
      in { text = ''
        complete -c ${name} -s h -l help -d 显示用法
        complete -c ${name} -n '__fish_is_first_token' -a '(__warden_remote_hosts)' -d SSH
      '' + (if name == "yr" then ''
        complete -c yr -f -s g -l gui -d 用Dolphin打开
      '' else ''
        complete -c ${name} -s n -l dry-run -d 仅预览
        complete -c ${name} -s f -l replace -d 允许更新同名文件
      ''); });
}
