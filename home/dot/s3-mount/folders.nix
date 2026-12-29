# ---
# Module: Warden Drive Folders
# Description: 管理资料目录的 Google Drive 挂载和单向归档
# Scope: Home Manager
# Notes:
# - Pictures 和 Documents 的底层为持久化绑定挂载。只允许在已确认的空目录上挂载 Drive。
# ---
{ config, lib, pkgs, ... }:
let
  source = config.sops.templates."rclone-gdrive.conf".path;
  folders = { Backups = 58; };
  job = name: "warden-sync-${name}";
  dependencies = [ "sops-nix.service" "network-online.target" ];
  writeCache = "--vfs-cache-mode writes --vfs-cache-max-age 1m --vfs-cache-poll-interval 30s";
  fileCache = "--vfs-cache-mode full --vfs-cache-max-size 4G --vfs-cache-max-age 24h";
  mount = folder: cacheFlags:
    let
      unit = "warden-${lib.toLower folder}";
      remote = if folder == "Documents" then "\"\${remote[@]}\"" else "warden-drive,root_folder_id=root:${folder}";
      localLinks = lib.optionalString (folder == "Documents") ''
        # 只读层仅提供本地入口，普通新文件只写入 Drive。不要遍历或同步本地工作区。
        local_root="$HOME/Local/Documents"
        links="$RUNTIME_DIRECTORY/links"
        mkdir -p "$links" "$local_root/Codex" "$local_root/Local" "$local_root/网络与代理配置"
        for name in Codex Local 网络与代理配置 antigravity 'WPS Cloud Files' FlowRime-IME-reference \
            HelloDemo HelloDemo2 SpringBootServletFilterLab Springboot-jdbc .obsidian .trash .Trash-1000; do
          if [[ -d "$local_root/$name" ]]; then
            printf '%s' "$local_root/$name" > "$links/$name.rclonelink"
          fi
        done
        remote=(:union: --union-upstreams "$links:ro warden-drive,root_folder_id=root:Documents"
                --union-create-policy ff --vfs-links)
      '';
      launcher = pkgs.writeShellApplication {
        name = unit;
        runtimeInputs = [ pkgs.util-linux pkgs.coreutils ];
        text = ''
          dest="$HOME/${folder}"
          ${lib.removeSuffix "\n" (if lib.elem folder [ "Pictures" "Documents" ] then ''
            # 拒绝覆盖其他文件系统，或遮住离线期间写入的本地文件。
            [[ ! -L "$dest" && "$dest" -ef "/persist$dest" ]]
            [[ "$(findmnt -n -M "$dest" -o FSTYPE)" == btrfs ]]
            shopt -s dotglob nullglob
            entries=("$dest"/*)
            if (( ''${#entries[@]} )); then
              echo "${folder} contains local files. Refusing to mount over them." >&2
              exit 1
            fi
          '' else ''
            if [[ -L "$dest" ]] || mountpoint -q "$dest"; then exit 1; fi
            mkdir -p "$dest"
          '')}
          install -m 0600 "${source}" "$RUNTIME_DIRECTORY/drive.conf"
          ${localLinks}exec ${pkgs.rclone}/bin/rclone mount ${remote} "$dest" \
            --config "$RUNTIME_DIRECTORY/drive.conf" --cache-dir "$HOME/.cache/${unit}" \
            ${cacheFlags} \
            --vfs-write-back 5s --dir-cache-time ${if folder == "Documents" then "1m" else "10m"} --poll-interval 1m --drive-skip-shortcuts \
            --rc --rc-no-auth --rc-addr "unix://$RUNTIME_DIRECTORY/rc.sock"
        '';
      };
    in
    {
      Unit = {
        Description = "Google Drive at ~/${folder}";
        After = dependencies;
        Wants = dependencies;
      };
      Service = {
        Type = "notify";
        RuntimeDirectory = unit;
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        Environment = [ "PATH=/run/wrappers/bin:${pkgs.fuse3}/bin:/run/current-system/sw/bin" ];
        ExecStart = "${launcher}/bin/${unit}";
        ExecStop = "/run/wrappers/bin/fusermount3 -u %h/${folder}";
        Restart = "on-failure";
        RestartSec = "30s";
        TimeoutStartSec = "3min";
      };
      Install.WantedBy = [ "default.target" ];
    };
in
lib.mkIf (config.warden.cloud.backend == "drive") {
  systemd.user.services = lib.mapAttrs' (name: _: lib.nameValuePair (job name) {
    Unit = {
      Description = "Google Drive – ${name}";
      After = dependencies;
      Wants = dependencies;
    };
    Service = {
      Type = "oneshot";
      RuntimeDirectory = job name;
      RuntimeDirectoryMode = "0700";
      Environment = [ "PATH=${lib.makeBinPath [ pkgs.rclone pkgs.util-linux pkgs.psmisc ]}" ];
      ExecStart = "${pkgs.python3}/bin/python3 ${./folder-sync.py} ${name} ${./folders.rules} ${source}";
      UMask = "0077";
      Nice = 12;
      IOWeight = 25;
      TimeoutStartSec = "infinity";
      TimeoutStopSec = "2min";
      KillSignal = "SIGINT";
    };
  }) folders // {
    warden-drive-activity = {
      Unit = {
        Description = "Drive mount status and transfer history for DMS";
        After = [ "warden-share.service" ];
      };
      Service = {
        RuntimeDirectory = "rclone-monitor";
        RuntimeDirectoryMode = "0700";
        ExecStart = "${pkgs.python3}/bin/python3 -B ${./activity.py}";
        UMask = "0077";
        Restart = "on-failure";
        RestartSec = "5s";
        Nice = 12;
      };
      Install.WantedBy = [ "default.target" ];
    };
    warden-share = mount "Share" fileCache;
    # rclone 也会拒绝空的系统挂载点。仅在启动脚本验证底层绑定和空目录后允许叠挂。
    warden-documents = mount "Documents" "${fileCache} --vfs-cache-min-free-space 5G --allow-non-empty";
    warden-pictures = mount "Pictures" "${fileCache} --allow-non-empty";
    # 压缩包常需要随机读取，按需缓存已读区段。
    warden-archive = mount "Archive" fileCache;
    # 音视频按需播放，仅缓存写入。
    warden-videos = mount "Videos" writeCache;
    warden-music = mount "Music" writeCache;
  };
  systemd.user.timers = lib.mapAttrs' (name: delay: lib.nameValuePair (job name) {
    Unit.Description = "Schedule Google Drive – ${name}";
    Timer = {
      OnActiveSec = "${toString delay}s";
      OnUnitInactiveSec = "30min";
      AccuracySec = "5s";
    };
    Install.WantedBy = [ "timers.target" ];
  }) folders;
}
