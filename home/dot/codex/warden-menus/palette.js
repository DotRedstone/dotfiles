"use strict";

// 函数整体嵌入主进程。持久化仍由 Matugen 的同步脚本负责，仅向已有窗口发布变化。
function watchPalette(service, home) {
  const fs = process.getBuiltinModule("fs");
  const dir = home + "/.cache/dms";
  const name = "codex-palettes.json";
  const keys = ["appearanceLightChromeTheme", "appearanceDarkChromeTheme"];
  const valid = color => typeof color === "string" && /^#[0-9a-f]{6}$/i.test(color);
  let timer;
  function refresh() {
    const store = service.store;
    if (!store?.configClient || !(store.state instanceof Map) ||
        typeof store.notifyChangeListeners !== "function") return;
    let data;
    try {
      const path = dir + "/" + name;
      const file = fs.lstatSync(path);
      if (!file.isFile() || file.size > 16384) return;
      data = JSON.parse(fs.readFileSync(path, "utf8"));
    } catch { return; }

    const changes = [];
    for (const key of keys) {
      const p = data?.[key];
      const c = p?.semanticColors;
      if (![p?.accent, p?.ink, p?.surface, c?.diffAdded, c?.diffRemoved, c?.skill].every(valid)) return;
      if (store.managedStorage?.has(key) || store.pendingWrites?.has(key)) continue;
      const old = store.get(key);
      if (!old || old.accentSource !== "custom") continue;
      const next = { ...old, accent: p.accent, ink: p.ink, surface: p.surface,
        semanticColors: { ...old.semanticColors, diffAdded: c.diffAdded, diffRemoved: c.diffRemoved, skill: c.skill } };
      if (JSON.stringify(next) !== JSON.stringify(old)) changes.push([key, next]);
    }
    for (const [key, value] of changes) {
      store.state.set(key, value);
      store.notifyChangeListeners(key);
      service.applyWriteSideEffects(key);
    }
  }
  try {
    const watcher = fs.watch(dir, {persistent: false}, (_, file) => {
      if (file !== name) return;
      clearTimeout(timer);
      timer = setTimeout(() => {
        try { refresh(); } catch { watcher.close(); }
      }, 250);
    });
    watcher.on("error", () => watcher.close());
    return () => { clearTimeout(timer); watcher.close(); };
  } catch { return; }
}

module.exports = { watchPalette };
