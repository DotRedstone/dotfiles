# ---
# Module: NixVim Preview
# Description: 只读预览单个文件，按需从原位置进入完整编辑器
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  preview = pkgs.writeText "nview.lua" ''
    vim.o.modeline = false
    vim.o.autoread = false
    vim.o.undofile = false
    vim.o.termguicolors = true
    vim.o.number = true
    vim.o.showmode = false
    vim.o.laststatus = 2
    vim.o.scrolloff = 5
    vim.o.ignorecase = true
    vim.o.smartcase = true
    vim.o.mouse = "a"
    local function status()
      local keys = vim.o.columns >= 84 and "/ 搜索   w 折行   r 重读   " or ""
      local pos = vim.o.columns >= 52 and "   %l:%c  %p%%  " or " "
      vim.o.statusline = " %#NviewCap#%#NviewChip# 只读 %#NviewCap#%#StatusLine# %<%t %= "
        .. keys .. "%#NviewCap#%#NviewChip# e 编辑   q 退出 %#NviewCap#%#StatusLine#" .. pos
    end
    status()
    vim.api.nvim_create_autocmd("VimResized", { callback = status })

    -- 只解析模板产生的色值，不执行用户目录中的 Lua。
    local path = vim.fn.expand("~/.cache/nvim_colors.lua")
    local p = {}
    if vim.fn.filereadable(path) == 1 then
      for _, line in ipairs(vim.fn.readfile(path, "", 80)) do
        local key, hex = line:match('^%s*([%w_]+)%s*=%s*"(#%x%x%x%x%x%x)"')
        if key then p[key] = hex end
      end
    end
    if p.base and p.text and p.primary then
      local set = vim.api.nvim_set_hl
      set(0, "Normal", { fg = p.text, bg = p.base })
      set(0, "LineNr", { fg = p.subtext0, bg = p.base })
      set(0, "StatusLine", { fg = p.subtext0 or p.text, bg = p.base })
      set(0, "NviewCap", { fg = p.primary_container or p.primary, bg = p.base })
      set(0, "NviewChip", { fg = p.on_primary_container or p.base, bg = p.primary_container or p.primary, bold = true })
      set(0, "Search", { fg = p.on_primary, bg = p.primary })
      set(0, "Visual", { fg = p.on_primary_container, bg = p.primary_container })
      for group, color in pairs({ Statement = p.primary, PreProc = p.primary, Type = p.secondary,
        Identifier = p.secondary, Constant = p.tertiary, Comment = p.subtext0, Special = p.tertiary }) do
        set(0, group, { fg = color })
      end
    else
      vim.api.nvim_set_hl(0, "NviewChip", { link = "Visual" })
      vim.api.nvim_set_hl(0, "NviewCap", { link = "StatusLine" })
    end
    -- 预览期间可能发生原子替换。只记录元数据，避免复制大型文件。
    local function version(path)
      local s = vim.uv.fs_stat(path)
      if s and s.type == "file" and vim.uv.fs_access(path, "R") then
        return { s.dev, s.ino, s.size, s.mtime, s.ctime }
      end
    end
    local function warn(msg)
      vim.api.nvim_echo({ { msg, "WarningMsg" } }, false, {})
    end
    local original = vim.fn.simplify(vim.env.NVIEW_FILE)
    local snapshot
    vim.api.nvim_create_autocmd("BufReadPre", {
      callback = function(ev)
        if vim.api.nvim_buf_get_name(ev.buf) == original then snapshot = version(original) end
      end,
    })
    vim.api.nvim_create_autocmd("FileChangedShell", {
      callback = function()
        vim.v.fcs_choice = ""
        warn("磁盘文件已变化，按 r 重读或 q 退出")
      end,
    })
    vim.api.nvim_create_autocmd("BufReadPost", {
      callback = function(ev)
        local size = vim.fn.getfsize(ev.file)
        vim.treesitter.stop(ev.buf)
        if size > 1048576 or size / vim.api.nvim_buf_line_count(ev.buf) > 1000 then
          vim.wo.wrap = false
          vim.bo.syntax = ""
          return
        end
        local ft = vim.filetype.match({ buf = ev.buf })
        if ft then
          vim.bo.filetype = ft
          if not pcall(vim.treesitter.start, ev.buf) then
            vim.cmd("syntax enable")
            vim.bo.syntax = ft
          end
        end
      end,
    })
    vim.keymap.set("n", "q", "<cmd>qa<cr>")
    vim.keymap.set("n", "w", "<cmd>setlocal wrap!<cr>")
    local function open_file(edit)
      if vim.api.nvim_buf_get_name(0) ~= original or vim.bo.modified then
        return warn("预览缓冲区已变化，已取消操作")
      end
      local current = version(original)
      if not current then return warn("文件已移走或不可读，保留当前预览") end
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      if not edit then
        vim.cmd.edit({ bang = true })
        vim.fn.cursor(row, col + 1)
        return
      end
      if not vim.deep_equal(current, snapshot) then
        local choice = vim.fn.confirm("文件已在外部修改，打开磁盘上的新版本？", "打开(&Y)\n取消(&N)", 2)
        if choice ~= 1 then return end
        if not vim.deep_equal(current, version(original)) then return warn("文件再次变化，请按 r 重读") end
      end
      if vim.fn.writefile({ row .. " " .. (col + 1) }, vim.env.NVIEW_CURSOR) == 0 then
        vim.cmd("qa")
      end
    end
    vim.keymap.set("n", "r", function() open_file(false) end)
    vim.keymap.set("n", "e", function() open_file(true) end)
  '';
in
{
  xdg.desktopEntries.nview = {
    name = "Neovim 只读预览";
    exec = "nview %f";
    icon = "nvim";
    terminal = true;
    categories = [ "Utility" "Viewer" ];
    mimeType = [ "text/plain" ];
  };

  home.packages = [
    (pkgs.writeShellScriptBin "nview" ''
      set -eu
      if [ "$#" != 1 ] || [ ! -f "$1" ] || [ ! -r "$1" ]; then
        echo "用法：nview <可读文件>" >&2
        exit 2
      fi
      file="$1"
      case "$file" in /*) ;; *) file="$PWD/$file" ;; esac
      pos=$(${pkgs.coreutils}/bin/mktemp)
      trap '${pkgs.coreutils}/bin/unlink "$pos"' EXIT
      # 跳过默认的文件类型检测，避免大文件在 BufReadPost 之后重新启用高亮。
      NVIEW_FILE="$file" NVIEW_CURSOR="$pos" ${pkgs.neovim-unwrapped}/bin/nvim -u NONE --cmd "luafile ${preview}" -R -M -n -i NONE -- "$file"
      if read -r line col < "$pos" && [[ $line =~ ^[0-9]+$ && $col =~ ^[0-9]+$ ]]; then
        if [ ! -f "$file" ] || [ ! -r "$file" ]; then
          echo "文件已移走或不可读，取消编辑" >&2
          exit 1
        fi
        ${pkgs.coreutils}/bin/unlink "$pos"
        trap - EXIT
        exec nvim -c "call cursor($line,$col)" -- "$file"
      fi
    '')
  ];
}
