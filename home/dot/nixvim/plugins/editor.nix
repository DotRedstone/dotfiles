# ---
# Module: NixVim Editor
# Description: 统一文件树、选择器、启动页和编辑辅助
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.plugins = {
    snacks = {
      enable = true;
      settings = {
        bigfile = {
          enabled = true;
          notify = false;
          size = 1048576;
          setup.__raw = ''
            function(ctx)
              vim.b[ctx.buf].completion = false
              vim.bo[ctx.buf].syntax = ""
              vim.wo.foldmethod = "manual"
              vim.wo.wrap = false
            end
          '';
        };
        dashboard = {
          enabled = true;
          width = 44;
          formats.key.__raw = ''
            function(item)
              return {
                { "", hl = "Md3eTabVisibleCap" },
                { " " .. item.key .. " ", hl = "Md3eTabVisible" },
                { "", hl = "Md3eTabVisibleCap" },
              }
            end
          '';
          sections = [
            {
              text = [
                { __unkeyed-1 = ""; hl = "Md3eTabActiveCap"; }
                { __unkeyed-1 = "     N E O V I M  "; hl = "Md3eTabActive"; }
                { __unkeyed-1 = ""; hl = "Md3eTabActiveCap"; }
              ];
              align = "center";
              padding = 1;
            }
            { section = "keys"; gap = 0; padding = 1; }
            { section = "recent_files"; title = "最近文件"; limit = 5; }
          ];
          preset.keys = [
            { key = "f"; icon = " "; desc = "查找文件"; action = "<leader>ff"; }
            { key = "g"; icon = " "; desc = "搜索文本"; action = "<leader>fg"; }
            { key = "e"; icon = "󰙅 "; desc = "浏览目录"; action = "<leader>e"; }
            { key = "r"; icon = "󰋚 "; desc = "恢复项目"; action = "<leader>pr"; }
            { key = "n"; icon = " "; desc = "新建文件"; action = ":ene | startinsert"; }
            { key = "?"; icon = "󰌌 "; desc = "快捷键"; action = "<leader>?"; }
            { key = "q"; icon = "󰗼 "; desc = "退出"; action = ":q"; }
          ];
        };
        explorer = { enabled = true; replace_netrw = true; };
        input = { enabled = true; prompt_pos = "left"; };
        lazygit.enabled = true;
        picker = {
          enabled = true;
          prompt = "     ";
          win.input.keys."<Esc>" = { __unkeyed-1 = "cancel"; mode = [ "i" "n" ]; };
          layout.preset = "md3e";
          layouts.md3e.config.__raw = ''
            function(layout)
              local wide = vim.o.columns >= 108
              local compact = not wide and vim.o.lines < 28
              local list = { win = "list", border = "rounded", title_pos = "left",
                title = " 󰍉  {title} {live} {flags}" }
              local preview = { win = "preview", border = "rounded", title_pos = "left",
                title = " 󰈈  {preview:预览}" }
              if wide then preview.width = 0.53 else preview.height = 0.46 end
              if compact then layout.hidden = { "preview" } end
              layout.layout = {
                box = "vertical", width = wide and 0.86 or 0.96, height = 0.86,
                -- 输入框直接用两端的字形封口，底部留一行与结果区分隔。
                { win = "input", height = 1, border = {
                  "", "", "", { "", "Md3eInputCap" }, " ", " ", " ", { "", "Md3eInputCap" },
                } },
                { box = wide and "horizontal" or "vertical", list, preview },
              }
            end
          '';
          config.__raw = ''
            function(opts)
              local names = { files = "文件", explorer = "目录", grep = "项目搜索", grep_word = "当前词",
                buffers = "已打开", recent = "最近文件", projects = "项目", lines = "当前文件",
                diagnostics = "诊断", diagnostics_buffer = "文件诊断", keymaps = "快捷键",
                lsp_symbols = "文件大纲", lsp_workspace_symbols = "工作区符号" }
              opts.title = opts.title or names[opts.source]
              if opts.source == "files" or opts.source == "grep" or opts.source == "grep_word" then
                local home = (opts.cwd or vim.fn.getcwd()) == vim.uv.os_homedir()
                opts.hidden = not home
                -- 在查找进程中排除大目录，避免将数百万条路径送入界面。
                -- Snacks 合并来源和调用参数时可能重复执行 config。
                if home and not vim.tbl_contains(opts.args or {}, "--max-depth") then
                  opts.title = opts.title .. " · 主目录 4 层"
                  opts.args = vim.list_extend(vim.deepcopy(opts.args or {}), { "--max-depth", "4" })
                  opts.exclude = vim.list_extend(vim.deepcopy(opts.exclude or {}), {
                    ".cache", ".local", ".git", ".steam", ".conda", ".npm", ".cargo",
                    ".vscode", ".codex", ".claude", ".venv", "__pycache__", "node_modules",
                  })
                end
              end
            end
          '';
          icons.ui = { selected = " ● "; unselected = " ○ "; };
          toggles.hidden.icon = "含隐藏项";
          sources.explorer.hidden = true;
        };
        notifier = {
          enabled = true;
          timeout = 2500;
          style.__raw = ''
            function(buf, notif, ctx)
              local chip = notif.level == "error" and "Md3eError"
                or notif.level == "warn" and "Md3eVisual" or "Md3eTabActive"
              local title = vim.trim(notif.icon .. " " .. (notif.title or ""))
              ctx.opts.title_pos = "left"
              ctx.opts.title = { { "", chip .. "Cap" }, { " " .. title .. " ", chip }, { "", chip .. "Cap" } }
              vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(notif.msg, "\n"))
            end
          '';
        };
        styles = {
          notification = { border = "rounded"; wo.winblend = 0; };
          input.border = [ "" "" "" "" "" "" "" "" ];
          terminal.border = "rounded";
        };
        indent.enabled = true;
        words.enabled = true;
        zen.enabled = true;
      };
    };
    mini = {
      enable = true;
      modules = { ai = { }; pairs = { }; };
    };
    nvim-surround.enable = true;
    persistence.enable = true;
  };
}
