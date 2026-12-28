#!/usr/bin/env python3
"""统计本机 Codex、Antigravity、DSH、Claude Code、Pi 与 OpenCode 的本地累计 Token 用量。"""

import argparse
import datetime
import glob
import json
import os
import shutil
import sqlite3
import subprocess
from collections import defaultdict


def _parse_pb(buf: bytes):
    """解析精简 Protobuf wire 格式。"""
    i, n, out = 0, len(buf), []
    while i < n:
        shift = tag = 0
        while i < n:
            b = buf[i]
            i += 1
            tag |= (b & 0x7F) << shift
            if not (b & 0x80):
                break
            shift += 7
        fn, wt = tag >> 3, tag & 7
        if wt == 0:
            shift = val = 0
            while i < n:
                b = buf[i]
                i += 1
                val |= (b & 0x7F) << shift
                if not (b & 0x80):
                    break
                shift += 7
            out.append((fn, 0, val))
        elif wt == 2:
            shift = ln = 0
            while i < n:
                b = buf[i]
                i += 1
                ln |= (b & 0x7F) << shift
                if not (b & 0x80):
                    break
                shift += 7
            out.append((fn, 2, buf[i : i + ln]))
            i += ln
        elif wt == 1:
            out.append((fn, 1, None))
            i += 8
        elif wt == 5:
            out.append((fn, 5, None))
            i += 4
        else:
            break
    return out


def _fmt_date(ts: float | None) -> str:
    return datetime.datetime.fromtimestamp(ts).strftime("%Y-%m-%d") if ts else "-"


def _fmt_yi(tokens: int) -> str:
    if tokens >= 100_000_000:
        return f"{tokens / 100_000_000:.2f} 亿"
    if tokens >= 10_000:
        return f"{tokens / 10_000:.1f} 万"
    return str(tokens)


def load_baseline(home: str) -> dict:
    """个人云端汇总保存在用户状态目录，未配置时仅使用本地记录。"""
    state = os.environ.get("XDG_STATE_HOME") or os.path.join(home, ".local", "state")
    path = os.path.join(state, "ai-usage-summary", "baseline.json")
    try:
        with open(path, encoding="utf-8") as stream:
            return json.load(stream)
    except FileNotFoundError:
        return {}


def collect_codex(home: str, cloud_total: int = 0, cloud_model: str = "unknown") -> dict:
    db = os.path.join(home, ".codex/state_5.sqlite")
    if not os.path.exists(db):
        return {"name": "Codex", "total": 0, "units": 0, "unit_label": "线程", "range": "-", "models": {}}
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
    models = defaultdict(int)
    units = total = 0
    min_t = max_t = None
    for model, cnt, tok, cmin, cmax in con.execute(
        "SELECT COALESCE(model, 'unknown'), COUNT(*), SUM(tokens_used), MIN(created_at), MAX(updated_at) FROM threads GROUP BY 1"
    ):
        tok = tok or 0
        units += cnt
        total += tok
        models[model] += tok
        if cmin:
            min_t = cmin if min_t is None else min(min_t, cmin)
        if cmax:
            max_t = cmax if max_t is None else max(max_t, cmax)
    con.close()
    if total < cloud_total:
        models[cloud_model] += cloud_total - total
        total = cloud_total
    return {
        "name": "Codex",
        "total": total,
        "units": units,
        "unit_label": "线程",
        "range": f"{_fmt_date(min_t)} ~ {_fmt_date(max_t)}",
        "models": dict(models),
    }


def _normalize_agy_model(name: str) -> str:
    """将 Antigravity 模型名去除推理强度后缀并对齐同一模型系列。"""
    low = name.lower()
    if "3.8-flash" in low:
        return "Gemini 3.8 Flash"
    if "3.5" in low and "flash" in low:
        return "Gemini 3.5 Flash Lite"
    if "neon" in low:
        return "Gemini 4 Neon"
    if "hydrogen" in low:
        return "Gemini 4 Hydrogen"
    if "argon" in low:
        return "Gemini 4 Argon"
    if "helium" in low:
        return "Gemini Helium"
    if "carbon" in low:
        return "Gemini 4 Carbon"
    if "opus" in low:
        return "Claude Opus 5.5"
    if "sonnet" in low:
        return "Claude Sonnet 5.5"
    return name


def collect_antigravity(home: str) -> dict:
    dbs = glob.glob(os.path.join(home, ".gemini/antigravity-cli/conversations/*.db")) + glob.glob(
        os.path.join(home, ".gemini/antigravity/conversations/*.db")
    )
    seen_req = set()
    models = defaultdict(int)
    calls = total = 0
    min_t = max_t = None
    for p in dbs:
        st = os.stat(p)
        min_t = st.st_mtime if min_t is None else min(min_t, st.st_mtime)
        max_t = st.st_mtime if max_t is None else max(max_t, st.st_mtime)
        try:
            con = sqlite3.connect(f"file:{p}?mode=ro", uri=True)
            for (data,) in con.execute("SELECT data FROM gen_metadata"):
                for fn, wt, v in _parse_pb(data):
                    if fn != 1 or wt != 2:
                        continue
                    rid = model = f4_raw = None
                    for sfn, swt, sv in _parse_pb(v):
                        if sfn == 21 and swt == 2:
                            model = sv.decode("utf-8", "replace")
                        elif sfn == 19 and swt == 2 and not model:
                            model = sv.decode("utf-8", "replace")
                        elif sfn == 4 and swt == 2:
                            f4_raw = sv
                        elif sfn == 20 and swt == 2:
                            kv = dict((kfn, kvv) for kfn, kwt, kvv in _parse_pb(sv) if kwt == 2)
                            if kv.get(1) == b"request_id":
                                rid = kv.get(2)
                    if f4_raw:
                        if rid and rid in seen_req:
                            continue
                        if rid:
                            seen_req.add(rid)
                        f4 = {sfn: sv for sfn, swt, sv in _parse_pb(f4_raw) if swt == 0}
                        tok = f4.get(2, 0) + f4.get(5, 0) + f4.get(3, 0)
                        calls += 1
                        total += tok
                        models[_normalize_agy_model(model or "unknown")] += tok
            con.close()
        except sqlite3.Error:
            continue
    return {
        "name": "Antigravity",
        "total": total,
        "units": calls,
        "unit_label": "次调用",
        "range": f"{_fmt_date(min_t)} ~ {_fmt_date(max_t)}",
        "models": dict(models),
    }


def _normalize_dsh_model(name: str) -> str:
    """去除 DSH 模型名的地域/通道前缀（如 cn:）以合并统计。"""
    return name.removeprefix("cn:")


def collect_dsh(home: str, hopper: dict | None = None) -> dict:
    zfiles = [
        f
        for f in glob.glob(os.path.join(home, ".dsh/sessions/**/*"), recursive=True)
        if os.path.isfile(f) and f.endswith(".zstd")
    ]
    calls = total = 0
    models = defaultdict(int)
    min_t = max_t = None
    if zfiles and shutil.which("zstd"):
        for p in zfiles:
            out = subprocess.check_output(["zstd", "-dc", p], text=True, errors="replace")
            current_model = "unknown"
            for line in out.splitlines():
                if not line.strip():
                    continue
                try:
                    d = json.loads(line)
                except json.JSONDecodeError:
                    continue
                ts = d.get("time")
                if isinstance(ts, (int, float)):
                    sec = ts / 1000
                    min_t = sec if min_t is None else min(min_t, sec)
                    max_t = sec if max_t is None else max(max_t, sec)
                data = d.get("data")
                if not isinstance(data, dict):
                    continue
                t = d.get("type")
                if t in ("request/context", "request/header", "turn/start", "step/start"):
                    cfg_model = (
                        data.get("model")
                        or ((data.get("header") or {}).get("config") or {}).get("model")
                        or data.get("modelId")
                    )
                    if isinstance(cfg_model, str) and cfg_model:
                        current_model = cfg_model
                u = data.get("usage") or (data.get("message") or {}).get("usage") or data.get("tokens")
                if isinstance(u, dict):
                    tok = u.get("totalTokens", 0) or (
                        (u.get("inputTokens", 0) or 0)
                        + (u.get("outputTokens", 0) or 0)
                        + (u.get("cacheReadTokens", 0) or 0)
                    )
                    m = data.get("model") or data.get("modelId") or (data.get("message") or {}).get("model") or current_model
                    calls += 1
                    total += tok
                    models[_normalize_dsh_model(m)] += tok
    if hopper:
        calls += hopper["calls"]
        for m, tok in hopper["models"].items():
            total += tok
            models[_normalize_dsh_model(m)] += tok
        baseline_end = hopper["range"].split(" ~ ")[-1]
        end_date = max(_fmt_date(max_t), baseline_end) if max_t else baseline_end
        date_range = f"{_fmt_date(min_t)} ~ {end_date}" if min_t else hopper["range"]
    else:
        date_range = f"{_fmt_date(min_t)} ~ {_fmt_date(max_t)}"
    return {
        "name": "DSH",
        "total": total,
        "units": calls,
        "unit_label": "次调用",
        "range": date_range,
        "models": dict(models),
    }


def collect_claude(home: str) -> dict:
    files = glob.glob(os.path.join(home, ".claude/projects/**/*.jsonl"), recursive=True)
    seen = set()
    models = defaultdict(int)
    calls = total = 0
    min_d = max_d = None
    for fp in files:
        with open(fp, "r", errors="replace") as f:
            for line in f:
                if not line.strip():
                    continue
                try:
                    d = json.loads(line)
                except json.JSONDecodeError:
                    continue
                ts = d.get("timestamp")
                if isinstance(ts, str) and len(ts) >= 10:
                    day = ts[:10]
                    min_d = day if min_d is None else min(min_d, day)
                    max_d = day if max_d is None else max(max_d, day)
                msg = d.get("message")
                if not isinstance(msg, dict) or not isinstance(msg.get("usage"), dict):
                    continue
                mid = msg.get("id") or d.get("uuid")
                if mid and mid in seen:
                    continue
                if mid:
                    seen.add(mid)
                u = msg["usage"]
                tok = (
                    (u.get("input_tokens", 0) or 0)
                    + (u.get("cache_creation_input_tokens", 0) or 0)
                    + (u.get("cache_read_input_tokens", 0) or 0)
                    + (u.get("output_tokens", 0) or 0)
                )
                calls += 1
                total += tok
                raw_model = msg.get("model") or "unknown"
                model_alias = {
                    "quick-balanced": "claude-sonnet",
                    "quick-smart": "claude-opus",
                }.get(raw_model, raw_model)
                models[model_alias] += tok
    return {
        "name": "Claude Code",
        "total": total,
        "units": calls,
        "unit_label": "次调用",
        "range": f"{min_d or '-'} ~ {max_d or '-'}",
        "models": dict(models),
    }


def collect_pi(home: str) -> dict:
    files = glob.glob(os.path.join(home, ".pi/agent/**/*.jsonl"), recursive=True)
    calls = total = 0
    models = defaultdict(int)
    min_t = max_t = None
    for fp in files:
        st = os.stat(fp)
        min_t = st.st_mtime if min_t is None else min(min_t, st.st_mtime)
        max_t = st.st_mtime if max_t is None else max(max_t, st.st_mtime)
        with open(fp, "r", errors="replace") as f:
            for line in f:
                try:
                    d = json.loads(line)
                except json.JSONDecodeError:
                    continue
                msg = d.get("message") if isinstance(d.get("message"), dict) else d
                u = msg.get("usage")
                if isinstance(u, dict) and ("input" in u or "totalTokens" in u or "input_tokens" in u):
                    tok = u.get("totalTokens", 0) or (
                        (u.get("input", u.get("input_tokens", 0)) or 0)
                        + (u.get("output", u.get("output_tokens", 0)) or 0)
                        + (u.get("cacheRead", u.get("cache_read_input_tokens", 0)) or 0)
                        + (u.get("cacheWrite", u.get("cache_creation_input_tokens", 0)) or 0)
                    )
                    m = (msg.get("model") or d.get("model") or "unknown").removesuffix("-sg")
                    calls += 1
                    total += tok
                    models[m] += tok
    return {
        "name": "Pi",
        "total": total,
        "units": calls,
        "unit_label": "次调用",
        "range": f"{_fmt_date(min_t)} ~ {_fmt_date(max_t)}",
        "models": dict(models),
    }


def collect_opencode(home: str) -> dict:
    db = os.path.join(home, ".local/share/opencode/opencode-stable.db")
    if not os.path.exists(db):
        return {"name": "OpenCode", "total": 0, "units": 0, "unit_label": "次调用", "range": "-", "models": {}}
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
    models = defaultdict(int)
    calls = total = 0
    min_t = max_t = None
    for (data_str,) in con.execute("SELECT data FROM message"):
        d = json.loads(data_str)
        tok = d.get("tokens")
        if not isinstance(tok, dict):
            continue
        t = (d.get("time") or {}).get("created")
        if t:
            sec = t / 1000
            min_t = sec if min_t is None else min(min_t, sec)
            max_t = sec if max_t is None else max(max_t, sec)
        cnt = tok.get("total", 0) or 0
        calls += 1
        total += cnt
        models[d.get("modelID") or "unknown"] += cnt
    con.close()
    return {
        "name": "OpenCode",
        "total": total,
        "units": calls,
        "unit_label": "次调用",
        "range": f"{_fmt_date(min_t)} ~ {_fmt_date(max_t)}",
        "models": dict(models),
    }


def main():
    parser = argparse.ArgumentParser(description="统计本机及云端各 AI 编程工具的累计 Token 用量")
    parser.add_argument("--models", action="store_true", help="同时列出各工具消耗最高的模型明细")
    parser.add_argument("--local-only", action="store_true", help="仅统计本机记录，不合并 Codex 云端与 Hopper DSH 基线")
    args = parser.parse_args()

    home = os.path.expanduser("~")
    baseline = {} if args.local_only else load_baseline(home)
    results = [
        collect_codex(home, baseline.get("codex_total", 0), baseline.get("cloud_model", "unknown")),
        collect_antigravity(home),
        collect_dsh(home, hopper=baseline.get("hopper_dsh")),
        collect_claude(home),
        collect_pi(home),
        collect_opencode(home),
    ]
    results.sort(key=lambda x: -x["total"])
    grand_total = sum(r["total"] for r in results)

    scope = "本机" if not baseline else "全平台（本机 + 云端）"
    print(f"{scope} AI 工具累计消耗总计: {grand_total:,} Tokens ({_fmt_yi(grand_total)})\n")
    print(f"{'工具':<13} {'规模':>14}   {'时间范围':<23} {'累计 Token':>17}  {'约合':>9}  {'占比':>6}")
    print("-" * 92)
    for r in results:
        if r["total"] == 0 and r["units"] == 0:
            continue
        pct = (r["total"] / grand_total * 100) if grand_total else 0.0
        scale = f"{r['units']:,} {r['unit_label']}"
        print(f"{r['name']:<13} {scale:>14}   {r['range']:<23} {r['total']:>17,}  {_fmt_yi(r['total']):>9}  {pct:5.1f}%")
        if args.models and r["models"]:
            sorted_models = [(m, t) for m, t in sorted(r["models"].items(), key=lambda x: -x[1]) if t > 0]
            shown = sorted_models[:10]
            rest_total = sum(t for _, t in sorted_models[10:])
            for m, t in shown:
                print(f"    └─ {m:<30} {t:>15,} ({_fmt_yi(t)})")
            if rest_total > 0:
                print(f"    └─ {'其他模型 (' + str(len(sorted_models) - 10) + '个)':<28} {rest_total:>15,} ({_fmt_yi(rest_total)})")


if __name__ == "__main__":
    main()
