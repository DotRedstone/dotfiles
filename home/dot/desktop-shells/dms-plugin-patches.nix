# ---
# Module: DMS Plugin Patches
# Description: 为已安装的 DMS 社区插件应用兼容和性能补丁
# Scope: Home Manager
# ---

{ pkgs, lib, ... }:

let
  # 只处理已验证的 SSH Connections 版本，保留其他插件和本地修改。
  patchSshConnections = pkgs.writeShellScript "dms-ssh-connections-patch" ''
    set -eu
    plugin="$HOME/.config/dms/plugins/sshConnections"
    [ -f "$plugin/plugin.json" ] || exit 0
    ${pkgs.jq}/bin/jq -e '.id == "sshConnections" and .version == "1.4.6"' "$plugin/plugin.json" >/dev/null || exit 0
    cd -P "$plugin"
    git=${pkgs.git}/bin/git
    patch=${./warden/ssh/launcher.patch}
    if "$git" apply -R --check "$patch" 2>/dev/null; then
      exit 0
    fi
    "$git" apply "$patch"
  '';

  # 仅对独立检出的热力图版本应用补丁，已有修改冲突时由 git apply 整体拒绝。
  patchHeatmap = pkgs.writeShellScript "dms-heatmap-patch" ''
    set -eu
    plugin="$HOME/.config/dms/plugins/githubHeatmapRevive"
    [ -f "$plugin/plugin.json" ] || exit 0
    ${pkgs.jq}/bin/jq -e '.id == "githubHeatmapRevive" and .version == "2.1.0"' "$plugin/plugin.json" >/dev/null || exit 0
    cd -P "$plugin"
    git=${pkgs.git}/bin/git
    [ "$("$git" rev-parse --show-toplevel)" = "$PWD" ] || exit 1
    patch=${./warden/githubHeatmapRevive-2.1.0.patch}
    if "$git" apply -R --check "$patch" 2>/dev/null; then
      exit 0
    fi
    "$git" apply "$patch"
  '';

  # 只处理插件管理器检出的对应版本，保留用户翻译和其他本地变更。
  patchPhoneConnect = pkgs.writeShellScript "dms-phone-connect-patch" ''
    set -eu
    plugin="$HOME/.config/dms/plugins/dankKDEConnect"
    [ -f "$plugin/plugin.json" ] || exit 0
    [ "$(${pkgs.jq}/bin/jq -r .version "$plugin/plugin.json")" = 3.0.1 ] || exit 0
    cd -P "$plugin"
    git=${pkgs.git}/bin/git
    patch=${./warden/dankKDEConnect-3.0.1.patch}
    prefix="$("$git" rev-parse --show-prefix)"
    cd "$("$git" rev-parse --show-toplevel)"
    args=(apply --directory="''${prefix%/}" "$patch")
    if "$git" apply -R --check --directory="''${prefix%/}" "$patch" 2>/dev/null; then
      exit 0
    fi
    "$git" "''${args[@]}"
  '';

  # ScreenshotPlus 会删除临时文件，需在删除前将 PNG 内容直接写入剪贴板。
  patchScreenshotPlus = pkgs.writeShellScriptBin "dms-screenshot-plus-patch" ''
    set -eu
    unset PYTHONHOME PYTHONPATH

    file="''${DMS_SCREENSHOT_PLUS_QML:-$HOME/.config/dms/plugins/screenshotPlus/ScreenshotPlusDaemon.qml}"
    if [ ! -f "$file" ]; then
      exit 0
    fi

    ${pkgs.python3}/bin/python3 - "$file" <<'PY'
import pathlib, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
old = """            if (copy) {
                DMSService.sendRequest("clipboard.copyFile", { "filePath": png }, resp => {
                    if (resp && resp.error)
                        console.warn("screenshotPlus: clipboard:", resp.error)
                })
            }"""
new = """            if (copy) {
                Quickshell.execDetached(["sh", "-c", 'dms cl copy -t image/png < "$1"', "sh", png])
            }"""
if new in text:
    sys.exit(0)
if old not in text:
    print("dms-screenshot-plus-patch: ScreenshotPlusDaemon.qml 结构已变化，跳过", file=sys.stderr)
    sys.exit(0)
path.write_text(text.replace(old, new, 1), encoding="utf-8")
print("dms-screenshot-plus-patch: 已改用纯 image/png 写入剪贴板，避免临时文件被删后粘贴失败")
PY
  '';
in {
  home.packages = [ patchScreenshotPlus ];

  home.activation.dmsPluginPatches = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${patchSshConnections} || echo "SSH 插件补丁未应用，请检查本地版本和改动" >&2
    run ${patchHeatmap} || echo "热力图插件补丁未应用，请检查本地版本和改动" >&2
    run ${patchPhoneConnect} || echo "手机互联插件补丁未应用，请检查本地版本和改动" >&2
    run ${patchScreenshotPlus}/bin/dms-screenshot-plus-patch || true
  '';
}
