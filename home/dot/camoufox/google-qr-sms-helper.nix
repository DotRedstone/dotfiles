# ---
# Module: Camoufox Extension - Google QR SMS Helper
# Description: Package yiiiu/google-qr-sms-helper as an MV2 XPI with jsQR fallback for Camoufox
# Scope: Home Manager
# ---

{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  zip,
}:

let
  addonId = "google-qr-sms-helper@yiiiu.github.io";

  src = fetchFromGitHub {
    owner = "yiiiu";
    repo = "google-qr-sms-helper";
    rev = "5ea1fd6d148004ba1b739a018155241fa9f8c98c";
    hash = "sha256-6QV2udIR3ZL4ZpwnXRwbEoZQZCqFY3F93z6hSC6cX84=";
  };

  jsqrSrc = fetchurl {
    url = "https://registry.npmjs.org/jsqr/-/jsqr-1.4.0.tgz";
    hash = "sha256-tSmbN5F6H+eoyrndXMa4rM+CZjrdgKvlv3dhqSHMZgI=";
  };

  manifest = builtins.toJSON {
    manifest_version = 2;
    name = "Google QR 自动降级短信助手";
    version = "1.1.0";
    description = "自动识别 Google 验证二维码、注入 [3,null,4] 降级状态，并在全链路 (含 batchexecute 提交验证码接口) 保持 iPad Mini 环境";
    browser_specific_settings = {
      gecko = {
        id = addonId;
      };
    };
    permissions = [
      "declarativeNetRequest"
      "declarativeNetRequestWithHostAccess"
      "storage"
      "https://accounts.google.com/*"
      "https://console.cloud.google.com/*"
      "https://g.co/*"
    ];
    background = {
      scripts = [ "background.js" ];
    };
    content_scripts = [
      {
        matches = [ "https://accounts.google.com/*" ];
        js = [ "ua_spoof.js" ];
        run_at = "document_start";
        world = "MAIN";
      }
      {
        matches = [
          "https://accounts.google.com/*"
          "https://console.cloud.google.com/*"
        ];
        js = [
          "jsQR.js"
          "barcode_polyfill.js"
          "content.js"
        ];
        run_at = "document_idle";
      }
    ];
  };

  manifestFile = builtins.toFile "manifest.json" manifest;

  barcodePolyfill = builtins.toFile "barcode_polyfill.js" ''
    (() => {
      if ("BarcodeDetector" in window || typeof jsQR !== "function") {
        return;
      }

      window.BarcodeDetector = class BarcodeDetector {
        async detect(source) {
          let width = 0;
          let height = 0;
          let imageData = null;

          if (source instanceof HTMLCanvasElement) {
            width = source.width;
            height = source.height;
            const ctx = source.getContext("2d");
            if (ctx && width > 0 && height > 0) {
              imageData = ctx.getImageData(0, 0, width, height);
            }
          } else {
            width = source.naturalWidth || source.width || source.clientWidth || 0;
            height = source.naturalHeight || source.height || source.clientHeight || 0;
            if (width > 0 && height > 0) {
              const canvas = document.createElement("canvas");
              canvas.width = width;
              canvas.height = height;
              const ctx = canvas.getContext("2d");
              if (ctx) {
                ctx.fillStyle = "#fff";
                ctx.fillRect(0, 0, width, height);
                ctx.drawImage(source, 0, 0, width, height);
                imageData = ctx.getImageData(0, 0, width, height);
              }
            }
          }

          if (!imageData) {
            return [];
          }

          const code = jsQR(imageData.data, imageData.width, imageData.height);
          if (code && code.data) {
            return [{ rawValue: code.data, format: "qr_code" }];
          }
          return [];
        }
      };
    })();
  '';
in
stdenvNoCC.mkDerivation {
  pname = "camoufox-google-qr-sms-helper";
  version = "1.1.0-unstable-2026-11-29";

  dontUnpack = true;
  nativeBuildInputs = [ zip ];

  buildPhase = ''
    runHook preBuild

    mkdir -p ext
    cp ${src}/background.js ${src}/content.js ${src}/ua_spoof.js ${src}/LICENSE ext/
    if [ -d "${src}/assets" ]; then
      cp -r "${src}/assets" ext/
    fi
    chmod -R u+w ext

    tar -xzf "${jsqrSrc}" --strip-components=2 -C ext package/dist/jsQR.js
    cp "${barcodePolyfill}" ext/barcode_polyfill.js
    cp "${manifestFile}" ext/manifest.json

    # Firefox MV2 expects browser.runtime.sendMessage() for async/await Promise resolution.
    substituteInPlace ext/content.js \
      --replace-fail "chrome.runtime.sendMessage(" "(typeof browser !== 'undefined' ? browser : chrome).runtime.sendMessage("

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    (cd ext && zip -rq "$out/${addonId}.xpi" .)

    runHook postInstall
  '';

  passthru = {
    inherit addonId;
    xpiName = "${addonId}.xpi";
  };

  meta = {
    description = "Camoufox MV2 extension package for yiiiu/google-qr-sms-helper";
    homepage = "https://github.com/yiiiu/google-qr-sms-helper";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
