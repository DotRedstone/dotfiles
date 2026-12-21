# ---
# Module: QQ Surface Colors
# Description: 声明 QQ 窗口在明暗模式下的六个原始底色
# Scope: Home Manager
# ---

{
  warden.surfaceColors.QQ = {
    # 登录页和主窗口底色不同。主窗口的侧栏和聊天区共用同一个底色。
    dark = {
      "111111" = "background";
      "222222" = "background";
      "2f2f2f" = "list";
      "303030" = "list";
      "595959" = "title";
      "393939" = "selected";
    };
    light = {
      "eaeaea" = "rail";
      "f7f7f7" = "list";
      "f2f2f2" = "background";
      "fafafa" = "editor";
      "e3e3e3" = "control";
      "dedede" = "selected";
    };
  };
}
