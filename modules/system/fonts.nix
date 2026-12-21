# ---
# Module: Typography
# Description: System-wide fonts and fontconfig settings
# Scope: System
# ---

{ lib, pkgs, ... }:
let
  cjkUiFonts = [
    "Noto Sans CJK SC"
    "Noto Sans CJK"
    "Noto Sans SC"
    "Noto Sans Mono CJK SC"
    "Noto Sans Mono CJK"
    "Noto Serif CJK SC"
    "Source Han Sans SC"
    "Source Han Sans CN"
    "Source Han Sans"
    "Source Han Serif SC"
    "HarmonyOS Sans SC"
    "HarmonyOS Sans"
    "MiSans"
    "WenQuanYi Micro Hei"
    "文泉驿微米黑"
    "WenQuanYi Zen Hei"
    "文泉驿正黑"
    "Microsoft YaHei"
    "微软雅黑"
    "PingFang SC"
    "苹方-简"
    "Hiragino Sans GB"
    "Heiti SC"
    "STHeiti"
    "SimHei"
    "黑体"
    "SimSun"
    "宋体"
    "NSimSun"
    "新宋体"
    "DengXian"
    "等线"
    "Droid Sans Fallback"
    "Sarasa UI SC"
    "Sarasa Gothic SC"
    "更纱黑体 SC"
  ];

  latinSansFallbackFonts = [
    "DejaVu Sans"
    "Liberation Sans"
    "Arial"
    "Helvetica"
    "Helvetica Neue"
    "Segoe UI"
    "Roboto"
    "Ubuntu"
    "Cantarell"
  ];

  mkFamilyMatch = mode: families: font:
    lib.concatStringsSep "\n          " ([
      "<match target=\"pattern\">"
      "  <test qual=\"any\" name=\"family\">"
      "    <string>${font}</string>"
      "  </test>"
      "  <edit name=\"family\" mode=\"${mode}\" binding=\"strong\">"
    ] ++ map (f: "    <string>${f}</string>") families ++ [
      "  </edit>"
      "</match>"
    ]);
in
{
  fonts = {
    packages = with pkgs; [
      maple-mono.NF
      inter
      (runCommand "mfga-selfuse-font" {} ''
        mkdir -p $out/share/fonts/truetype
        cp ${./fonts/mfga-selfuse}/*.ttf $out/share/fonts/truetype/
      '')
      sarasa-gothic
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      wqy_zenhei
      wqy_microhei
    ];

    fontconfig = {
      enable = true;
      antialias = true;
      subpixel = {
        rgba = "rgb";
        lcdfilter = "default";
      };
      hinting = {
        enable = true;
        style = "slight";
        autohint = false;
      };
      defaultFonts = {
        sansSerif = [ "Maple Mono NF" "FZYJHK B" "Noto Sans CJK SC" ];
        serif     = [ "FZYJHK B" "Noto Serif CJK SC" ];
        monospace = [ "Maple Mono NF" "FZYJHK B" "Sarasa Mono SC" "Noto Sans Mono CJK SC" ];
        emoji     = [ "Noto Color Emoji" ];
      };

      localConf = ''
        <?xml version="1.0"?>
        <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
        <fontconfig>
          <!-- 常见硬编码 CJK UI 字体强优先回退到 FZYJHK B -->
          ${lib.concatMapStringsSep "\n          " (mkFamilyMatch "prepend" [ "FZYJHK B" ]) cjkUiFonts}

          <!-- Noto Sans 保持西文走 Maple Mono NF、中文走 FZYJHK B，与 defaultFonts.sansSerif 一致 -->
          ${mkFamilyMatch "prepend" [ "Maple Mono NF" "FZYJHK B" ] "Noto Sans"}

          <!-- 常见西文无衬线字体在缺字时强绑定补充 FZYJHK B，避免 65-nonlatin 先落回 Noto Sans CJK SC -->
          ${lib.concatMapStringsSep "\n          " (mkFamilyMatch "append" [ "FZYJHK B" ]) latinSansFallbackFonts}

          <match target="pattern">
            <test name="lang" compare="contains">
              <string>zh</string>
            </test>
            <edit name="family" mode="prepend">
              <string>FZYJHK B</string>
            </edit>
          </match>
        </fontconfig>
      '';

      # 52-nixos-default-fonts 与 65-nonlatin 会在 local.conf(51) 之后展开并注入 Noto Sans CJK SC；
      # 在 99 优先级再兜底一次，防止未识别字体名经弱绑定回退时被 Noto Sans CJK SC 抢先。
      confPackages = [
        (pkgs.writeTextDir "etc/fonts/conf.d/99-fzyjhk-fallback.conf" ''
          <?xml version="1.0"?>
          <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
          <fontconfig>
            <match target="pattern">
              <test qual="any" name="family">
                <string>Noto Sans CJK SC</string>
              </test>
              <edit name="family" mode="prepend" binding="strong">
                <string>FZYJHK B</string>
              </edit>
            </match>
            <match target="pattern">
              <test qual="any" name="family">
                <string>Noto Sans Mono CJK SC</string>
              </test>
              <edit name="family" mode="prepend" binding="strong">
                <string>FZYJHK B</string>
              </edit>
            </match>
          </fontconfig>
        '')
      ];
    };
  };
}
