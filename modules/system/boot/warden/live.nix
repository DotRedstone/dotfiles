# ---
# Module: Warden Live Boot
# Description: Independent EFI generation picker and time-aware Plymouth theme
# Scope: System
# ---

{ config, lib, pkgs, ... }:
let
  efi = pkgs.stdenv.mkDerivation {
    name = "wardenx64.efi";
    src = ./menu.c;
    efi = pkgs.gnu-efi;
    hardeningDisable = [ "all" ];
    phases = [ "buildPhase" ];
    buildPhase = builtins.readFile ./build.sh;
  };
  assets = ../../desktop/warden-live/assets;
  prepareSky = lib.mkAfter (builtins.readFile ./phase.sh);
  theme = pkgs.runCommand "warden-plymouth" {
    nativeBuildInputs = [ pkgs.librsvg ];
  } ''
    dir=$out/share/plymouth/themes/warden
    mkdir -p "$dir"
    cd "$dir"
    for phase in Dawn Noon Sunset Night; do
      rsvg-convert -w 1920 -h 1080 "${assets}/$phase.svg" > "$phase.png"
    done
    sed 's/#cec0ec/#fffafd/g' "${assets}/flower.svg" | rsvg-convert -w 384 -h 384 > flower.png
    rsvg-convert -w 288 -h 288 "${assets}/snowflake.svg" > snowflake.png
    pill() {
      echo "<svg xmlns='http://www.w3.org/2000/svg' width='$2' height='$3'><rect width='100%' height='100%' rx='$4' fill='$1'/></svg>" | rsvg-convert
    }
    pill '#252239' 288 6 3 > track.png
    pill '#fffafd' 288 6 3 > fill.png
    pill '#211f2c' 960 94 25 > panel.png
    cp ${./warden.script} warden.script
    cat > warden.plymouth <<EOF
    [Plymouth Theme]
    Name=Warden Live
    Description=Warden mountain lake
    ModuleName=script

    [script]
    ImageDir=/run/plymouth
    ScriptFile=/etc/plymouth/themes/warden/warden.script
    EOF
  '';
  menuSource = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./install.py ./art ];
  };
  esp = config.boot.loader.efi.efiSysMountPoint;
  firmware = pkgs.writeShellApplication {
    name = "warden-boot";
    runtimeInputs = with pkgs; [ coreutils efibootmgr gawk gnugrep systemd util-linux ];
    text = "esp=" + lib.escapeShellArg esp + "\n" + builtins.readFile ./firmware.sh;
  };
  installer = pkgs.writeShellApplication {
    name = "warden-install-menu";
    runtimeInputs = [ pkgs.python3 pkgs.librsvg pkgs.imagemagick ];
    text = ''
      export FONTCONFIG_FILE=${pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; }}
      exec python3 ${menuSource}/install.py "$1" ${efi}
    '';
  };
in
{
  config = lib.mkIf (config.networking.hostName == "warden") {
    # i915 在切根后才接管屏幕，先用固件帧缓冲显示开机动画。
    boot.kernelParams = [ "plymouth.use-simpledrm=1" ];
    boot.plymouth = {
      theme = "warden";
      themePackages = [ theme ];
    };
    boot.initrd.systemd.services.plymouth-start.preStart = prepareSky;
    # 关机与重启会重新启动 plymouthd，此时开机留下的链接可能已失效或跨过时段。
    systemd.services.plymouth-poweroff.preStart = prepareSky;
    systemd.services.plymouth-reboot.preStart = prepareSky;
    systemd.services.plymouth-halt.preStart = prepareSky;
    boot.loader.systemd-boot.extraInstallCommands = ''
      ${lib.getExe installer} ${lib.escapeShellArg esp}
    '';
    system.build.wardenMenuInstaller = installer;
    environment.systemPackages = [ firmware ];

    # 关机时在卸载 ESP 前执行。正常切换配置或手动停止服务不写固件变量。
    systemd.services.warden-boot-next = {
      description = "Prepare the Warden generation menu on normal shutdown";
      wantedBy = [ "multi-user.target" ];
      after = [ "local-fs.target" "sys-firmware-efi-efivars.mount" ];
      unitConfig.RequiresMountsFor = esp;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${pkgs.coreutils}/bin/true";
        ExecStop = "${lib.getExe firmware} prepare-next";
        TimeoutStopSec = "8s";
      };
    };
  };
}
