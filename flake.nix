# ---
# Module: Flake Entry
# Description: Flake entry for Warden NixOS, Home Manager, and Beacon nix-darwin
# Scope: Flake
# ---

{
  description = "dot's NixOS, Home Manager, and nix-darwin configurations";

  inputs = {
    # [Core]
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # [Persistence]
    impermanence.url = "github:nix-community/impermanence";

    # [Desktop]
    fcitx5-theme-md3e = {
      url = "github:DotRedstone/fcitx5-theme-md3e/v0.2.0";
      flake = false;
    };
    noctalia.url = "github:noctalia-dev/noctalia-shell";
    noctalia-mihomo-control = {
      url = "github:DotRedstone/noctalia-mihomo-control";
      flake = false;
    };
    noctalia-media-lyrics = {
      url = "github:DotRedstone/noctalia-media-lyrics";
      flake = false;
    };
    silent-sddm.url = "github:uiriansan/SilentSDDM";
    silent-sddm.inputs.nixpkgs.follows = "nixpkgs";
    niri.url = "github:YaLTeR/niri";
    niri.inputs.nixpkgs.follows = "nixpkgs";
    # X11↔Wayland 剪贴板桥，用于微信等只走 XWayland 的程序；nixpkgs 未收录。
    xwayclip.url = "github:so1ve/xwayclip";
    xwayclip.inputs.nixpkgs.follows = "nixpkgs";

    # [Editor]
    nixvim.url = "github:nix-community/nixvim";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";

    # [Security]
    sops-nix.url = "github:Mic92/sops-nix";

    # [Antigravity]
    antigravity-nix.url = "github:jacopone/antigravity-nix";
    antigravity-nix.inputs.nixpkgs.follows = "nixpkgs"; 

    # [Codex Desktop]
    codex-desktop-linux.url = "github:ilysenko/codex-desktop-linux";
    codex-desktop-linux.inputs.nixpkgs.follows = "nixpkgs";

    # [Minecraft Bedrock]
    bedrock-on-linux.url = "github:Wyze3306/BedrockOnLinux";
    bedrock-on-linux.inputs.nixpkgs.follows = "nixpkgs";

    # [Zen Browser]
    zen-browser.url = "github:0xc000022070/zen-browser-flake";
    zen-browser.inputs.nixpkgs.follows = "nixpkgs";
    zen-browser.inputs.home-manager.follows = "home-manager";

    # [Darwin]
    darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, antigravity-nix, niri, ... }@inputs:
    let
      system = "x86_64-linux";
      projectShells = import ./home/dot/dev/project-shells.nix {
        pkgs = import nixpkgs { inherit system; config.allowUnfree = true; };
      };
    in {
    devShells.x86_64-linux.flutter = projectShells.flutter;
    devShells.x86_64-linux.kernel-vm = projectShells.kernel-vm;

    # 界面测试和日常安装使用相同的补丁与启动环境。
    packages.${system}.warden-ui =
      let pkgs = nixpkgs.legacyPackages.${system};
      in (import ./home/dot/desktop-shells/dms-package.nix { inherit pkgs; inherit (pkgs) lib; }).dms-shell;

    # [System - nrs]
    nixosConfigurations.warden = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit inputs; };
      modules = [ 
        ./hosts/warden 
        { nixpkgs.hostPlatform = system; }
      ];
    };

    # [Home - hms]
    homeConfigurations."dot@warden" = home-manager.lib.homeManagerConfiguration {
      pkgs = import nixpkgs {
        localSystem = system;
        config.allowUnfree = true;
        overlays = [
          (final: prev: {
            python3 = prev.python3.override {
              packageOverrides = pyFinal: pyPrev: {
                "jedi-language-server" = pyPrev."jedi-language-server".overridePythonAttrs (old: {
                  pythonRelaxDeps = (old.pythonRelaxDeps or [ ]) ++ [ "jedi" ];
                });
              };
            };
          })
          (final: prev: let
            activitywatchPackages = final.qt6Packages.callPackage (prev.path + "/pkgs/applications/office/activitywatch") {
              buildNpmPackage = args: prev.buildNpmPackage (args // final.lib.optionalAttrs ((args.pname or "") == "aw-webui") {
                doCheck = false;
              });
            };
          in {
            inherit (activitywatchPackages)
              aw-qt
              aw-notify
              aw-server-rust
              aw-watcher-afk
              aw-watcher-window;

            activitywatch = prev.activitywatch.override {
              inherit (activitywatchPackages)
                aw-qt
                aw-notify
                aw-server-rust
                aw-watcher-afk
                aw-watcher-window;
            };
          })
          # mitmproxy 的 TLS 证书测试依赖外部信任链，在本机沙箱内必然失败。
          (final: prev: {
            mitmproxy = prev.mitmproxy.overridePythonAttrs (old: {
              doCheck = false;
            });
          })
        ];
      };
      extraSpecialArgs = { inherit inputs; };
      modules = [ 
        ./home/dot 
        inputs.nixvim.homeModules.nixvim
        inputs.zen-browser.homeModules.default
      ];
    };

    # [Darwin - beacon (Mac mini headless)]
    darwinConfigurations.beacon = inputs.darwin.lib.darwinSystem {
      modules = [
        ./hosts/beacon
        home-manager.darwinModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.dot = import ./hosts/beacon/home.nix;
          home-manager.users.dawn = {
            imports = [ ./hosts/beacon/home-common.nix ];
            home.username = "dawn";
            home.homeDirectory = "/Users/dawn";
          };
        }
      ];
      specialArgs = { inherit inputs; };
    };

    # [DevShell - PixelOS 编译环境]
    # AOSP 构建系统（soong/envsetup）依赖 /bin/sh、/usr/lib 等 FHS 路径，
    # 必须用 buildFHSEnv 包裹，否则在 NixOS 上会因找不到标准路径而崩。
    devShells.x86_64-linux.pixelos = let
      pkgs = import nixpkgs {
        localSystem = system;
        config.allowUnfree = true;
      };
      # AOSP 的构建脚本直接调用 python（PEP394 下 nix 的 python312 只提供 python3），
      # 这里补一个 python -> python3 别名。
      pythonWithAlias = pkgs.runCommand "python-with-alias" { } ''
        mkdir -p "$out/bin"
        ln -s "${pkgs.python312}/bin/python3" "$out/bin/python"
      '';
    in pkgs.buildFHSEnv {
      name = "pixelos-build";
      targetPkgs = p: with p; [
        # [工具链]
        git
        git-lfs
        git-repo
        python312
        pythonWithAlias
        jdk21
        gnumake
        gcc
        binutils
        bison
        flex
        gperf
        zip
        unzip
        rsync
        bc
        curl
        ccache
        cpio
        file
        which
        perl
        patchelf
        # [库]
        openssl
        elfutils
        ncurses
        libxml2
        libxslt
        zlib
        lz4
        readline
        freetype
        fontconfig
        # [Android 16 额外：aconfig/protobuf]
        protobuf
      ];
      multiPkgs = p: [ p.glibc_multi ];
      runScript = "bash";
    };
  };
}
