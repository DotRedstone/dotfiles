# ---
# Module: Beacon Agents
# Description: 通过 Homebrew 为管理员环境安装常用 AI 编程 Agent 与技能同步工具
# Scope: Host
# ---

{ ... }:

{
  homebrew = {
    brews = [
      "opencode"
      "pi-coding-agent"
      "skillshare"
    ];
    casks = [
      "codex"
      "cursor-cli"
      "antigravity"
    ];
  };
}
