# ---
# Module: Camoufox Package
# Description: Prebuilt Camoufox anti-detect browser wrapped in an FHS environment
# Scope: Home Manager
# ---

{
  lib,
  stdenv,
  fetchurl,
  runCommand,
  unzip,
  buildFHSEnv,
  writeShellScript,
  alsa-lib,
  at-spi2-atk,
  cairo,
  cups,
  dbus,
  dbus-glib,
  expat,
  ffmpeg,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gtk3,
  adwaita-icon-theme,
  libGL,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxtst,
  mesa,
  nspr,
  nss,
  pango,
  pciutils,
  systemd,
  wayland,
  zlib,
}:

let
  pname = "camoufox";
  version = "159.0-beta.43";

  src = fetchurl {
    url = "https://github.com/daijro/camoufox/releases/download/v${version}/camoufox-${version}-lin.x86_64.zip";
    hash = "sha256-kxX/M3tzC2l6FymLN1dZRQNqJge4iHWekAvDH3+RDLI=";
  };

  unpacked = runCommand "${pname}-unpacked-${version}" {
    nativeBuildInputs = [ unzip ];
  } ''
    mkdir -p "$out"
    unzip -q "${src}" -d "$out"
    chmod +x "$out/camoufox" "$out/camoufox-bin"

    mkdir -p "$out/fonts-linux"
    for g in L LM LMW LW; do
      if [ -d "$out/fonts/$g" ]; then
        ln -s "$out/fonts/$g" "$out/fonts-linux/$g"
      fi
    done
    if [ -f "$out/fonts/TwemojiMozilla.ttf" ]; then
      ln -s "$out/fonts/TwemojiMozilla.ttf" "$out/fonts-linux/TwemojiMozilla.ttf"
    fi
    sed "s|<dir prefix=\"cwd\">fonts</dir>|<dir>$out/fonts-linux</dir>|g" \
      "$out/fontconfig/linux/fonts.conf" > "$out/fontconfig/linux/fonts-nix.conf"
  '';
in
buildFHSEnv {
  name = pname;

  targetPkgs = _: [
    stdenv.cc.cc.lib
    alsa-lib
    at-spi2-atk
    cairo
    cups
    dbus
    dbus-glib
    expat
    ffmpeg
    fontconfig
    freetype
    gdk-pixbuf
    glib
    gtk3
    adwaita-icon-theme
    libGL
    libva
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxrender
    libxtst
    mesa
    nspr
    nss
    pango
    pciutils
    systemd
    wayland
    zlib
  ];

  extraBwrapArgs = [
    "--ro-bind-try"
    "/etc/1password"
    "/etc/1password"
  ];

  runScript = writeShellScript "camoufox-runner" ''
    export MOZ_ENABLE_WAYLAND="''${MOZ_ENABLE_WAYLAND:-1}"
    export FONTCONFIG_FILE="''${FONTCONFIG_FILE:-${unpacked}/fontconfig/linux/fonts-nix.conf}"
    exec ${unpacked}/camoufox "$@"
  '';

  meta = {
    description = "Open-source anti-detect Firefox fork for isolated browser fingerprints";
    homepage = "https://github.com/daijro/camoufox";
    license = lib.licenses.mpl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = "camoufox";
  };
}
