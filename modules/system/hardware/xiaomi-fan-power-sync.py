"""将电源档位同步到 Warden 的固件散热策略。"""

import subprocess
import sys
from pathlib import Path

from gi.repository import Gio, GLib

SERVICE = "org.freedesktop.UPower.PowerProfiles"
# TM2309 的 DPTF 策略编号与 WMI 写入值不同。odvp1 只反映策略，不代表风扇转速。
POLICY = Path("/sys/bus/platform/devices/INTC1042:00/odvp1")
MODES = {
    "power-saver": ("quiet", "2"),
    "balanced": ("balanced", "0"),
    "performance": ("performance", "1"),
}


def sync(proxy, helper):
    value = proxy.get_cached_property("ActiveProfile")
    if value is None:
        return
    profile = value.unpack()
    if profile not in MODES:
        print(f"Unknown power profile: {profile!r}", file=sys.stderr)
        return
    mode, expected = MODES[profile]
    try:
        subprocess.run([helper, mode], check=True, timeout=5)
    except (OSError, subprocess.SubprocessError) as exc:
        print(f"Failed to apply {mode}: {exc}", file=sys.stderr)
        return

    def verify():
        if proxy.get_cached_property("ActiveProfile") != value:
            return GLib.SOURCE_REMOVE
        try:
            actual = POLICY.read_text().strip()
        except OSError as exc:
            print(f"Cannot verify {mode}: {exc}", file=sys.stderr)
        else:
            if actual != expected:
                print(f"Policy mismatch: {mode} expected odvp1={expected}, got {actual}",
                      file=sys.stderr)
            else:
                print(f"Verified {profile}: odvp1={actual}")
        return GLib.SOURCE_REMOVE

    GLib.timeout_add(1000, verify)


def main(helper):
    proxy = Gio.DBusProxy.new_for_bus_sync(
        Gio.BusType.SYSTEM, Gio.DBusProxyFlags.GET_INVALIDATED_PROPERTIES, None,
        SERVICE, "/org/freedesktop/UPower/PowerProfiles", SERVICE, None,
    )

    def changed(proxy, properties, invalidated):
        # 电源服务也会发布其他字符串属性，只有活动档位能触发写入。
        if "ActiveProfile" in properties.unpack():
            sync(proxy, helper)

    proxy.connect("g-properties-changed", changed)
    sync(proxy, helper)
    GLib.MainLoop().run()


if __name__ == "__main__":
    main(sys.argv[1])
