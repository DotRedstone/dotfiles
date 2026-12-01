# ---
# Module: Users - Shell
# Description: Global shell enablement and configuration
# Scope: System
# ---

{ pkgs, ... }: {
  programs.fish.enable = true;

  programs.bash.interactiveShellInit = ''
    # 仅在 dot 用户的交互式顶层终端自动进入 fish，保留非交互 SSH（POSIX）与手动进入 bash 的能力
    if [[ "''${USER:-}" == "dot" && -z "''${BASH_EXECUTION_STRING:-}" ]]; then
      parent_comm="$(${pkgs.procps}/bin/ps --no-header --pid=$PPID --format=comm 2>/dev/null || true)"
      if [[ "$parent_comm" != "fish" && "$parent_comm" != "bash" ]]; then
        shopt -q login_shell && LOGIN_OPTION='--login' || LOGIN_OPTION=""
        exec ${pkgs.fish}/bin/fish $LOGIN_OPTION
      fi
    fi
  '';
}
