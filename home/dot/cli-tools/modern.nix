# ---
# Module: Modern CLI & TUI Tools
# Description: Next-generation terminal utilities and file managers
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }: {
  # Standard Packages (Tools without complex config modules)
  home.packages = with pkgs; [
    fd          # Modern find
    xh          # Modern curl
    (btop.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./btop/rounded-titles.patch ];
    }))
    dust
    duf
    difftastic
    # 仅提供 nix-index / nix-locate，缺失命令时不触发索引查询。
    nix-index
    
    # Aesthetics
    cbonsai
    cmatrix
    pipes-rs
  ];

  # [Modern Coreutils]
  
  # Eza: Modern replacement for ls
  programs.eza = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    enableFishIntegration = true;
    icons = "auto";
    git = true;
    extraOptions = [ "--group-directories-first" ];
  };

  # 其余列表别名由 eza 集成提供，la 沿用包含隐藏文件的长列表。
  home.shellAliases.la = "eza -la";

  # Bat: Modern replacement for cat
  programs.bat = {
    enable = true;
    config = {
      theme = "Warden";
      italic-text = "always";
    };
  };

  # Zoxide 提供 z 和 zi，保留 cd 的路径语义。
  programs.zoxide = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    enableFishIntegration = true;
  };

  # Direnv: Environment switcher
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # 由 Fish 的 np 按需查询，避免在 Shell 启动时加载索引。
  programs.nix-search-tv = {
    enable = true;
    settings.indexes = [ "nixpkgs" "nixos" "home-manager" "darwin" ];
  };

  # FZF: Command-line fuzzy finder
  programs.fzf = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    enableFishIntegration = true;
    # 首次生成主题前使用终端的 ANSI 色板。
    defaultOptions = [
      "--height=40%" "--layout=reverse" "--border=rounded" "--preview-border=rounded"
      "--color=base16,border:8,preview-border:8,hl:3,fg+:0,bg+:4,hl+:0:bold:underline,pointer:0"
    ];
    # Ctrl+T 也会列出目录。预览命令仅作用于对应的选择器。
    fileWidget.options = [
      "--preview 'test -f {} && bat --paging=never --style=numbers --color=always --line-range :500 -- {} || eza --color=always -- {}'"
    ];
    changeDirWidget.options = [ "--preview 'eza --color=always -- {}'" ];
  };

  # Tealdeer: Fast tldr client (man page replacement)
  programs.tealdeer = {
    enable = true;
    settings = {
      display = {
        compact = false;
        use_pager = true;
      };
      updates = {
        auto_update = true;
      };
    };
  };

  # 标题与点击区域一起替换，升级时校验上游入口。
  programs.lazygit = {
    enable = true;
    package = pkgs.lazygit.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        cp ${./lazygit/pills.go} pkg/gocui/pills.go
        cp ${./lazygit/pills_test.go} pkg/gocui/pills_test.go
        substituteInPlace pkg/gocui/gui.go \
          --replace-fail 'g.drawTitle(v, fgColor, bgColor)' 'g.drawPillTitle(v, fgColor, bgColor)' \
          --replace-fail 'v.GetClickedTabIndex(mx - v.x0)' 'v.clickedPill(mx - v.x0)'
        # 上游将工作区的 M 和 D 统一画成红色。只区分未暂存的修改，保留暂存列的绿色。
        substituteInPlace pkg/gui/presentation/files.go \
          --replace-fail 'if secondChar == " " {' 'if secondChar == "M" { secondCharCl = style.FgYellow } else if secondChar == " " {'
      '';
      postCheck = (old.postCheck or "") + ''
        go test -mod=vendor ./pkg/gocui -run 'TestTitlePills|TestPrimaryMouseDrag|TestEdgeHighlight'
      '';
    });
  };

  # 直接覆盖 HM 的默认文件声明，保留 Matugen 写入的可写缓存。
  home.file."${config.xdg.configHome}/lazygit/config.yml" = {
    enable = lib.mkForce true;
    source = lib.mkForce (
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.cache/lazygit.yml"
    );
  };

  # [Fastfetch Config]
  xdg.configFile."fastfetch/config.jsonc".source = ./fastfetch.json;
}
