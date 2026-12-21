# ---
# Module: WeChat Surface Colors
# Description: 微信深色窗口底色与浅色阴影兼容
# Scope: Home Manager
# ---

{
  warden.surfaceColors.wechat = {
    # 列表和部分消息气泡共用底色。各通道并非等值灰，必须按原始 RGB 匹配。
    dark = {
      "252526" = "rail";
      "2f2f30" = "list";
      "1e1e1f" = "background";
      "3b3b3d" = "selected";
      "2d2d2d" = "editor";
      "404040" = "selected";
    };
    # 浅色聊天背景、输入框和引用按钮的阴影共用灰阶，逐色替换会截断渐变。
    light = { };
  };
}
