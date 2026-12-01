# ---
# Module: Herdr Desktop Package
# Description: Build herdr-desktop 0.1.18 from upstream source
# Scope: Script
# ---

{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  zig_0_16,
  pkg-config,
  clang,
  makeDesktopItem,
  copyDesktopItems,
  cctools,
  fontconfig,
  freetype,
  libxcb,
  libxkbcommon,
  zstd,
  libGL,
  wayland,
  vulkan-loader,
  xdg-utils,
  herdr-core,
  versionCheckHook,
}:
let
  dlopenLibs = [
    libGL
    vulkan-loader
    wayland
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "herdr-desktop";
  version = "0.1.18";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "herdrdev";
    repo = "herdr-app";
    tag = "v${finalAttrs.version}";
    fetchSubmodules = true;
    hash = "sha256-DZ1Fa0dvv+oFabF5aeTlg2BErtnhqPi65jU01IkeIic=";
  };

  cargoHash = "sha256-VvCvQEnkS1ocY6+kRukd4DTiYA99aSA6c4KZmphz24g=";

  zigDeps = zig_0_16.fetchDeps {
    inherit (finalAttrs) pname version;
    src = "${finalAttrs.src}/vendor/ghostty";
    fetchAll = true;
    hash = "sha256-G9xbZ/pyQTDIfzG0h++i70a45zpwyYpZMBZfAnoOQw0=";
  };

  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    clang
    copyDesktopItems
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ cctools ];

  buildInputs = [
    zstd
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    fontconfig
    freetype
    libxcb
    libxkbcommon
  ];

  env.ZIG = lib.getExe zig_0_16;

  postPatch =
    lib.optionalString stdenv.hostPlatform.isLinux ''
      # 禁用内置 Zig runtime，避免与 Rust 链接产生 unwind 冲突
      substituteInPlace vendor/ghostty/src/build/GhosttyLibVt.zig \
        --replace-fail 'lib.bundle_compiler_rt = true;' 'lib.bundle_compiler_rt = false;' \
        --replace-fail 'lib.bundle_ubsan_rt = true;' 'lib.bundle_ubsan_rt = false;'

      substituteInPlace src/links.rs \
        --replace-fail '"xdg-open"' '"${lib.getExe' xdg-utils "xdg-open"}"'
      substituteInPlace vendor/gpui-pre-linux/src/linux/platform.rs \
        --replace-fail 'new_std_command("xdg-open")' 'new_std_command("${lib.getExe' xdg-utils "xdg-open"}")'
    ''
    + lib.optionalString stdenv.hostPlatform.isDarwin ''
      substituteInPlace vendor/ghostty/pkg/apple-sdk/native_link.zig \
        --replace-fail '"/usr/bin/xcrun"' '"xcrun"'
      substituteInPlace vendor/ghostty/src/build/GhosttyLibVt.zig \
        --replace-fail '"/bin/ln"' '"ln"'
      substituteInPlace vendor/ghostty/src/build/LibtoolStep.zig \
        --replace-fail '/bin/cp ' 'cp ' \
        --replace-fail '/usr/bin/ranlib ' 'ranlib '
    ''
    + ''
      # 把注入的 herdr-core 路径加入回退探测列表
      substituteInPlace src/core_bin.rs \
        --replace-fail 'PathBuf::from("/run/current-system/sw/bin"),' \
          'PathBuf::from("/run/current-system/sw/bin"), PathBuf::from("${herdr-core}/bin"),'

      substituteInPlace defaults/frame/settings/main.js \
        --replace-fail '"A build from source: it updates with git, not here."' \
          '"Managed by nix: update it there."'
    '';

  preBuild = ''
    export ZIG_GLOBAL_CACHE_DIR=$(mktemp -d)
    cp -rL ${finalAttrs.zigDeps} "$ZIG_GLOBAL_CACHE_DIR/p"
    chmod -R u+w "$ZIG_GLOBAL_CACHE_DIR/p"
  '';

  doCheck = false;

  desktopItems = lib.optionals stdenv.hostPlatform.isLinux [
    (makeDesktopItem {
      name = "herdr-app";
      desktopName = "Herdr";
      comment = "Terminals and coding agents that keep running";
      exec = "herdr-app";
      icon = "herdr-app";
      terminal = false;
      categories = [ "Development" ];
      startupWMClass = "herdr-app";
    })
  ];

  postInstall = ''
    install -Dm644 LICENSE THIRD-PARTY-NOTICES -t $out/share/licenses/herdr-desktop
  ''
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm644 assets/icons/herdr-ui-icon-clean.svg \
      $out/share/icons/hicolor/scalable/apps/herdr-app.svg
  ''
  + lib.optionalString stdenv.hostPlatform.isDarwin ''
    app=$out/Applications/Herdr.app
    mkdir -p $app/Contents/MacOS $app/Contents/Resources
    mv $out/bin/herdr-app $app/Contents/MacOS/Herdr
    ln -s $app/Contents/MacOS/Herdr $out/bin/herdr-app
    cp assets/icons/Herdr.icns $app/Contents/Resources/Herdr.icns
    sed -n '/<?xml/,/<\/plist>/p' scripts/install-macos > $app/Contents/Info.plist
  '';

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --add-rpath ${lib.makeLibraryPath dlopenLibs} $out/bin/herdr-app
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Desktop app for persistent terminals and coding agents";
    homepage = "https://github.com/herdrdev/herdr-app";
    changelog = "https://github.com/herdrdev/herdr-app/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = with lib.licenses; [
      asl20
      ofl
      mit
    ];
    mainProgram = "herdr-app";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
