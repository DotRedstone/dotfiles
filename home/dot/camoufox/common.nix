# ---
# Module: Camoufox Shared Library
# Description: Shared fingerprint, user.js, and local auth-relay logic for Camoufox launcher and GUI
# Scope: Home Manager
# ---

{ pkgs, defaultExtensions ? [ ], extensions ? [ ] }:
pkgs.writeText "camoufox_common.py" ''
import asyncio
import base64
import hashlib
import json
import os
import pathlib
import re
import shutil
import socket
import struct
import subprocess
import threading
from urllib.parse import unquote, urlparse

from browserforge.fingerprints import FingerprintGenerator

BASE_DIR = pathlib.Path.home() / ".local" / "share" / "camoufox-profiles"
CHUNK_SIZE = 2048
SUPPORTED_SCHEMES = ("socks5", "socks5h", "socks", "http", "https")
CURL_BIN = "${pkgs.curl}/bin/curl"
CAMOUFOX_MAJOR = "159.0"
LINUX_STANDARD_FONTS = [
    "Arimo",
    "C059",
    "Caladea",
    "Cantarell",
    "Carlito",
    "Cousine",
    "DejaVu Sans",
    "DejaVu Sans Mono",
    "DejaVu Serif",
    "Droid Sans Fallback",
    "Fira Mono",
    "Fira Sans",
    "FreeMono",
    "FreeSans",
    "FreeSerif",
    "Liberation Mono",
    "Liberation Sans",
    "Liberation Serif",
    "Nimbus Mono PS",
    "Nimbus Roman",
    "Nimbus Sans",
    "Noto Color Emoji",
    "Noto Mono",
    "Noto Sans",
    "Noto Sans CJK SC",
    "Noto Serif",
    "Open Sans",
    "Roboto",
    "Tinos",
    "Ubuntu",
    "Ubuntu Mono",
]
LOCALE_ENV_MAP = {
    "en-US": "en_US.UTF-8",
    "en-GB": "en_GB.UTF-8",
    "en-SG": "en_SG.UTF-8",
    "ja-JP": "ja_JP.UTF-8",
    "de-DE": "de_DE.UTF-8",
    "zh-HK": "zh_HK.UTF-8",
    "zh-TW": "zh_TW.UTF-8",
    "zh-CN": "zh_CN.UTF-8",
}
DEFAULT_EXTENSIONS = [
${pkgs.lib.concatMapStringsSep "\n" (ext: ''    ("${ext.xpiName}", "${ext}/${ext.xpiName}"),'') defaultExtensions}
]
BUNDLED_EXTENSIONS = [
${pkgs.lib.concatMapStringsSep "\n" (ext: ''    ("${ext.xpiName}", "${ext}/${ext.xpiName}"),'') extensions}
]


def valid_name(name: str) -> bool:
    return bool(re.fullmatch(r"[A-Za-z0-9._-]+", name))


def validate_proxy_url(proxy_url: str) -> tuple[str, str, int, str, str]:
    parsed = urlparse(proxy_url)
    scheme = (parsed.scheme or "").lower()
    host = parsed.hostname
    port = parsed.port
    if scheme not in SUPPORTED_SCHEMES or not host or not port:
        raise ValueError(
            f"代理格式无效: {proxy_url!r}（示例: socks5h://user:pass@host:port 或 http://127.0.0.1:7890）"
        )
    user = unquote(parsed.username) if parsed.username is not None else ""
    password = unquote(parsed.password) if parsed.password is not None else ""
    return scheme, host, port, user, password


def mask_proxy_url(proxy_url: str | None) -> str:
    if not proxy_url:
        return "直连"
    try:
        scheme, host, port, user, password = validate_proxy_url(proxy_url)
    except ValueError:
        return proxy_url
    if user or password:
        auth = f"{user}:***@" if password else f"{user}@"
        return f"{scheme}://{auth}{host}:{port}"
    return f"{scheme}://{host}:{port}"


def _accept_language(locale: str) -> str:
    lang, _, _ = locale.partition("-")
    if lang.lower() == "en":
        return f"{locale},{lang};q=0.9"
    return f"{locale},{lang};q=0.9,en;q=0.8"


def normalize_ua(ua: str) -> str:
    cleaned = re.sub(r"\bUbuntu;\s*", "", ua or "").strip()
    if "Firefox/" not in cleaned or "X11" not in cleaned:
        return f"Mozilla/5.0 (X11; Linux x86_64; rv:{CAMOUFOX_MAJOR}) Gecko/20100101 Firefox/{CAMOUFOX_MAJOR}"
    return cleaned


def apply_locale_to_fingerprint(fp: dict, locale: str) -> None:
    lang, _, region = locale.partition("-")
    fp["navigator.language"] = locale
    fp["locale:language"] = lang
    fp["locale:region"] = region or "US"
    fp["locale:all"] = f"{locale}, {lang}" if lang and lang.lower() != locale.lower() else locale
    fp["headers.Accept-Language"] = _accept_language(locale)


def generate_fingerprint(tz: str, locale: str) -> dict:
    gen = FingerprintGenerator(browser="firefox", os="linux")
    fp = gen.generate()
    for _ in range(7):
        if fp.videoCard and fp.videoCard.vendor and "intel" in fp.videoCard.vendor.lower():
            break
        fp = gen.generate()

    ua = normalize_ua(fp.navigator.userAgent or "")
    width = int(fp.screen.width or 1920)
    height = int(fp.screen.height or 1080)
    if width < 1920 or height < 1080:
        width, height = 1920, 1080

    cfg = {
        "navigator.userAgent": ua,
        "navigator.appVersion": "5.0 (X11)",
        "navigator.platform": fp.navigator.platform or "Linux x86_64",
        "navigator.oscpu": fp.navigator.oscpu or "Linux x86_64",
        "navigator.hardwareConcurrency": int(fp.navigator.hardwareConcurrency or 8),
        "screen.width": width,
        "screen.height": height,
        "screen.availWidth": width,
        "screen.availHeight": height - 40,
        "screen.availTop": 0,
        "screen.availLeft": 0,
        "screen.colorDepth": int(fp.screen.colorDepth or 24),
        "screen.pixelDepth": int(fp.screen.pixelDepth or 24),
        "window.devicePixelRatio": 1.0,
        "headers.User-Agent": ua,
        "timezone": tz,
        "fonts": list(LINUX_STANDARD_FONTS),
    }
    apply_locale_to_fingerprint(cfg, locale)
    if fp.videoCard and fp.videoCard.vendor and "intel" in fp.videoCard.vendor.lower():
        cfg["webGl:vendor"] = fp.videoCard.vendor
        cfg["webGl:renderer"] = fp.videoCard.renderer or "Intel(R) HD Graphics, or similar"
    else:
        cfg["webGl:vendor"] = "Intel"
        cfg["webGl:renderer"] = "Intel(R) HD Graphics, or similar"
    return cfg


def sanitize_fingerprint(fp: dict) -> tuple[dict, bool]:
    out = dict(fp)
    ua = normalize_ua(out.get("navigator.userAgent") or out.get("headers.User-Agent") or "")
    out["navigator.userAgent"] = ua
    out["headers.User-Agent"] = ua
    out["navigator.appVersion"] = "5.0 (X11)"

    base_locale = (
        out.get("navigator.language")
        or str(out.get("locale:all") or "en-US").split(",")[0].strip()
        or "en-US"
    )
    apply_locale_to_fingerprint(out, base_locale)

    width = int(out.get("screen.width") or 0)
    height = int(out.get("screen.height") or 0)
    if width < 1920 or height < 1080:
        width, height = 1920, 1080
        out["screen.width"] = width
        out["screen.height"] = height
    avail_height = int(out.get("screen.availHeight") or 0)
    if avail_height <= 0 or avail_height >= height:
        out["screen.availHeight"] = height - 40
    out["screen.availWidth"] = width
    out["screen.availTop"] = 0
    out["screen.availLeft"] = 0
    out["window.devicePixelRatio"] = 1.0

    if not out.get("fonts"):
        out["fonts"] = list(LINUX_STANDARD_FONTS)

    vendor = str(out.get("webGl:vendor") or "")
    renderer = str(out.get("webGl:renderer") or "")
    if "nvidia" in vendor.lower() or "nvidia" in renderer.lower():
        out["webGl:vendor"] = "Intel"
        out["webGl:renderer"] = "Intel(R) HD Graphics, or similar"

    return out, (out != fp)


def _sha256_file(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _install_extension_list(ext_dir: pathlib.Path, items: list[tuple[str, str]]) -> None:
    if not items:
        return
    ext_dir.mkdir(parents=True, exist_ok=True)
    for xpi_name, src_str in items:
        src = pathlib.Path(src_str)
        dst = ext_dir / xpi_name
        if dst.exists() and _sha256_file(dst) == _sha256_file(src):
            continue
        tmp = ext_dir / f".{xpi_name}.tmp"
        shutil.copyfile(src, tmp)
        os.replace(tmp, dst)


def sync_extensions(profile_dir: pathlib.Path, enabled: bool = False) -> None:
    ext_dir = profile_dir / "extensions"
    _install_extension_list(ext_dir, DEFAULT_EXTENSIONS)
    if not BUNDLED_EXTENSIONS:
        return
    if not enabled:
        for xpi_name, _ in BUNDLED_EXTENSIONS:
            dst = ext_dir / xpi_name
            if dst.exists():
                dst.unlink()
        return
    _install_extension_list(ext_dir, BUNDLED_EXTENSIONS)


def write_user_js(profile_dir: pathlib.Path, proxy_url: str | None, enable_extensions: bool = False) -> None:
    lines = [
        'user_pref("media.peerconnection.ice.no_host", false);',
        'user_pref("media.peerconnection.ice.default_address_only", true);',
        'user_pref("media.peerconnection.ice.proxy_only_if_behind_proxy", true);',
        'user_pref("media.peerconnection.ice.proxy_only_if_pbmode", true);',
        'user_pref("media.peerconnection.ice.obfuscate_host_addresses", true);',
        'user_pref("network.proxy.socks_remote_dns", true);',
        'user_pref("network.dns.disableIPv6", true);',
        'user_pref("geo.enabled", false);',
    ]
    if DEFAULT_EXTENSIONS or enable_extensions:
        lines.append('user_pref("extensions.autoDisableScopes", 0);')
    if enable_extensions:
        lines.append('user_pref("xpinstall.signatures.required", false);')
    if proxy_url:
        scheme, host, port, _, _ = validate_proxy_url(proxy_url)
        lines.append('user_pref("network.proxy.type", 1);')
        if scheme in ("socks5", "socks5h", "socks"):
            lines.extend([
                f'user_pref("network.proxy.socks", "{host}");',
                f'user_pref("network.proxy.socks_port", {port});',
                'user_pref("network.proxy.socks_version", 5);',
                'user_pref("network.proxy.http", "");',
                'user_pref("network.proxy.http_port", 0);',
                'user_pref("network.proxy.ssl", "");',
                'user_pref("network.proxy.ssl_port", 0);',
            ])
        else:
            lines.extend([
                f'user_pref("network.proxy.http", "{host}");',
                f'user_pref("network.proxy.http_port", {port});',
                f'user_pref("network.proxy.ssl", "{host}");',
                f'user_pref("network.proxy.ssl_port", {port});',
                'user_pref("network.proxy.socks", "");',
                'user_pref("network.proxy.socks_port", 0);',
            ])
    else:
        lines.extend([
            'user_pref("network.proxy.type", 0);',
            'user_pref("network.proxy.socks", "");',
            'user_pref("network.proxy.socks_port", 0);',
            'user_pref("network.proxy.http", "");',
            'user_pref("network.proxy.http_port", 0);',
            'user_pref("network.proxy.ssl", "");',
            'user_pref("network.proxy.ssl_port", 0);',
        ])

    # 只接管本模块创建的界面样式链接，已有个人样式保持原样。
    theme = pathlib.Path.home() / ".config/camoufox/warden.css"
    chrome = profile_dir / "chrome" / "userChrome.css"
    if theme.is_file() and not chrome.parent.is_symlink():
        try:
            chrome.parent.mkdir(exist_ok=True)
            if not chrome.exists() and not chrome.is_symlink():
                chrome.symlink_to(theme)
            if chrome.is_symlink() and chrome.readlink() == theme:
                lines.append('user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);')
        except OSError:
            pass

    (profile_dir / "user.js").write_text("\n".join(lines) + "\n", encoding="utf-8")


def probe_proxy_geo(proxy_url: str | None, timeout: float = 4.0) -> dict | None:
    if not proxy_url:
        return None
    relay = None
    try:
        scheme, host, port, user, password = validate_proxy_url(proxy_url)
        if user or password:
            relay = LocalAuthRelay(proxy_url)
            local_url = relay.start()
            scheme, host, port, _, _ = validate_proxy_url(local_url)
        flag = "--socks5-hostname" if scheme in ("socks5", "socks5h", "socks") else "-x"
        res = subprocess.run(
            [CURL_BIN, "-sS", "--max-time", str(timeout), flag, f"{host}:{port}", "https://ipinfo.io/json"],
            capture_output=True,
            text=True,
        )
        if res.returncode != 0 or not res.stdout.strip():
            return None
        data = json.loads(res.stdout)
        lat, lon = None, None
        loc = str(data.get("loc") or "")
        if "," in loc:
            lat_s, lon_s = loc.split(",", 1)
            lat, lon = float(lat_s), float(lon_s)
        return {
            "ip": data.get("ip"),
            "country": data.get("country"),
            "region": data.get("region"),
            "city": data.get("city"),
            "timezone": data.get("timezone"),
            "latitude": lat,
            "longitude": lon,
        }
    except Exception:
        return None
    finally:
        if relay is not None:
            relay.stop()


def apply_geo_to_runtime_fp(fp: dict, geo: dict) -> dict:
    out = dict(fp)
    if geo.get("timezone"):
        out["timezone"] = geo["timezone"]
    if geo.get("latitude") is not None and geo.get("longitude") is not None:
        out["geolocation:latitude"] = float(geo["latitude"])
        out["geolocation:longitude"] = float(geo["longitude"])
        out["geolocation:accuracy"] = 50.0
    return out


def build_camou_env(fp: dict) -> dict[str, str]:
    env = os.environ.copy()
    for k in list(env):
        if k.startswith("CAMOU_CONFIG"):
            del env[k]
    env.pop("LANGUAGE", None)
    if fp.get("timezone"):
        env["TZ"] = str(fp["timezone"])
    nav_lang = str(fp.get("navigator.language") or "en-US")
    sys_locale = LOCALE_ENV_MAP.get(nav_lang, "en_US.UTF-8")
    env["LANG"] = sys_locale
    env["LC_ALL"] = sys_locale
    payload = json.dumps(fp, separators=(",", ":"))
    for idx in range(0, len(payload), CHUNK_SIZE):
        env[f"CAMOU_CONFIG_{(idx // CHUNK_SIZE) + 1}"] = payload[idx : idx + CHUNK_SIZE]
    return env


async def _pipe(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        while True:
            data = await reader.read(65536)
            if not data:
                break
            writer.write(data)
            await writer.drain()
    except (OSError, asyncio.CancelledError):
        pass
    finally:
        try:
            writer.close()
        except OSError:
            pass


async def _relay_bidirectional(
    c_reader: asyncio.StreamReader,
    c_writer: asyncio.StreamWriter,
    u_reader: asyncio.StreamReader,
    u_writer: asyncio.StreamWriter,
) -> None:
    t1 = asyncio.create_task(_pipe(c_reader, u_writer))
    t2 = asyncio.create_task(_pipe(u_reader, c_writer))
    await asyncio.gather(t1, t2, return_exceptions=True)


async def _handle_socks5(
    c_reader: asyncio.StreamReader,
    c_writer: asyncio.StreamWriter,
    up_host: str,
    up_port: int,
    up_user: str,
    up_pass: str,
) -> None:
    u_writer = None
    try:
        ver_nmethods = await asyncio.wait_for(c_reader.readexactly(2), timeout=10)
        if ver_nmethods[0] != 5:
            return
        nmethods = ver_nmethods[1]
        if nmethods:
            await asyncio.wait_for(c_reader.readexactly(nmethods), timeout=10)
        c_writer.write(b"\x05\x00")
        await c_writer.drain()

        req_hdr = await asyncio.wait_for(c_reader.readexactly(4), timeout=10)
        ver, cmd, _, atyp = req_hdr
        if ver != 5 or cmd != 1:
            c_writer.write(b"\x05\x07\x00\x01\x00\x00\x00\x00\x00\x00")
            await c_writer.drain()
            return

        if atyp == 1:
            addr_raw = await asyncio.wait_for(c_reader.readexactly(4), timeout=10)
            addr_part = addr_raw
        elif atyp == 3:
            dlen = await asyncio.wait_for(c_reader.readexactly(1), timeout=10)
            domain = await asyncio.wait_for(c_reader.readexactly(dlen[0]), timeout=10)
            addr_part = dlen + domain
        elif atyp == 4:
            addr_raw = await asyncio.wait_for(c_reader.readexactly(16), timeout=10)
            addr_part = addr_raw
        else:
            c_writer.write(b"\x05\x08\x00\x01\x00\x00\x00\x00\x00\x00")
            await c_writer.drain()
            return
        port_raw = await asyncio.wait_for(c_reader.readexactly(2), timeout=10)

        u_reader, u_writer = await asyncio.wait_for(
            asyncio.open_connection(up_host, up_port), timeout=15
        )
        if up_user or up_pass:
            u_writer.write(b"\x05\x02\x00\x02")
        else:
            u_writer.write(b"\x05\x01\x00")
        await u_writer.drain()

        greeting_resp = await asyncio.wait_for(u_reader.readexactly(2), timeout=10)
        if greeting_resp[0] != 5 or greeting_resp[1] == 0xFF:
            c_writer.write(b"\x05\x01\x00\x01\x00\x00\x00\x00\x00\x00")
            await c_writer.drain()
            return

        if greeting_resp[1] == 2:
            u_bytes = up_user.encode("utf-8")
            p_bytes = up_pass.encode("utf-8")
            auth_pkt = struct.pack("!BB", 1, len(u_bytes)) + u_bytes + struct.pack("!B", len(p_bytes)) + p_bytes
            u_writer.write(auth_pkt)
            await u_writer.drain()
            auth_resp = await asyncio.wait_for(u_reader.readexactly(2), timeout=10)
            if auth_resp[1] != 0:
                c_writer.write(b"\x05\x01\x00\x01\x00\x00\x00\x00\x00\x00")
                await c_writer.drain()
                return

        u_writer.write(bytes([5, 1, 0, atyp]) + addr_part + port_raw)
        await u_writer.drain()

        up_hdr = await asyncio.wait_for(u_reader.readexactly(4), timeout=15)
        up_atyp = up_hdr[3]
        if up_atyp == 1:
            up_addr = await asyncio.wait_for(u_reader.readexactly(4), timeout=10)
        elif up_atyp == 3:
            up_dlen = await asyncio.wait_for(u_reader.readexactly(1), timeout=10)
            up_addr = up_dlen + await asyncio.wait_for(u_reader.readexactly(up_dlen[0]), timeout=10)
        elif up_atyp == 4:
            up_addr = await asyncio.wait_for(u_reader.readexactly(16), timeout=10)
        else:
            up_addr = b""
        up_port_raw = await asyncio.wait_for(u_reader.readexactly(2), timeout=10)

        c_writer.write(up_hdr + up_addr + up_port_raw)
        await c_writer.drain()
        if up_hdr[1] != 0:
            return

        await _relay_bidirectional(c_reader, c_writer, u_reader, u_writer)
    except (OSError, asyncio.IncompleteReadError, asyncio.TimeoutError):
        pass
    finally:
        for w in (c_writer, u_writer):
            if w is not None:
                try:
                    w.close()
                except OSError:
                    pass


async def _handle_http_proxy(
    c_reader: asyncio.StreamReader,
    c_writer: asyncio.StreamWriter,
    up_host: str,
    up_port: int,
    up_user: str,
    up_pass: str,
) -> None:
    u_writer = None
    try:
        raw_head = await asyncio.wait_for(c_reader.readuntil(b"\r\n\r\n"), timeout=15)
        head_text = raw_head.decode("latin-1")
        lines = head_text.split("\r\n")
        req_line = lines[0]
        filtered = [
            l for l in lines[1:]
            if l and not l.lower().startswith("proxy-authorization:")
        ]
        if up_user or up_pass:
            token = base64.b64encode(f"{up_user}:{up_pass}".encode("utf-8")).decode("ascii")
            filtered.append(f"Proxy-Authorization: Basic {token}")
        out_head = (req_line + "\r\n" + "\r\n".join(filtered) + "\r\n\r\n").encode("latin-1")

        u_reader, u_writer = await asyncio.wait_for(
            asyncio.open_connection(up_host, up_port), timeout=15
        )
        u_writer.write(out_head)
        await u_writer.drain()
        await _relay_bidirectional(c_reader, c_writer, u_reader, u_writer)
    except (OSError, asyncio.IncompleteReadError, asyncio.LimitOverrunError, asyncio.TimeoutError):
        pass
    finally:
        for w in (c_writer, u_writer):
            if w is not None:
                try:
                    w.close()
                except OSError:
                    pass


class LocalAuthRelay:
    """Local unauthenticated proxy relay forwarding to an authenticated upstream."""

    def __init__(self, proxy_url: str):
        self.scheme, self.up_host, self.up_port, self.up_user, self.up_pass = validate_proxy_url(proxy_url)
        self.local_port: int | None = None
        self._loop: asyncio.AbstractEventLoop | None = None
        self._server: asyncio.AbstractServer | None = None
        self._thread: threading.Thread | None = None
        self._ready = threading.Event()
        self._err: BaseException | None = None

    @property
    def local_proxy_url(self) -> str:
        proto = "socks5h" if self.scheme in ("socks5", "socks5h", "socks") else "http"
        return f"{proto}://127.0.0.1:{self.local_port}"

    def start(self) -> str:
        self._thread = threading.Thread(target=self._run, daemon=True)
        self._thread.start()
        self._ready.wait(timeout=5)
        if self._err:
            raise RuntimeError(f"启动本地代理中转失败: {self._err}")
        if not self.local_port:
            raise RuntimeError("启动本地代理中转超时")
        return self.local_proxy_url

    def _run(self) -> None:
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        self._loop = loop
        handler = (
            _handle_socks5
            if self.scheme in ("socks5", "socks5h", "socks")
            else _handle_http_proxy
        )

        async def _serve():
            return await asyncio.start_server(
                lambda r, w: handler(r, w, self.up_host, self.up_port, self.up_user, self.up_pass),
                host="127.0.0.1",
                port=0,
                family=socket.AF_INET,
            )

        try:
            self._server = loop.run_until_complete(_serve())
            self.local_port = self._server.sockets[0].getsockname()[1]
            self._ready.set()
            loop.run_forever()
        except BaseException as exc:
            self._err = exc
            self._ready.set()
        finally:
            if self._server is not None:
                self._server.close()
                loop.run_until_complete(self._server.wait_closed())
            loop.close()

    def stop(self) -> None:
        if self._loop and self._loop.is_running():
            self._loop.call_soon_threadsafe(self._loop.stop)
        if self._thread:
            self._thread.join(timeout=2)
''
