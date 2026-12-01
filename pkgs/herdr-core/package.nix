# ---
# Module: Herdr Core Package
# Description: Build herdr-core 0.1.22 from upstream source for persistent terminal backend
# Scope: Script
# ---

{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  zig_0_16,
  cctools,
  installAgentSkills,
  coreutils,
  curl,
  libarchive,
  versionCheckHook,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "herdr-core";
  version = "0.1.22";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "herdrdev";
    repo = "herdr-core";
    tag = "v${finalAttrs.version}";
    fetchSubmodules = true;
    hash = "sha256-di4jTvmZrMnXCMBli18HCAAKmC23VaydWL1to87y2Ms=";
  };

  cargoLock.lockFile = ./Cargo.lock;

  # 与 herdr-desktop 0.1.18 的 vendor/ghostty/build.zig.zon 完全一致，复用同 hash 的 FOD 输出
  zigDeps = zig_0_16.fetchDeps {
    name = "herdr-desktop-0.1.18";
    inherit (finalAttrs) pname version;
    src = "${finalAttrs.src}/vendor/ghostty";
    fetchAll = true;
    hash = "sha256-G9xbZ/pyQTDIfzG0h++i70a45zpwyYpZMBZfAnoOQw0=";
  };

  nativeBuildInputs = [
    installAgentSkills
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ cctools ];

  env = {
    ZIG = lib.getExe zig_0_16;
  }
  // lib.optionalAttrs stdenv.hostPlatform.isLinux {
    NIX_SET_BUILD_ID = "1";
    NIX_LDFLAGS = "--strip-debug";
  };

  postPatch =
    lib.optionalString stdenv.hostPlatform.isLinux ''
      # 禁用内置 Zig runtime，避免与 Rust 链接产生 unwind 冲突
      substituteInPlace vendor/ghostty/src/build/GhosttyLibVt.zig \
        --replace-fail 'lib.bundle_compiler_rt = true;' 'lib.bundle_compiler_rt = false;' \
        --replace-fail 'lib.bundle_ubsan_rt = true;' 'lib.bundle_ubsan_rt = false;'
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
      substituteInPlace crates/herdr-core/src/releases.rs \
        --replace-fail 'Command::new("curl")' 'Command::new("${lib.getExe curl}")' \
        --replace-fail 'run("sha256sum"' 'run("${lib.getExe' coreutils "sha256sum"}"' \
        --replace-fail '_ => "tar".into()' '_ => "${lib.getExe' libarchive "bsdtar"}".into()'

      # 同架构远端机器统一拉取静态 release 二进制，避免引用本地 /nix/store 路径
      substituteInPlace crates/herdr-core/src/machines.rs \
        --replace-fail 'let bin = if there == here && (' 'let bin = if false && ('
    '';

  preBuild = ''
    export ZIG_GLOBAL_CACHE_DIR=$(mktemp -d)
    cp -rL ${finalAttrs.zigDeps} "$ZIG_GLOBAL_CACHE_DIR/p"
    chmod -R u+w "$ZIG_GLOBAL_CACHE_DIR/p"
  '';

  doCheck = false;

  dontInstallAgentSkills = true;

  postInstall = ''
    ln -s herdr-core $out/bin/hc
    installSkill skills/herdr-core
    install -Dm644 LICENSE crates/herdr-core/THIRD-PARTY-NOTICES -t $out/share/licenses/herdr-core
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Persistent terminal and coding agent backend for Herdr";
    homepage = "https://github.com/herdrdev/herdr-core";
    license = with lib.licenses; [
      asl20
      mit
    ];
    mainProgram = "hc";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
