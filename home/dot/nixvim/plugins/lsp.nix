# ---
# Module: NixVim - LSP Plugins
# Description: Language Server Protocol configuration and related tools
# Scope: Home Manager
# ---

{ pkgs, ... }:
{
  programs.nixvim.extraConfigLuaPre = ''
    vim.lsp.log.set_level("warn")
  '';

  # 仅在对应客户端初始化时读取完整目录，避免启动页和其他语言承担开销。
  programs.nixvim.extraPlugins = [ pkgs.vimPlugins.SchemaStore-nvim ];

  programs.nixvim.plugins = {
    lsp = {
      enable = true;
      inlayHints = false;
      servers = {
        bashls.enable = true;
        clangd.enable = true;
        cmake.enable = true;
        docker_compose_language_service.enable = true;
        dockerls.enable = true;
        gopls.enable = true;
        jsonls = {
          enable = true;
          settings.json.validate.enable = true;
          extraOptions.before_init.__raw = ''
            function(_, config)
              config.settings.json.schemas = require("schemastore").json.schemas()
            end
          '';
        };
        lua_ls = {
          enable = true;
          settings = {
            workspace.checkThirdParty = false;
            completion.callSnippet = "Replace";
            diagnostics.globals = [
              "vim"
              "Snacks"
            ];
          };
        };
        marksman.enable = true;
        tinymist = {
          enable = true;
          settings = {
            autoArchive = true;
            formatterMode = "typstyle";
            exportPdf = "onSave";
            semanticTokens = "disable";
          };
        };
        nil_ls = {
          enable = true;
          extraOptions = {
            root_dir = {
              __raw = ''
                function(bufnr, on_dir)
                  on_dir(vim.fs.root(bufnr, { 'flake.nix', '.git', 'default.nix' }) or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
                end
              '';
            };
          };
        };
        pyright = {
          enable = true;
          extraOptions = {
            root_dir = {
              __raw = ''
                function(bufnr, on_dir)
                  on_dir(vim.fs.root(bufnr, { 'pyproject.toml', 'setup.py', '.git' }) or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
                end
              '';
            };
          };
        };
        ruff = {
          enable = true;
          onAttach.function = ''
            -- [Conflicts] Handled by Pyright
            client.server_capabilities.hoverProvider = false
          '';
          extraOptions = {
            root_dir = {
              __raw = ''
                function(bufnr, on_dir)
                  on_dir(vim.fs.root(bufnr, { 'pyproject.toml', 'ruff.toml', '.git', 'setup.py' }) or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
                end
              '';
            };
          };
        };
        sqls.enable = true;
        tailwindcss.enable = true;
        taplo.enable = true;
        ts_ls.enable = true;
        volar = {
          enable = true;
          package =
            let
              server = pkgs.vue-language-server;
            in
            # 仅在上游固定使用不安全的 pnpm 11.27.0 时覆盖打包逻辑。
            if (pkgs.lib.functionArgs server.override) ? pnpm_11_27_0 then
              (server.override { pnpm_11_27_0 = pkgs.pnpm_11; }).overrideAttrs (old: {
                # 新版 pnpm prune 会校验 workspace:*，需保留工作区目录。
                preInstall = builtins.replaceStrings
                  [ "mv packages packages.dontpruneme" "mv packages.dontpruneme packages" ]
                  [ "" "" ]
                  old.preInstall;
              })
            else
              server;
        };
        yamlls = {
          enable = true;
          settings.yaml.schemaStore = { enable = false; url = ""; };
          extraOptions.before_init.__raw = ''
            function(_, config)
              config.settings.yaml.schemas = require("schemastore").yaml.schemas()
            end
          '';
        };
      };
    };

    lazydev = {
      enable = true;
      settings.library = [
        {
          path = "${pkgs.lua-language-server}/share/lua-language-server/meta/3rd/luv/library";
          words = [ "vim%.uv" ];
        }
      ];
    };

    rustaceanvim = {
      enable = true;
      settings.server.default_settings.rust-analyzer = {
        cargo.allFeatures = true;
        check.command = "clippy";
        inlayHints = {
          bindingModeHints.enable = false;
          chainingHints.enable = true;
          closingBraceHints.minLines = 25;
          closureReturnTypeHints.enable = "never";
          lifetimeElisionHints.enable = "never";
          typeHints.enable = true;
        };
      };
    };

    jdtls = {
      enable = true;
      jdtLanguageServerPackage = pkgs.jdt-language-server;
      settings = {
        cmd = [ "${pkgs.jdt-language-server}/bin/jdtls" ];
        root_dir.__raw = ''
          function(bufnr, on_dir)
            on_dir(vim.fs.root(bufnr, {
              { "mvnw", "gradlew", "settings.gradle", "settings.gradle.kts" },
              { "pom.xml", "build.gradle", "build.gradle.kts" }, ".git",
            }) or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
          end
        '';
      };
    };

    venv-selector.enable = true;
  };
}
