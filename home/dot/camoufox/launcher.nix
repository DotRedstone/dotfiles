# ---
# Module: Camoufox Profile Launcher
# Description: Per-account isolated Camoufox launcher with persistent fingerprint and proxy
# Scope: Home Manager
# ---

{ pkgs, camoufox, common }:
let
  pythonEnv = pkgs.python3.withPackages (ps: [ ps.browserforge ]);

  launcher = pkgs.writeScriptBin "camoufox-profile" ''
    #!${pythonEnv}/bin/python3
    import argparse
    import importlib.util
    import json
    import os
    import signal
    import subprocess
    import sys

    spec = importlib.util.spec_from_file_location("camoufox_common", "${common}")
    cc = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(cc)

    CAMOUFOX_BIN = "${camoufox}/bin/camoufox"


    def list_profiles() -> int:
        if not cc.BASE_DIR.exists():
            print("No camoufox profiles yet.")
            return 0
        for p in sorted(cc.BASE_DIR.iterdir()):
            if not p.is_dir():
                continue
            meta_file = p / "meta.json"
            fp_file = p / "fingerprint.json"
            proxy = "-"
            tz = "-"
            webgl = "-"
            if meta_file.exists():
                meta = json.loads(meta_file.read_text(encoding="utf-8"))
                proxy = cc.mask_proxy_url(meta.get("proxy"))
            if fp_file.exists():
                fp = json.loads(fp_file.read_text(encoding="utf-8"))
                tz = fp.get("timezone", "-")
                webgl = fp.get("webGl:renderer", "-")
            print(f"{p.name:<20} tz={tz:<20} proxy={proxy:<34} webgl={webgl}")
        return 0


    def main() -> int:
        parser = argparse.ArgumentParser(
            prog="camoufox-profile",
            description="Launch an isolated Camoufox profile with persistent fingerprint and proxy.",
        )
        parser.add_argument("account", nargs="?", help="Account/profile name (e.g. google-01)")
        parser.add_argument("--proxy", help="Proxy URL (e.g. socks5h://user:pass@host:port or http://127.0.0.1:7890)")
        parser.add_argument("--tz", help="IANA timezone (default on init: America/Los_Angeles)")
        parser.add_argument("--locale", help="Locale tag (default on init: en-US)")
        parser.add_argument("--list", action="store_true", help="List existing profiles and exit")
        parser.add_argument("--init-only", action="store_true", help="Initialize profile files without launching browser")
        parser.add_argument("--no-auto-tz", action="store_true", help="Skip auto-calibrating timezone from proxy egress IP")
        qr_group = parser.add_mutually_exclusive_group()
        qr_group.add_argument("--qr-sms-helper", action="store_true", help="Enable Google QR SMS downgrade extension")
        qr_group.add_argument("--no-qr-sms-helper", action="store_true", help="Disable Google QR SMS downgrade extension")
        args, extra = parser.parse_known_args()

        if args.list:
            return list_profiles()
        if not args.account:
            parser.print_help()
            return 2
        if not cc.valid_name(args.account):
            raise SystemExit("Account name may only contain [A-Za-z0-9._-].")

        profile_root = cc.BASE_DIR / args.account
        ff_profile = profile_root / "profile"
        fp_file = profile_root / "fingerprint.json"
        meta_file = profile_root / "meta.json"
        ff_profile.mkdir(parents=True, exist_ok=True)

        meta = json.loads(meta_file.read_text(encoding="utf-8")) if meta_file.exists() else {}
        if args.proxy is not None:
            if args.proxy:
                try:
                    cc.validate_proxy_url(args.proxy)
                except ValueError as exc:
                    raise SystemExit(str(exc))
            meta["proxy"] = args.proxy
        if args.qr_sms_helper:
            meta["qr_sms_helper"] = True
        elif args.no_qr_sms_helper:
            meta["qr_sms_helper"] = False

        if not fp_file.exists():
            fp = cc.generate_fingerprint(args.tz or "America/Los_Angeles", args.locale or "en-US")
            fp_file.write_text(json.dumps(fp, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        else:
            fp = json.loads(fp_file.read_text(encoding="utf-8"))
            fp, changed = cc.sanitize_fingerprint(fp)
            if args.tz and fp.get("timezone") != args.tz:
                fp["timezone"] = args.tz
                changed = True
            if args.locale and fp.get("navigator.language") != args.locale:
                cc.apply_locale_to_fingerprint(fp, args.locale)
                changed = True
            if changed:
                fp_file.write_text(json.dumps(fp, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

        meta_file.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

        proxy_url = meta.get("proxy") or None
        enable_qr = bool(meta.get("qr_sms_helper", False))
        if args.init_only:
            cc.write_user_js(ff_profile, proxy_url, enable_extensions=enable_qr)
            cc.sync_extensions(ff_profile, enabled=enable_qr)
            print(f"Initialized profile {args.account} at {profile_root}")
            return 0

        cc.sync_extensions(ff_profile, enabled=enable_qr)
        extra = extra[1:] if extra and extra[0] == "--" else extra
        cmd = [CAMOUFOX_BIN, "--no-remote", "--profile", str(ff_profile), *extra]

        needs_relay = False
        if proxy_url:
            _, _, _, up_user, up_pass = cc.validate_proxy_url(proxy_url)
            needs_relay = bool(up_user or up_pass)

        relay = None
        try:
            effective_proxy = proxy_url
            if needs_relay:
                relay = cc.LocalAuthRelay(proxy_url)
                effective_proxy = relay.start()

            runtime_fp = fp
            if effective_proxy and not args.no_auto_tz:
                geo = cc.probe_proxy_geo(effective_proxy)
                if geo and geo.get("timezone"):
                    runtime_fp = cc.apply_geo_to_runtime_fp(fp, geo)
                    print(
                        f"[{args.account}] proxy geo: {geo.get('country')}/{geo.get('region')}/{geo.get('city')} tz={geo.get('timezone')}",
                        file=sys.stderr,
                    )

            cc.write_user_js(ff_profile, effective_proxy, enable_extensions=enable_qr)
            env = cc.build_camou_env(runtime_fp)

            if not needs_relay:
                os.execvpe(CAMOUFOX_BIN, cmd, env)
                return 0

            proc = subprocess.Popen(cmd, env=env)
            signal.signal(signal.SIGTERM, lambda *_: proc.terminate())
            return proc.wait()
        finally:
            if relay is not None:
                relay.stop()


    if __name__ == "__main__":
        raise SystemExit(main())
  '';
in
launcher
