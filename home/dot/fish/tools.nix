# ---
# Module: Fish Interactive Tools
# Description: 按需打开命令、项目和 Nix 索引选择器
# Scope: Home Manager
# ---

{ config, lib, ... }:
let
  abbr = config.programs.fish.shellAbbrs;
  # 菜单只收录常用入口。保留完整命令，便于执行前检查参数。
  actions = {
    "项目 · 选择目录" = "proj";
    "项目 · 回到 Git 根目录" = "croot";
    "项目 · 文件管理器" = "y";
    "项目 · 最近访问" = "zi";
    "Git · 状态" = abbr.gss;
    "Git · 交互审查" = "lazygit";
    "Git · 语法差异" = abbr.gdt;
    "Git · 暂存区语法差异" = abbr.gdts;
    "Nix · 搜索包与选项" = "np";
    "Nix · 查找文件所属包" = "nix-locate";
    "Nix · 依赖树" = "nix-tree";
    "Nix · 开发环境" = "nix develop --command fish";
    "Nix · 临时使用包" = "nix shell nixpkgs#";
    "会话 · 列出" = abbr.zl;
    "会话 · 新建或接入" = abbr.zs;
    "系统 · 用户服务与日志" = "isd";
    "系统 · 资源监视" = "btop";
    "系统 · 音量与路由" = "wiremix";
    "容器 · Docker 管理" = "lazydocker";
    "文件 · 浏览 JSON" = "jless ";
    "文件 · 浏览日志" = "lnav ";
    "远程 · 双标签浏览" = "yr";
    "远程 · Dolphin 双栏" = "yr --gui";
    "远程 · 上传文件" = "send ";
    "远程 · 下载文件" = "pull ";
    "磁盘 · 逐层分析" = "dua interactive";
    "磁盘 · 目录占用" = "dust";
    "磁盘 · 文件系统" = "duf";
    "帮助 · 命令示例" = abbr.tl;
    "帮助 · 所有缩写" = "abbr --show";
  };
  rows = lib.mapAttrsToList (label: cmd: "${label}\t${cmd}") actions;
in
{
  programs.fish = {
    interactiveShellInit = lib.mkAfter ''
      bind -M insert alt-a __warden_actions
      bind -M default alt-a __warden_actions
    '';

    functions = {
      __warden_prompt = {
        description = "用终端色板绘制选择器的圆角标签";
        body = ''
          # ANSI 0 跟随 Warden 终端底色。关闭颜色时保留纯文本入口。
          if set -q NO_COLOR; and test -n "$NO_COLOR"
              printf '%s › ' "$argv[1]"
          else
              printf '\e[34m\e[30;44m %s \e[0;34m\e[0m ' "$argv[1]"
          end
        '';
      };

      __warden_actions = {
        description = "在空命令行选择命令，回填后等待确认";
        body = ''
          if test -n "$(commandline)"
              echo "已保留输入行。请在空行按 Alt+A。" >&2
              commandline -f repaint
              return
          end
          set -l selected (printf '%s\n' ${lib.escapeShellArgs rows} | fzf \
              --prompt=(__warden_prompt 操作) --header='Enter 填入命令 · Esc 取消' \
              --delimiter=\t --accept-nth=2 --no-multi)
          if test -n "$selected"
              commandline --replace -- "$selected"
              set fish_bind_mode insert
          end
          commandline -f repaint
        '';
      };

      proj = {
        description = "在 Projects 一级目录和 dotfiles 之间切换";
        body = ''
          # 用 NUL 分隔目录，空结果或取消时保持当前目录。
          set -l dirs "$HOME/.dotfiles" "$HOME/Projects"/*/
          set -l target (path filter -d -Z -- $dirs | path normalize -zZ | \
              fzf --read0 --print0 --no-multi --delimiter=/ --with-nth=-1 \
                  --scheme=path --prompt=(__warden_prompt 项目) --query="$argv" \
                  --preview='eza --color=always -- {}' | string split0)
          test (count $target) -eq 1; and cd -- "$target"
        '';
      };

      croot = {
        description = "回到当前 Git 工作树根目录";
        body = ''
          set -l root (git rev-parse --show-toplevel | string collect)
          test -n "$root"; and cd -- "$root"
        '';
      };

      np = {
        description = "查找 Nix 软件包与模块选项，输出选中的索引条目";
        body = ''
          nix-search-tv print | fzf --scheme=history --no-multi --height=80% \
              --prompt=(__warden_prompt Nix) --query="$argv" --preview='nix-search-tv preview {}' \
              --preview-window='right,55%,wrap,<100(down,60%,wrap)'
        '';
      };
    };
  };
}
