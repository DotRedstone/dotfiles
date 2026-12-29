# ---
# Module: Dolphin Local Action
# Description: 将单个文件工具与共用的云盘路径检查打包到同一只读目录
# Scope: Home Manager
# ---

lib: script:
let
  source = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./cloud_paths.py script ];
  };
in
"${source}/${lib.removePrefix (toString ./. + "/") (toString script)}"
