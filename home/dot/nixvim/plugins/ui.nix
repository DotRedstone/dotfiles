# ---
# Module: NixVim UI
# Description: 为文件图标和命令行提供界面组件
# Scope: Home Manager
# ---

{ ... }: {
  programs.nixvim.plugins = {
    web-devicons.enable = true;
    noice = {
      enable = true;
      settings = {
        # 命令行使用浮窗，消息、补全和 LSP 文档保留各自的原生行为。
        messages.enabled = false;
        notify.enabled = false;
        popupmenu.enabled = false;
        lsp = {
          progress.enabled = false;
          hover.enabled = false;
          signature.enabled = false;
          message.enabled = false;
        };
        presets.bottom_search = true;
        cmdline.format.cmdline = { pattern = "^:"; icon = ""; lang = "vim"; title = ""; };
        views.cmdline_popup.border = { style = "rounded"; padding = [ 0 1 ]; };
      };
    };
  };
}
