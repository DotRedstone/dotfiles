#!/usr/bin/env python3
"""用合成目标离线检查终端和 OpenSSH 的配置边界。"""

import os
import shutil
import subprocess
import tempfile
from pathlib import Path


def check(label, actual, expected):
    if actual != expected:
        raise SystemExit(f"{label} 期望 {expected!r}，得到 {actual!r}")


def test_terminal(home):
    env = {"HOME": str(home), "PATH": os.environ["PATH"], "XDG_RUNTIME_DIR": str(home)}

    def run(*args, cwd=home, **variables):
        return subprocess.check_output(
            args, env=env | variables, cwd=cwd, stdin=subprocess.DEVNULL, text=True
        )

    module = Path(__file__).resolve().parent
    ghostty = home / ".config/ghostty"
    ghostty.mkdir(parents=True)
    shutil.copyfile(module.parent / "ghostty/config", ghostty / "config")
    settings = run("ghostty", "+show-config", "--changes-only=false", "--no-pager").splitlines()
    check("Ghostty TERM", "term = xterm-ghostty" in settings, True)
    for key in ("backspace", "ctrl+h", "delete"):
        check(key, [s for s in settings if s.startswith(f"keybind = {key}=")], [])
    features = next(s for s in settings if s.startswith("shell-integration-features = "))
    for flag in ("no-ssh-env", "no-ssh-terminfo"):
        check(flag, flag in features.split(" = ")[1].split(","), True)

    info = Path(shutil.which("ghostty")).resolve().parents[1] / "share/terminfo"
    for term in ("xterm-ghostty", "xterm-256color"):
        for key, seq in (("kbs", "\x7f"), ("kdch1", "\x1b[3~")):
            check(f"{term} {key}", run("tput", "-T", term, key, TERMINFO=str(info)), seq)
    for key in ("backspace", "ctrl-h"):
        binding = run(
            "fish",
            "-N",
            "-P",
            "-c",
            f"fish_vi_key_bindings; bind --preset -M insert {key}",
            TERM="xterm-ghostty",
            TERMINFO=str(info),
        )
        check(key, binding.split()[-1], "backward-delete-char")
    print("通过 Ghostty TERM、SSH 集成开关、terminfo 退格与 Delete、Fish Vi 插入模式")

    # 只求值 extraConfig。ssh -G 也会执行 Match exec，先核对允许执行的规则。
    config = run(
        "nix",
        "--offline",
        "--store",
        "dummy://",
        "eval",
        "--impure",
        "--raw",
        "--expr",
        "(import ./default.nix { config={}; lib={}; pkgs={}; }).programs.ssh.extraConfig",
        cwd=module,
    )
    rules = [s.strip() for s in config.splitlines() if s.strip() and not s.lstrip().startswith("#")]
    check(
        "SSH 规则", rules, [r'Match exec "test \"$TERM\" = xterm-ghostty"', "SetEnv TERM=xterm-256color"]
    )
    (home / "config").write_text("\n".join(rules) + "\n")
    fish = home / "clean-fish"
    fish.write_text('#!/bin/sh\nexec fish -N -P "$@"\n')
    fish.chmod(0o700)

    def check_shell(shell):
        def probe(term, expected, *options, tty="-tt", **variables):
            if term is not None:
                variables["TERM"] = term
            output = run(
                "ssh",
                "-G",
                "-F",
                "./config",
                "-o",
                "IdentityFile=none",
                tty,
                *options,
                "terminal.invalid",
                SHELL=shell,
                **variables,
            )
            lines = [
                s for s in output.splitlines() if s.startswith(("setenv ", "sendenv ", "remotecommand "))
            ]
            check(f"{Path(shell).name} TERM={term!r} {options}", lines, expected)
            check(tty, ("requesttty force" if tty == "-tt" else "requesttty false") in output, True)

        fallback = ["setenv TERM=xterm-256color"]
        probe("xterm-ghostty", fallback)
        probe("xterm-ghostty", fallback, TERM_PROGRAM="ghostty", ZELLIJ="0")
        probe("xterm-ghostty", fallback, tty="-T")
        for term in (
            None,
            "",
            "xterm-256color",
            "screen-256color",
            "tmux-256color",
            "linux",
            "xterm-ghostty-alt",
        ):
            probe(term, [], TERM_PROGRAM="ghostty", ZELLIJ="0")
        probe("xterm-ghostty", ["setenv TERM=xterm-ghostty"], "-o", "SetEnv=TERM=xterm-ghostty")
        probe("xterm-ghostty", ["setenv LANG=C"], "-o", "SetEnv=LANG=C")
        probe(
            "xterm-ghostty", ["setenv LANG=C"], "-o", "SetEnv=LANG=C", "-o", "SetEnv=TERM=xterm-256color"
        )
        probe("xterm-ghostty", ["setenv LANG=C", *fallback], "-o", "SetEnv=LANG=C TERM=xterm-256color")
        print(f"通过 {Path(shell).name} 下的 ssh -G 终端匹配、TTY 选项与单次覆盖")

    check_shell("/bin/sh")
    check_shell(str(fish))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        test_terminal(Path(directory))
