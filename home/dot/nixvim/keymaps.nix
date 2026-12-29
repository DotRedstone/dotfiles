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
        if vim.api.nvim_buf_get_name(0) == "" and vim.bo.buftype == "" then
          vim.ui.input({ prompt = "保存到", completion = "file" }, function(path)
            if not path or path == "" or not vim.api.nvim_buf_is_valid(buf) then return end
            vim.api.nvim_buf_call(buf, function()
              local file = vim.fs.normalize(path, { expand_env = false })
              vim.api.nvim_cmd({ cmd = "write", args = { file }, magic = { file = false } }, {})
            end)
            if done and not vim.bo[buf].modified then done(buf) end
          end)
        else
          vim.cmd.update()
          if done and not vim.bo[buf].modified then done(buf) end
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
      map("<M-j>", "<cmd>move .+1<cr>==", "下移行")
      map("<M-k>", "<cmd>move .-2<cr>==", "上移行")
      map("<M-j>", ":move '>+1<cr>gv=gv", "下移选中行", "x")
      map("<M-k>", ":move '<-2<cr>gv=gv", "上移选中行", "x")

      bind("ff", pick("files"), "查找文件")
      bind("fg", pick("grep"), "搜索项目文本")
      bind("fr", pick("recent"), "最近文件")
      bind("fw", pick("grep_word"), "搜索当前词")
      bind("fl", pick("lines"), "搜索当前文件")
      bind("fh", pick("help"), "帮助文档")
      bind("fb", pick("buffers"), "已打开的文件")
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
      bind("gc", pick("git_log"), "Git 日志")
      bind("gs", pick("git_status"), "Git 状态")
      bind("gd", pick("git_diff"), "查看差异")
      bind("ghb", "<cmd>Gitsigns blame_line<cr>", "行提交记录")
      bind("ghp", "<cmd>Gitsigns preview_hunk<cr>", "预览改动块")
      bind("ghs", "<cmd>Gitsigns stage_hunk<cr>", "暂存或取消暂存改动块")
      bind("ghr", "<cmd>Gitsigns reset_hunk<cr>", "还原改动块")
      bind("uw", "<cmd>setlocal wrap!<cr>", "折行")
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
