# ---
# Module: Warden UI
# Description: 在锁定的 DMS 组件接口上构建 Warden 桌面和插件共用的界面库
# Scope: Home Manager
# ---

{ runCommand, fetchFromGitHub, python3, gnupatch }:
let
  dmsRootSrc = fetchFromGitHub {
    owner = "duxlabs-dev";
    repo = "dux-shell";
    rev = "9f39bde26340fbe1972b58a4e35ccf66cb4bd2d9";
    hash = "sha256-w2BtCMDjDjAmAKa831CsrPE/pYC0mAQDmor419YimKM=";
  };

  dankQmlCommon = fetchFromGitHub {
    owner = "duxlabs-dev";
    repo = "dux-qml-common";
    rev = "be3e16ca62866a749b34cfefe1aaed81cfe21e94";
    hash = "sha256-A266EMSFs169/cqH+9elzMX/6N+ycuEBXFw4qXdTD7k=";
  };
  version = "2.0.0-git-${builtins.substring 0 7 dmsRootSrc.rev}";
in
runCommand "warden-ui-${version}" {
  nativeBuildInputs = [ python3 gnupatch ];
  passthru = { inherit dmsRootSrc version; };
} ''
  set -o pipefail
  root="$out/share/quickshell/dms"
  mkdir -p "$root"
  exclude="${dmsRootSrc}/scripts/shell-test-excludes.txt"
  tar -C ${dmsRootSrc}/quickshell --mode=u+w --exclude-from="$exclude" --exclude=./DCommon -cf - . \
    | tar -C "$root" -xf -
  tar -C ${dankQmlCommon} --mode=u+w --exclude-from="$exclude" -cf - DCommon \
    | tar -C "$root" -xf -

  python3 ${../dms-patch-notifications.py} "$root"
  patch --batch --fuzz=0 -p1 -d "$root" < ${./expressive.patch}
  python3 ${./.}/install-ui.py "$root"
  echo "${version}" > "$root/VERSION"
''
