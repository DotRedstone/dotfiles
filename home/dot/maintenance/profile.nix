# ---
# Module: Home Manager Profile
# Description: 使用 Nix 的 profile add 命令安装用户环境
# Scope: Home Manager
# ---

{ lib, ... }: {
  # 上游改用 profile add 后可移除。只更新安装步骤及其报错提示，保留原有 DAG 和回退逻辑。
  options.home.activation = lib.mkOption {
    apply = steps: steps // lib.optionalAttrs (steps ? installPackages) {
      installPackages = steps.installPackages // {
        data = builtins.replaceStrings [ "profile install" ] [ "profile add" ] steps.installPackages.data;
      };
    };
  };
}
