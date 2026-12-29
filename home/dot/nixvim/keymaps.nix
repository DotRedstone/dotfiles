# ---
# Module: NixVim Keymaps
# Description: 统一常用操作、选择器入口和键位提示
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.extraConfigLuaPost = ''
    do
      local function map(key, action, desc, mode)
        vim.keymap.set(mode or "n", key, action, { desc = desc, silent = true })
      end
      local function bind(key, action, desc)
        map("<leader>" .. key, action, desc)
      end
      local function pick(source, opts)
        return function() Snacks.picker[source](opts) end
      end
      local function save(done)
        local buf = vim.api.nvim_get_current_buf()
        local function write(cmd)
          local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
            vim.api.nvim_cmd(cmd, {})
          end)
          if not ok then
            vim.notify(tostring(err):match("E%d+: [^\n]+") or tostring(err), vim.log.levels.ERROR,
              { title = "保存失败" })
          elseif done and vim.api.nvim_buf_is_loaded(buf) and not vim.bo[buf].modified then
            done(buf)
          end
        end
        if vim.api.nvim_buf_get_name(0) == "" and vim.bo.buftype == "" then
          -- 输入框异步返回，路径和内容都应以发起保存时的上下文为准。
          local cwd, tick = vim.fn.getcwd(), vim.api.nvim_buf_get_changedtick(buf)
          vim.ui.input({ prompt = "保存到", completion = "file" }, function(path)
            if not path or path == "" or not vim.api.nvim_buf_is_loaded(buf) then return end
            if vim.api.nvim_buf_get_changedtick(buf) ~= tick or vim.api.nvim_buf_get_name(buf) ~= "" then
              vim.notify("内容或文件名已变化，请重新保存", vim.log.levels.WARN)
              return
            end
            if path:sub(-1) == "/" then
              vim.notify("请在目录后输入文件名", vim.log.levels.WARN)
              return
            end
            local file = vim.fs.normalize(path, { expand_env = false })
            if file:sub(1, 1) ~= "/" then file = vim.fs.joinpath(cwd, file) end
            if vim.uv.fs_lstat(file) then
              vim.notify("目标已存在，请另选文件名", vim.log.levels.WARN)
              return
            end
            write({ cmd = "write", args = { file }, magic = { file = false } })
          end)
        else
          write({ cmd = "update" })
        end
      end
      local function discard(buf)
        Snacks.bufdelete({ buf = buf, force = true })
        if vim.api.nvim_buf_get_name(0) == "" and not vim.bo.modified and vim.fn.winnr("$") == 1 then
          Snacks.dashboard()
        end
      end
      local function close()
        if vim.bo.buftype ~= "" then vim.cmd.close(); return end
        if vim.bo.modified then
          local choice = vim.fn.confirm("当前文件尚未保存", "保存(&S)\n放弃(&D)\n取消(&C)", 3)
          if choice == 1 then
            return save(discard)
          elseif choice ~= 2 then
            return
          end
        end
        discard(vim.api.nvim_get_current_buf())
      end
      local function format(extra)
        if vim.bo.filetype == "bigfile" then return end
        require("conform").format({ formatters = extra, timeout_ms = 3000, lsp_format = "fallback" })
      end

      -- 单键入口不同时充当其他映射的前缀。
      bind("w", save, "保存文件")
      bind("q", close, "关闭文件")
      bind("<space>", pick("files"), "打开文件")
      bind("/", pick("grep"), "搜索项目文本")
      bind(",", pick("buffers"), "切换文件")
      bind("?", pick("keymaps"), "查快捷键")
      bind("e", function() Snacks.explorer({ cwd = vim.fn.getcwd() }) end, "文件树")
      bind("-", "<C-w>s", "水平分屏")
      bind("|", "<C-w>v", "垂直分屏")
      bind("z", function() Snacks.zen() end, "专注模式")
      map("jk", "<Esc>", "退出插入模式", "i")
      map("<Esc>", "<cmd>nohlsearch<cr><Esc>", "清除搜索高亮")
      map("H", "<cmd>bprevious<cr>", "上一个文件")
      map("L", "<cmd>bnext<cr>", "下一个文件")
      map("s", function() require("flash").jump() end, "快速跳转", { "n", "x", "o" })
      for key, name in pairs({ h = "左", j = "下", k = "上", l = "右" }) do
        map("<C-" .. key .. ">", "<C-w>" .. key, "切换到" .. name .. "方窗口")
      end
      for _, key in ipairs({ "<C-/>", "<C-_>" }) do
        map(key, function() Snacks.terminal.toggle() end, "项目终端", { "n", "t" })
      end
      map("<", "<gv", "减少缩进", "x")
      map(">", ">gv", "增加缩进", "x")
      -- MiniSurround 默认把可视模式也映射到 ys，沿用 S 和整行 yss。
      vim.keymap.del("x", "ys")
      map("S", ":<C-u>lua MiniSurround.add('visual')<cr>", "给选区添加包围符", "x")
      vim.keymap.set("n", "yss", "ys_", { remap = true, desc = "给整行添加包围符" })

      bind("ff", pick("files"), "查找文件")
      bind("fg", pick("grep"), "搜索项目文本")
      bind("fr", pick("recent"), "最近文件")
      bind("fw", pick("grep_word"), "搜索当前词")
      bind("fl", pick("lines"), "搜索当前文件")
      bind("fh", pick("help"), "帮助文档")
      bind("fb", pick("buffers"), "已打开的文件")
      bind("fu", pick("undo"), "预览撤销历史")
      bind("f.", function() Snacks.picker.resume() end, "恢复上次选择器")
      bind("fR", function()
        local cwd = vim.fn.getcwd()
        if cwd == vim.uv.os_homedir() or cwd == "/" then
          return vim.notify("请先进入目标项目再批量替换", vim.log.levels.WARN)
        end
        require("grug-far").open({
          transient = true,
          history = { autoSave = { enabled = false } },
          windowCreationCommand = vim.o.columns >= 120 and "vsplit" or "tab split",
        })
      end, "项目查找与替换")
      bind("bb", "<cmd>buffer #<cr>", "切回上次文件")
      bind("bd", close, "关闭文件")
      bind("bo", function()
        local current = vim.api.nvim_get_current_buf()
        Snacks.bufdelete({ filter = function(buf)
          local b = vim.bo[buf]
          return buf ~= current and not b.modified and b.buftype == "" and not vim.b[buf].pinned
        end })
      end, "关闭其他已保存且未固定的文件")
      bind("bp", function()
        vim.b.pinned = not vim.b.pinned
        vim.cmd.redrawtabline()
      end, "固定或取消固定")
      bind("ps", "<cmd>ProjectSave<cr>", "保存布局")
      bind("pr", "<cmd>ProjectRestore<cr>", "恢复布局")
      bind("pc", "<cmd>ProjectRoot<cr>", "切到当前文件所属项目")
      bind("pp", pick("projects", { confirm = { "tcd", "picker_files" } }), "选择项目")
      bind("pt", function() Snacks.terminal.toggle() end, "项目终端")

      -- 保留原生 grr/grn/gra 和 [d、]d，避免截断原生命令。
      map("gd", vim.lsp.buf.definition, "转到定义")
      map("gD", vim.lsp.buf.declaration, "转到声明")
      map("gI", vim.lsp.buf.implementation, "转到实现")
      map("gy", vim.lsp.buf.type_definition, "转到类型定义")
      bind("cr", vim.lsp.buf.rename, "重命名")
      bind("rn", vim.lsp.buf.rename, "重命名")
      map("<leader>ca", vim.lsp.buf.code_action, "代码操作", { "n", "x" })
      bind("cf", function() format() end, "格式化文件")
      bind("ci", function()
        if vim.bo.filetype ~= "python" then return vim.notify("仅支持 Python") end
        format({ "ruff_fix", "ruff_organize_imports", "ruff_format" })
      end, "Ruff 修复并整理导入")
      bind("cs", pick("lsp_symbols"), "当前文件大纲")
      bind("cS", pick("lsp_workspace_symbols"), "工作区符号")
      bind("cv", "<cmd>VenvSelect<cr>", "Python 虚拟环境")
      bind("xx", pick("diagnostics"), "已加载的诊断")
      bind("xf", pick("diagnostics_buffer"), "文件诊断")
      bind("xd", vim.diagnostic.open_float, "诊断详情")
      bind("xq", pick("qflist"), "Quickfix")
      bind("aa", "<cmd>BufferAI<cr>", "切换当前文件的 AI 建议")
      bind("ac", "<cmd>BufferAI chat<cr>", "打开 AI 对话")

      bind("gg", function() Snacks.lazygit() end, "Lazygit")
      bind("gb", pick("git_branches"), "Git 分支")
      local function review(args, range)
        local layout = vim.o.columns < 120 and " --inline" or ""
        vim.cmd((range or "") .. "CodeDiff" .. layout .. " " .. args)
      end
      -- Snacks 的 git_log 默认确认会 checkout。浏览提交时仅打开该提交的差异。
      bind("gc", pick("git_log", {
        confirm = function(picker, item)
          if not item or not item.commit or not item.commit:match("^%x+$") then return end
          picker:close()
          review("history " .. item.commit .. "^!")
        end,
      }), "Git 日志")
      bind("gs", pick("git_status"), "Git 状态")
      bind("gd", pick("git_diff"), "查看差异")
      bind("gD", function() review("") end, "审查工作区改动")
      bind("gf", function() review("history %") end, "当前文件提交历史")
      -- CodeDiff 只在收到两个行地址时才向 git log 传递行范围。
      bind("gl", function() review("history", ".,.") end, "当前行提交历史")
      map("<leader>gl", function()
        local a, b = vim.fn.line("v"), vim.fn.line(".")
        vim.cmd("normal! " .. string.char(27))
        review("history", ("%d,%d"):format(math.min(a, b), math.max(a, b)))
      end, "选区提交历史", "x")
      bind("ghb", "<cmd>Gitsigns blame_line<cr>", "行提交记录")
      bind("ghp", "<cmd>Gitsigns preview_hunk<cr>", "预览改动块")
      bind("ghs", "<cmd>Gitsigns stage_hunk<cr>", "暂存或取消暂存改动块")
      bind("ghr", "<cmd>Gitsigns reset_hunk<cr>", "还原改动块")
      bind("uw", "<cmd>setlocal wrap!<cr>", "折行")
      bind("ut", function() require("treesitter-context").toggle() end, "切换代码上下文")
      bind("um", "<cmd>RenderMarkdown buf_toggle<cr>", "切换 Markdown 渲染")
      bind("us", "<cmd>setlocal spell!<cr>", "拼写检查")
      bind("uf", function()
        vim.b.autoformat = not vim.b.autoformat
        vim.notify(vim.b.autoformat and "保存时格式化 · 开" or "保存时格式化 · 关")
      end, "切换当前文件保存时格式化")
      bind("uh", function()
        local hint = vim.lsp.inlay_hint
        hint.enable(not hint.is_enabled({ bufnr = 0 }), { bufnr = 0 })
      end, "行内类型提示")
      bind("un", function() Snacks.notifier.hide() end, "清除通知")
    end
  '';
}
