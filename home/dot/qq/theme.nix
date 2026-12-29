# ---
# Module: QQ Surface Colors
# Description: 按 QQ 主背景、标题栏与侧栏的形状选择底色
# Scope: Home Manager
# ---

{
  warden.surfaceColors.QQ = {
    # 搜索框和选中行高度不足以通过主背景的纵向采样。标题灰仅匹配顶部横条。
    flatOnly = true;
    regions = {
      "595959" = "top";
      "2f2f2f" = "side";
      "303030" = "side";
    };
    dark = {
      "111111" = "background";
      "222222" = "background";
      "2f2f2f" = "list";
      "303030" = "list";
      "595959" = "title";
    };
    light = {
      "eaeaea" = "rail";
      "f7f7f7" = "list";
      "f2f2f2" = "background";
    };
  };
}
