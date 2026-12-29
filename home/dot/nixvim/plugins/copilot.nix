# ---
# Module: NixVim Copilot
# Description: 按需启用当前缓冲区的行内建议和独立对话
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  programs.nixvim = {
    extraPlugins = with pkgs.vimPlugins; [ copilot-lua CopilotChat-nvim ];
    extraConfigLuaPost = ''
      local function eligible(buf)
        local b = vim.bo[buf]
        local name = vim.api.nvim_buf_get_name(buf):lower()
        local file = vim.fs.basename(name)
        return b.buflisted and b.buftype == "" and not b.readonly and name ~= ""
          and b.filetype ~= "bigfile" and not file:match("^%.env")
          and not file:match("%.pem$") and not file:match("%.key$")
          and not name:find("/secrets/", 1, true) and not file:match("^secrets?%.")
          and not file:match("%.sops%.") and not name:find("/.ssh/", 1, true)
      end

      local chat_ready = false
      vim.api.nvim_create_user_command("BufferAI", function(opts)
        local buf = vim.api.nvim_get_current_buf()
        if opts.args == "chat" and chat_ready and vim.bo.filetype == "copilot-chat" then
          return require("CopilotChat").close()
        end
        if not eligible(buf) then
          vim.notify("该缓冲区不启用 AI", vim.log.levels.WARN)
          return
        end
        if opts.args == "chat" then
          local chat = require("CopilotChat")
          if not chat_ready then
            chat.setup({ show_help = true })
            chat_ready = true
          end
          chat.toggle()
          return
        end
        local copilot = require("copilot")
        vim.b.warden_ai = not vim.b.warden_ai
        if not copilot.setup_done then
          copilot.setup({
            copilot_node_command = { "${pkgs.nodejs}/bin/node", "--no-warnings" },
            should_attach = function(id) return vim.b[id].warden_ai == true and eligible(id) end,
            panel = { enabled = false },
            suggestion = {
              enabled = true, auto_trigger = true, hide_during_completion = true,
              keymap = { accept = "<M-l>", accept_word = "<M-w>", dismiss = "<M-e>" },
            },
          })
        end
        if vim.b.warden_ai then
          require("copilot.command").attach({ bufnr = buf })
        else
          require("copilot.command").detach()
        end
        vim.notify(vim.b.warden_ai and "当前文件已启用行内建议" or "当前文件已关闭行内建议")
      end, { nargs = "?" })
    '';
  };
}
