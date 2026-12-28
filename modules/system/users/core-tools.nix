# ---
# Module: Users - Core Tools
# Description: Essential system packages and global toolchain
# Scope: System
# ---

{ lib, pkgs, ... }:
let
  # Sphinx 从源码根目录运行，搜索脚本路径应相对于 Doc/conf.py 解析。
  systemPython = pkgs.python3 // lib.optionalAttrs (pkgs.python3.version == "3.14.11") {
    doc = pkgs.python3.doc.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace Doc/conf.py \
          --replace-fail 'html_search_scorer = "tools/static/search_scorer.js"' \
                         'html_search_scorer = os.path.join(os.path.dirname(__file__), "tools/static/search_scorer.js")'
      '';
    });
  };
in
{
  # [Global Toolchain]
  environment.systemPackages = with pkgs; [
    neovim git wget curl unzip
    systemPython # Critical for Noctalia scripts
  ];
}
