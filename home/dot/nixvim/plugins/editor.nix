# ---
# Module: NixVim Editor
# Description: 统一文件树、选择器和编辑辅助
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  programs.nixvim.extraPlugins = [ pkgs.vimPlugins.grug-far-nvim ];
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
              vim.b[ctx.buf].minihipatterns_disable = true
              vim.bo[ctx.buf].syntax = ""
              vim.wo.foldmethod = "manual"
              vim.wo.wrap = false
            end
          '';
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
                lsp_symbols = "文件大纲", lsp_workspace_symbols = "工作区符号", undo = "撤销历史" }
              opts.title = opts.title or names[opts.source]
              if opts.source == "files" or opts.source == "grep" or opts.source == "grep_word" then
                -- 显式指定目录时按目标项目查找，不继承启动位置的深度限制。
                local root = vim.uv.os_homedir()
                local home = (opts.cwd or vim.fn.getcwd()) == root
                  and not (opts.dirs and #opts.dirs > 0 or opts.rtp or opts.buffers)
                if opts.hidden == nil or opts.hidden == vim.NIL then opts.hidden = not home end
                if not home then return end

                local exclude = vim.deepcopy(opts.exclude or {})
                local function skip(name)
                  if not vim.tbl_contains(exclude, name) then table.insert(exclude, name) end
                end
                for _, name in ipairs({
                  ".cache", ".local", ".git", ".steam", ".conda", ".npm", ".cargo",
                  ".vscode", ".codex", ".claude", ".venv", "__pycache__", "node_modules",
                }) do skip(name) end

                -- 只读内核挂载表，不探测远端目录。锚定 HOME 下的直挂入口，保留本地同名目录。
                local ok, mounts = pcall(vim.fn.readfile, "/proc/self/mounts")
                if ok then
                  for _, row in ipairs(mounts) do
                    local path = row:match("^%S+ (%S+) fuse%.rclone ")
                    if path then
                      path = path:gsub("\\(%d%d%d)", function(oct) return string.char(tonumber(oct, 8)) end)
                      if vim.fs.dirname(path) == root then
                        skip("/" .. vim.fn.escape(vim.fs.basename(path), "\\*?[]{}"))
                      end
                    end
                  end
                end
                opts.exclude = exclude

                -- 自定义深度只覆盖层数，不能同时取消目录排除。重复合并时不追加参数。
                for _, arg in ipairs(opts.args or {}) do
                  local flag = tostring(arg)
                  if flag == "--max-depth" or vim.startswith(flag, "--max-depth=") or flag:match("^%-d%d*$") then
                    return
                  end
                end
                opts.title = opts.title .. " · 主目录 4 层"
                opts.args = vim.list_extend(vim.deepcopy(opts.args or {}), { "--max-depth", "4" })
              end
            end
          '';
          icons.ui = { selected = " ● "; unselected = " ○ "; };
          toggles.hidden.icon = "含隐藏项";
          # Snacks 的 files 默认值为 false，保留调用方显式传入的 true 和 false。
          sources.files.hidden.__raw = "vim.NIL";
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
      modules = {
        ai = { };
        pairs = { };
        move.mappings = {
          left = ""; right = ""; line_left = ""; line_right = "";
        };
        align.mappings = { start = ""; start_with_preview = "<leader>c="; };
        splitjoin.mappings.toggle = "<leader>cj";
        # 不使用默认 s 前缀，以便 Flash 在操作符等待和可视模式中也能工作。
        surround = {
          search_method = "cover_or_next";
          mappings = {
            add = "ys"; delete = "ds"; replace = "cs";
            find = ""; find_left = ""; highlight = "";
            suffix_last = ""; suffix_next = "";
          };
        };
        hipatterns.highlighters = {
          hex.__raw = ''require("mini.hipatterns").gen_highlighter.hex_color({ max_number = 512 })'';
          todo = { pattern = "%f[%w]TODO%f[%W]"; group = "MiniHipatternsTodo"; };
          fixme = { pattern = "%f[%w]FIXME%f[%W]"; group = "MiniHipatternsFixme"; };
          hack = { pattern = "%f[%w]HACK%f[%W]"; group = "MiniHipatternsHack"; };
        };
      };
    };
    persistence.enable = true;
  };
}
