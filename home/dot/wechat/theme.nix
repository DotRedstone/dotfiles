# ---
# Module: WeChat Surface Colors
# Description: 微信深色窗口底色与浅色阴影兼容
# Scope: Home Manager
# ---

{
  warden.surfaceColors.wechat = {
    # 列表、气泡和阴影共用灰色。列表及选中行只在侧栏检测，其余底色也要通过平坦检测。
    flatOnly = true;
    regions = {
      "2f2f30" = "side";
      "3b3b3d" = "side";
      "404040" = "side";
      "111111" = "content";
      "2c2c2c" = "content";
      "303030" = "content";
    };
    # 各通道并非等值灰，必须按原始 RGB 匹配。
    dark = {
      "252526" = "rail";
      "2f2f30" = "list";
      "1e1e1f" = "background";
      "3b3b3d" = "selected";
      "2d2d2d" = "editor";
      "404040" = "selected";
      "111111" = "background";
      "2c2c2c" = "list";
      "303030" = "editor";
    };
    # 浅色聊天背景、输入框和引用按钮的阴影共用灰阶，逐色替换会截断渐变。
    light = { };
  };
}
