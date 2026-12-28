"""TM2309 固件充电保护。标准充电仅保留到本次接电结束。"""

import fcntl
import re
import struct
import sys
import time
from pathlib import Path

CALL = Path("/proc/acpi/call")
MAINS = Path("/sys/class/power_supply/ADP1/online")
BAT = Path("/sys/class/power_supply/BAT0")
DMI = Path("/sys/class/dmi/id")
FULL = Path("/run/warden-charge.full")
STATE = Path("/run/warden-charge.state")
LOCK = Path("/run/warden-wmaa.lock")


def check_model():
    if tuple((DMI / k).read_text().strip() for k in ("sys_vendor", "board_name", "bios_version")) != (
        "XIAOMI", "TM2309", "RMAMT6B0P0B0B"
    ) or (BAT / "model_name").read_text().strip() != "BX90":
        raise ValueError("未验证的主板、BIOS 或电池")
    if any((BAT / name).exists() for name in ("charge_types", "charge_control_end_threshold")):
        raise ValueError("内核已提供电池接口，请先核对原生驱动")


def decode(raw, writing):
    # acpi_call 返回带 NUL 结尾的文本。SET 只有状态码，GET 还要核对功能和子命令。
    text = raw.rstrip(b"\0\n")
    if not re.fullmatch(rb"\{0x[0-9a-fA-F]{2}(?:, *0x[0-9a-fA-F]{2}){31}\}", text):
        raise ValueError("WMAA 返回格式错误")
    buf = bytes(int(x, 16) for x in text[1:-1].split(b","))
    rc, function, sub, value = struct.unpack_from("<HHHI", buf)
    if rc != 0x8000:
        raise ValueError("固件未确认请求")
    if writing:
        return
    if (function, sub) != (0x1000, 2) or value not in (0, 1):
        raise ValueError("充电保护响应不匹配")
    return bool(value)


def firmware(enable=None):
    writing = enable is not None
    buf = struct.pack("<HHHI22x", 0xFB00 if writing else 0xFA00, 0x1000, 2, int(bool(enable)))
    payload = ",".join(f"0x{x:02x}" for x in buf)
    CALL.write_text(r"\_SB.PC00.WMID.WMAA 1 1 {" + payload + "}\n")
    with CALL.open("rb", buffering=0) as stream:
        return decode(stream.read(1024), writing)


def apply(action):
    check_model()
    if action == "status":
        return firmware()
    online = MAINS.read_text().strip()
    if online not in ("0", "1"):
        raise ValueError("供电状态未知")
    if action == "full" and online != "1":
        raise ValueError("请接电后再临时充满")
    if action == "protect" or online == "0":
        FULL.unlink(missing_ok=True)
    target = not (action == "full" or (action == "sync" and FULL.exists()))
    if firmware() != target:
        firmware(target)
        time.sleep(1.2)
        if firmware() != target:
            raise ValueError("充电保护回读与请求不符")
    if not target:
        # 切换过程中拔电时取消临时请求，避免下次插电时继续充满。
        if MAINS.read_text().strip() != "1":
            return apply("protect")
        FULL.touch(mode=0o600)
    return target


def main(action):
    if action not in ("status", "sync", "protect", "full"):
        raise SystemExit("未知操作")
    with LOCK.open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state = "unknown"
        try:
            state = "protect" if apply(action) else "full"
        finally:
            tmp = STATE.with_suffix(".tmp")
            tmp.write_text(state + "\n")
            tmp.chmod(0o644)
            tmp.replace(STATE)
        print(state)


if __name__ == "__main__":
    main(sys.argv[1])
