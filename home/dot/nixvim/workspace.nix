# ---
# Module: NixVim Workspace
# Description: 统一导航和会话的项目目录，保留各语言的子项目边界
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.extraConfigLuaPost = ''
    local function enter_project(path)
      if path == "" or path:match("^%a[%w+.-]*://") then return end
      local dir = vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)
      local root = vim.fs.root(dir, { ".git", { "flake.nix", "pyproject.toml", "Cargo.toml", "go.mod",
        "package.json", "CMakeLists.txt", "pom.xml", "build.gradle", "build.gradle.kts" } }) or dir
      if root and vim.fn.isdirectory(root) == 1 and root ~= vim.fn.getcwd() then
        vim.api.nvim_set_current_dir(root)
      end
    end

    -- 单文件首次打开时定位项目。之后不随缓冲区切换而改变终端或搜索范围。
    if vim.fn.argc(-1) == 1 then
      local arg = vim.fn.argv(0, -1)
      if vim.fn.isdirectory(arg) == 1 then
        -- 文件树接管目录缓冲区后会清空名称，先保留显式指定的目录。
        local dir = vim.fn.fnamemodify(arg, ":p")
        vim.api.nvim_create_autocmd("VimEnter", {
          once = true, callback = function() vim.api.nvim_set_current_dir(dir) end,
        })
      else
        vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
          once = true,
          callback = function(ev)
            if vim.bo[ev.buf].buftype == "" then enter_project(vim.api.nvim_buf_get_name(ev.buf)) end
          end,
        })
      end
    end
    vim.api.nvim_create_user_command("ProjectRoot", function()
      enter_project(vim.api.nvim_buf_get_name(0))
      vim.notify(vim.fn.getcwd())
    end, {})

    -- 随手查看单个文件不能覆盖之前保存的分屏布局。
    local sessions = require("persistence")
    sessions.stop()
    vim.api.nvim_create_user_command("ProjectSave", function()
      sessions.save()
      vim.notify("布局已保存 · " .. vim.fn.fnamemodify(vim.fn.getcwd(), ":~"))
    end, {})
    vim.api.nvim_create_user_command("ProjectRestore", function()
      if vim.fn.filereadable(sessions.current()) ~= 1 then
        vim.notify("当前目录和分支没有已保存的布局")
        return
      end
      if #vim.fn.getbufinfo({ bufmodified = 1 }) > 0 then
        vim.notify("请先处理未保存的改动", vim.log.levels.WARN)
        return
      end
      sessions.load()
    end, {})
  '';
}
