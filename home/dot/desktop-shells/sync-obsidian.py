"""Publish the DMS snippet in registered, available vaults without changing enabled CSS."""
import json
import sys
from pathlib import Path


def sync(home):
    registry = home / ".config/obsidian/obsidian.json"
    source = home / ".cache/dms/obsidian.css"
    if not registry.is_file() or not source.is_file():
        return
    css = source.read_text()
    for vault in json.loads(registry.read_text()).get("vaults", {}).values():
        root = Path(vault.get("path", ""))
        config = root / ".obsidian"
        if not root.is_absolute() or not config.is_dir():
            continue
        folder = config / "snippets"
        target = folder / "dms.css"
        if folder.is_symlink() or target.is_symlink():
            continue
        try:
            folder.mkdir(exist_ok=True)
            if not target.exists() or target.read_text() != css:
                target.write_text(css)
        except OSError:
            print("DMS: 一个 Obsidian 仓库不可写，跳过同步", file=sys.stderr)


if __name__ == "__main__":
    sync(Path.home())
