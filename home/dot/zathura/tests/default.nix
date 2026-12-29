# ---
# Module: Zathura Chart Tests
# Description: 验证合成 PDF 的图表区域及两条重着色路径
# Scope: Script
# ---
{ pkgs ? (builtins.getFlake (toString ../../../..)).inputs.nixpkgs.legacyPackages.x86_64-linux }:

pkgs.runCommand "zathura-chart-tests" {
  nativeBuildInputs = with pkgs; [ pkg-config stdenv.cc python3 matugen ];
  buildInputs = with pkgs; [ mupdf glib girara cairo zathuraPkgs.zathura_core.dev ];
} ''
  export HOME="$TMPDIR"
  cat > theme.toml <<EOF
  [config]
  [templates.zathura]
  input_path = "${../zathurarc.template}"
  output_path = "$PWD/warden-theme"
  EOF
  for mode in dark light; do
    matugen -q -c "$PWD/theme.toml" -m "$mode" color hex '#3878ba'
    grep -Ec '^set ([a-z-]+-bg|recolor-(light|dark)color) +"#[0-9a-fA-F]{6}"$' warden-theme | grep -qx 13
    awk '/^set (default-bg|index-bg|recolor-lightcolor) / {print $3}' warden-theme | sort -u > "$mode.bg"
    test "$(wc -l < "$mode.bg")" -eq 1
  done
  test "$(cat dark.bg)" != "$(cat light.bg)"

  cp -r ${pkgs.zathuraPkgs.zathura_pdf_mupdf.src}/zathura-pdf-mupdf .
  cp -r ${pkgs.zathuraPkgs.zathura_core.src}/zathura .
  chmod -R u+w zathura-pdf-mupdf zathura
  patch -p1 < ${../mupdf.patch}
  patch -p1 < ${../recolor.patch}
  cp ${../charts.h} zathura-pdf-mupdf/charts.h
  cp ${pkgs.zathuraPkgs.zathura_core.dev}/include/zathura/zathura-version.h zathura/
  # 直接使用补丁中的扫描线函数，无需启动图形会话。
  sed -n '/^static cairo_user_data_key_t region_key/,/^static void recolor(/p' zathura/render.c | sed '$d' > rows.h
  cc -O2 -UNDEBUG -ffunction-sections -fdata-sections -Wl,--gc-sections -I. -Izathura-pdf-mupdf \
    ${./probe.c} zathura-pdf-mupdf/utils.c -o probe $(pkg-config --cflags --libs mupdf cairo glib-2.0 zathura) -lm
  python3 ${./samples.py}
  ./probe *.pdf
  touch "$out"
''
