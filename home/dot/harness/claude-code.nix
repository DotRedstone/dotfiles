# ---
# Module: Claude Code CLI
# Description: Anthropic Claude Code terminal agent with timezone wrapper
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  claude-wrapped = pkgs.symlinkJoin {
    name = "claude-code-with-alias";
    paths = [ pkgs.claude-code ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm -f $out/bin/claude
      if head -c2 ${pkgs.claude-code}/bin/claude | grep -q '^#!'; then
        # pkgs.claude-code 已是单层 makeWrapper 脚本；直接注入 TZ 避免双层 wrapProgram
        # 触发内核覆盖 $0，导致进程 argv[0] 变为 .claude-wrapped_（影响 Ovis 等进程识别）
        {
          IFS= read -r shebang
          printf '%s\n' "$shebang"
          printf 'export TZ="America/Los_Angeles"\n'
          cat
        } < ${pkgs.claude-code}/bin/claude > $out/bin/claude
        chmod +x $out/bin/claude
      else
        makeWrapper ${pkgs.claude-code}/bin/claude $out/bin/claude \
          --set TZ "America/Los_Angeles"
      fi

      # 额外提供 claude-code 别名软链接，保证输入 claude 或 claude-code 均可执行
      ln -s $out/bin/claude $out/bin/claude-code
    '';
  };
in
{
  home.packages = [
    claude-wrapped
  ];
}
