// 在仓库根目录运行，只读取锁定版本的 DMS 源码和仓库预设。
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { runInNewContext } from "node:vm";
import { preview } from "./preview.mjs";
import { checkPositioned, checkSix } from "./six.mjs";

const here = import.meta.dirname;
const ui = process.argv[2];
const read = (file) => readFileSync(file, "utf8");
const source = (file) => read(join(ui, file));
assert.equal(source("VERSION").trim(), "2.0.0-git-9f39bde");
const old = JSON.parse(
  execFileSync("git", ["show", "9c119971fffb5e87d97e4f6135eaaa7e80ca51d9:home/dot/desktop-shells/warden/layout.json"]),
);
const preset = JSON.parse(read(join(here, "../layout.json")));
const out = "work/shell";
mkdirSync(out, { recursive: true });
const tmp = mkdtempSync(join(out, "check-"));

const dock = { id: "dock", enabled: true, groupByApp: true, separatePinnedAndRunningApps: true, showTrash: false };
const flags = ["--bar", "default", "--center", "--dock", "dock"];
function runner(file) {
  return (extra = [], ok = true) => {
    const p = spawnSync("python3", [join(here, "migrate.py"), file, ...extra], { encoding: "utf8" });
    assert.equal(p.status === 0, ok, p.stderr || p.stdout);
    return p.stdout;
  };
}
function migration() {
  const file = join(tmp, "sample.json");
  const call = runner(file);
  const sample = {
    ...old,
    dockConfigs: [dock, { ...dock, id: "off", enabled: false }],
    appIdSubstitutions: [{ type: "exact", pattern: "demo", replacement: "sample" }],
  };
  const raw = JSON.stringify(sample);
  writeFileSync(file, raw);
  const preview = call(flags);
  assert.equal(read(file), raw);
  const plan = preview.match(/PLAN ([a-f0-9]{64})/)[1];
  const apply = [...flags, "--apply", plan];
  writeFileSync(file, raw + " ");
  call(apply, false);
  assert.equal(read(file), raw + " ");
  writeFileSync(file, raw);
  call(apply);
  const after = read(file);
  const changed = JSON.parse(after);
  const expected = { ...dock, separatePinnedAndRunningApps: false, wardenMatchPinnedApps: true };
  const { leftWidgets, centerWidgets, rightWidgets } = preset.barConfigs[0];
  assert.deepEqual(changed, {
    ...sample,
    barConfigs: [{ ...sample.barConfigs[0], leftWidgets, centerWidgets, rightWidgets }],
    controlCenterWidgets: preset.controlCenterWidgets,
    dockConfigs: [expected, sample.dockConfigs[1]],
  });
  assert.equal(statSync(file + ".bak." + plan).mode & 0o777, 0o600);
  assert.match(call(flags), /无变动/);
  writeFileSync(file, after + " ");
  call(["--rollback", plan], false);
  assert.equal(read(file), after + " ");
  writeFileSync(file, after);
  call(["--rollback", plan]);
  assert.equal(read(file), raw);
  call(apply, false); // 同名备份不覆盖
  assert.equal(read(file), raw);
  const custom = structuredClone(sample);
  custom.barConfigs[0].centerWidgets[3].enabled = false;
  custom.controlCenterWidgets[3].row = 1;
  custom.dockConfigs[0].widgets = [{ widgetId: "appsDock", enabled: false }];
  writeFileSync(file, JSON.stringify(custom));
  assert.match(call(flags), /无变动/);
  assert.match(call(["--dock", "off"]), /无变动/);
  const privateSample = structuredClone(sample);
  const button = privateSample.barConfigs[0].rightWidgets.at(-1);
  button.showVpnIcon = false;
  button.showAudioIcon = false;
  privateSample.barConfigs[0].leftWidgets.at(-1).mediaShowLyrics = false;
  privateSample.dockConfigs[0].groupByApp = false;
  privateSample.controlCenterWidgets.find((t) => t.id === "lock").small = false;
  writeFileSync(file, JSON.stringify(privateSample));
  const secondPlan = call(flags).match(/PLAN ([a-f0-9]{64})/)[1];
  call([...flags, "--apply", secondPlan]);
  const saved = JSON.parse(read(file));
  assert.deepEqual(saved.barConfigs[0].rightWidgets.at(-1), { ...button, overflowMode: "bar" });
  assert.equal(saved.barConfigs[0].leftWidgets.find((t) => t.id === "music").mediaShowLyrics, false);
  assert.equal(saved.dockConfigs[0].groupByApp, false);
  assert.equal(saved.controlCenterWidgets.find((t) => t.id === "lock").small, false);
  writeFileSync(file, '{"barConfigs":[],"barConfigs":[]}');
  call(flags, false);
  return expected;
}

// 直接执行已安装包内的纯 JS 算法和 QML 中的建模函数，不启动 Shell。
function library(path, context = {}) {
  const code = source(path).replace(/^\.(?:import|pragma).*$/gm, "");
  runInNewContext(code, context);
  return context;
}
const apps = library("Modules/SurfaceWidgets/ApplicationModel.js");
function strip(sourceText, options, ids, pins = ["com.tencent.wechat", "zen-beta"], overrides = {}) {
  const root = {
    options,
    groupByApp: options.groupByApp,
    pinnedApps: pins,
    visibleWindows: ids.map((appId, i) => ({ appId, key: String(i) })),
    ...overrides,
  };
  const code = sourceText.slice(
    sourceText.indexOf("function isOnScreen("),
    sourceText.indexOf("function updateModel("),
  );
  const mod = source("Common/Paths.qml")
    .split("function moddedAppId(appId: string): string")[1]
    .split("function themedIconPath")[0];
  const Paths = runInNewContext("({moddedAppId(appId)" + mod + "})", { SettingsData: overrides });
  const result = runInNewContext(code + "\nbuildBaseItems()", {
    root,
    Paths,
    ApplicationModel: apps,
    AppSearchService: { coreApps: [] },
    CompositorService: { windowKey: (t) => t.key },
  });
  return Array.from(result.items).filter((item) => item.type !== "separator");
}
function dockCheck(options) {
  const name = "Modules/SurfaceWidgets/ApplicationStrip.qml";
  const before = source(name);
  mkdirSync(join(tmp, "Modules/SurfaceWidgets"), { recursive: true });
  writeFileSync(join(tmp, name), before);
  if (!before.includes("function dockWindowId("))
    execFileSync("patch", ["--batch", "--forward", "--fuzz=0", "-p1", "-i", join(here, "dock.patch")], { cwd: tmp });
  const after = read(join(tmp, name));
  const ids = ["wechat", "zen", "zen-beta", "demo"];
  const run = (opts, windows = ids, pins, overrides) => strip(after, opts, windows, pins, overrides);
  const previous = strip(before, dock, ids);
  assert.equal(run({ ...options, wardenMatchPinnedApps: false }).length, 5);
  const current = run(options);
  const [normalized] = library("Common/settings/DockConfig.js").normalize([options]);
  assert.equal(normalized.wardenMatchPinnedApps, true);
  assert.equal(previous.length, 6);
  assert.equal(current.length, 3);
  assert.deepEqual(
    current.map((i) => i.windowCount),
    [1, 2, 1],
  );
  assert.equal(run({ ...options, groupByApp: false }).length, 4);
  assert.equal(run({ ...options, separatePinnedAndRunningApps: true }).length, 6);
  assert.equal(run(options, ["wechat", "zen"], undefined, { barHosted: true }).length, 4);
  assert.equal(run(options, ["WeChatAppEx", "zen-work"]).length, 4);
  assert.equal(run(options, ["zen-beta"], ["zen"])[0].windowCount, 1);
  assert.equal(run(options, ["zen"], ["zen", "zen-beta"])[0].windowCount, 1);
  assert.equal(
    run(options, ["wechat"], undefined, {
      appIdSubstitutions: [{ pattern: "wechat", type: "exact", replacement: "custom" }],
    }).length,
    3,
  );
  assert.equal(apps.overflow(current, 1, 1).count, 1);
  return [previous, current];
}
let docks, six, refined, positioned, moved, changes;
try {
  docks = dockCheck(migration());
  const file = join(tmp, "six.json");
  [six, refined] = checkSix(file, runner(file));
  const pinned = join(tmp, "positioned.json");
  [positioned, moved, changes] = checkPositioned(pinned, runner(pinned), refined);
} finally {
  rmSync(tmp, { recursive: true, force: true });
}
console.log("迁移、回退、冲突保护、Dock 匹配与分组通过");

const barLib = (file) => "Modules/DBar/" + file + ".js";
const model = library(barLib("WidgetModel"));
const overflow = library(barLib("OverflowLayout"), { CenterLayout: library(barLib("CenterLayout")) });
const grid = library("Common/GridLayout.js");
const metrics = source("Modules/ControlCenter/CcMetrics.qml");
const gridStep = Number(metrics.match(/readonly property real gridStep: ([\d.]+)/)[1]);
assert.equal(gridStep, 0.5);
const shape = library("DCommon/Common/Shape.js");
const corners = source("Modules/ControlCenter/Widgets/CcTile.qml")
  .split("readonly property real restRadius:")[1]
  .split("property bool acceptsInput")[0];
const scale = shape.scaleForStrength(preset.radiusStrength);
const Theme = {
  warden: { corner: (dp) => Math.round(dp * scale) },
  pillControls: preset.interfaceStyle !== "classic",
  fullRadius: (width, height) => shape.fullRadius(width, height, scale, preset.fixedRadius ?? -1),
};
const pillRadius = metrics.match(/function pillRadius\(width, height\) \{[\s\S]*?\n    \}/)[0];
const CcMetrics = runInNewContext("({" + pillRadius.slice("function ".length) + "})", { Theme });
for (const showsActive of [true, false]) {
  const radius = runInNewContext("(()=>" + corners + ")()", {
    showsActive,
    wardenTile: true,
    width: 280,
    bodyHeight: 64,
    Theme,
    CcMetrics,
  });
  assert.equal(radius, showsActive ? 18 : 32);
}
const screens = [
  [1755, 1097, 1.75],
  [2560, 1440, 1],
];
const names = ["left", "center", "right"];
function bar(data, screen, busy, hidden = [], previous = {}, wideTray = false, workspaceWidth = 352) {
  const [width, height, dpr] = screen;
  const config = data.barConfigs[0];
  const thickness = (2 * Math.round(((26 + config.innerPadding * 0.6) * dpr) / 2)) / dpr;
  // 逻辑像素。忙碌态模拟超长标题、播放、满托盘和同步告警。
  const widths = {
    launcherButton: 42,
    workspaceSwitcher: busy ? workspaceWidth : 128,
    focusedWindow: busy ? 1400 : 126,
    githubHeatmapRevive: 156,
    music: busy ? 254 : 0,
    orcaStatus: busy ? 130 : 58,
    clock: 180,
    dankKDEConnect: 84,
    dmsScreenshot: 44,
    clipboard: 44,
    rclone: busy ? 110 : 46,
    easytier: 64,
    fcitx5Indicator: 44,
    systemTray: wideTray ? 860 : busy ? 282 : 108,
    cpuUsage: 84,
    memUsage: 84,
    notificationButton: 42,
    battery: 78,
    controlCenterButton: busy ? 162 : 96,
  };
  const sections = {};
  for (const name of names) {
    sections[name] = model.normalize(config[name + "Widgets"]).map((w) => {
      const id = w.widgetId;
      let size = w.enabled && !hidden.includes(id) ? widths[id] : 0;
      assert.ok(Number.isFinite(size), id);
      if (id === "focusedWindow") size = Math.min(size, w.focusedWindowSize === 0 ? 288 : 456);
      return {
        id,
        size,
        min: Math.min(size, { focusedWindow: 92, music: 130 }[id] ?? size),
        mode: overflow.placement(w, "auto"),
        priority: overflow.priority(w),
      };
    });
  }
  const margin = config.spacing + config.barInsetPadding;
  const plan = overflow.resolve(
    sections,
    {
      length: width - 2 * margin,
      spacing: 6,
      triggerSize: thickness,
      centeringMode: data.centeringMode,
      restoreMargin: 8,
    },
    previous,
  );
  assert.ok(plan.fits);
  const visible = [],
    more = [];
  for (const name of names) {
    const layout = plan.layouts[name];
    const offset = margin + plan.intervals[name].start;
    sections[name].forEach(({ id, size }, i) => {
      const x = layout.positions[i];
      if (x !== null) visible.push({ id, x: x + offset, w: plan.sizes[name][i] });
      else if (size) more.push(id);
    });
    if (layout.buttonPosition !== null) visible.push({ id: "more", x: offset + layout.buttonPosition, w: thickness });
    assert.ok(plan.hidden[name].length * (thickness + 8) + 8 < height - 32);
  }
  for (const id of hidden) assert.ok(!more.includes(id) && !visible.some((v) => v.id === id));
  if (data === preset || data === refined) {
    for (const id of [
      "clock",
      "rclone",
      "easytier",
      "fcitx5Indicator",
      "notificationButton",
      "battery",
      "controlCenterButton",
      ...(workspaceWidth === 352 ? ["focusedWindow"] : []),
      ...(data === refined ? ["dmsScreenshot"] : []),
    ])
      assert.ok(hidden.includes(id) || visible.some((v) => v.id === id), id);
    const clock = visible.find((v) => v.id === "clock");
    assert.equal(clock.x + clock.w / 2, width / 2);
    if (!hidden.includes("systemTray")) assert.equal(more.includes("systemTray"), wideTray);
  }
  return { visible, more, hidden: plan.hidden };
}

function center(data, busy, available = true, editMode = false) {
  const Services = {
    BatteryService: { batteryAvailable: available },
    PowerProfileWatcher: { available: false },
    DgopService: { dgopAvailable: available },
  };
  const widgets = library("Modules/ControlCenter/utils/widgets.js", {
    Services,
    GridLayout: grid,
    ControlCenter: { CcMetrics: { gridStep } },
  });
  const all = data.controlCenterWidgets;
  const columns = data.controlCenterColumns;
  const width = columns * 64 + (columns - 1) * 8;
  const groups = widgets.groupIds(all);
  const qml = source("Modules/ControlCenter/Components/CcTileGrid.qml");
  const sizeFn = qml.split("function sizeWithHiddenTwin(index)")[1].split("function groupAt")[0];
  const size = runInNewContext("(index=>" + sizeFn + ")", { WidgetUtils: widgets, savedWidgets: all });
  const clampFn = qml.split("function clamped(items)")[1].split("function sizeWithHiddenTwin")[0];
  const clamp = runInNewContext("(items=>" + clampFn + ")", {
    WidgetUtils: widgets, columns, maximumRows: 13, Theme: { warden: true },
    root: { editMode }, MprisController: { activePlayer: busy },
  });
  const shownIndices = all.flatMap((t, i) => widgets.inGroup(t, groups) || !widgets.isShown(t) ? [] : [i]);
  const shown = shownIndices.map((i) => ({ ...all[i], ...size(i) }));
  const tiles = clamp(shown);
  if (columns === 6) {
    const brightness = (items) => items.find((t) => t.id === "brightnessSlider");
    assert.equal(brightness(shown).w, 6.5);
    assert.equal(brightness(tiles).w, 6);
  }
  const layout = grid.shrinkRows(
    grid.packCards(
      tiles,
      tiles.map((_, i) => i),
      columns,
      width,
      8,
      64,
      false,
      null,
      gridStep,
      true,
    ),
    tiles.map((t) => widgets.isSmall(t, t.h)),
    48,
  );
  const slots = Array.from(layout.slots, (s, i) => ({ ...s, id: tiles[i].id }));
  if (editMode) {
    // 编辑器从未限宽的 layoutItems 回填实际格位，再合回未显示的快捷组成员。
    const committed = source("Widgets/DEditableGrid.qml").split("function committedItems()")[1].split("function syncTiles")[0];
    const withHidden = qml.split("function withHidden(items)")[1].split("Repeater {")[0];
    const saved = runInNewContext("(items=>" + withHidden + ")((()=>" + committed + ")())", {
      GridUtils: grid, layoutItems: shown, slotLayout: layout, savedWidgets: all, shownIndices,
    });
    assert.deepEqual(JSON.parse(JSON.stringify(saved)), all);
  }
  for (const [i, s] of slots.entries()) {
    if (data === moved || (data === positioned && (busy || editMode)))
      assert.deepEqual([s.row, s.col], [shown[i].row, shown[i].col], s.id);
    assert.ok(s.x >= 0 && s.x + s.w <= width && s.y + s.h <= layout.totalHeight);
    assert.ok(!slots.slice(0, i).some((t) => s.x < t.x + t.w && t.x < s.x + s.w && s.y < t.y + t.h && t.y < s.y + s.h));
    if (s.id === "quickTiles") {
      const members = widgets.groupMembers(all, groups[0]);
      assert.equal(members.length, available ? 2 : 1);
      assert.ok(members.length * 52 - 4 <= s.w);
    }
    if (tiles[i].wardenTile) assert.ok(s.cols > 2 && s.h >= 2 * 18);
  }
  // 合成亮度页正文 400，页头 40，上下内外间距各 8。
  const expanded = grid.insertBand(
    layout,
    tiles.findIndex((t) => t.id === "brightnessSlider"),
    472,
  );
  return { slots, width: width + 32, height: layout.totalHeight + 32, expanded: expanded.totalHeight + 32 };
}
for (const screen of screens) {
  bar(preset, screen, true, [], {}, true);
  bar(refined, screen, true, [], {}, true);
  const quiet = bar(refined, screen, false, ["cpuUsage", "memUsage"]);
  assert.ok(!quiet.visible.some((v) => v.id === "more"));
  const noMore = bar(preset, screen, false, ["githubHeatmapRevive", "clipboard", "cpuUsage", "memUsage"]);
  assert.ok(!noMore.visible.some((v) => v.id === "more"));
  for (const data of [old, preset, six, refined]) {
    const busy = bar(data, screen, true);
    const idle = bar(data, screen, false, [], busy.hidden);
    if (data === refined) {
      assert.deepEqual(idle.more, ["cpuUsage", "memUsage"]);
      const expected = screen[0] === 1755 ? ["music", "dankKDEConnect", "githubHeatmapRevive"] : [];
      assert.deepEqual(busy.more, [...expected, "cpuUsage", "memUsage"]);
      // 仅改变工作区宽度，验证收纳后仍有更多入口，压力解除后恢复。
      const crowded = bar(refined, screen, true, [], busy.hidden, false, 410);
      assert.equal(crowded.more.includes("focusedWindow"), screen[0] === 1755);
      assert.ok(crowded.visible.some((v) => v.id === "more"));
      assert.deepEqual(bar(refined, screen, false, [], crowded.hidden).more, idle.more);
      const geometric = { ...data, centeringMode: "geometric" };
      assert.deepEqual(bar(geometric, screen, true).visible, busy.visible);
    }
    bar(data, screen, true, ["rclone", "music", "cpuUsage", "systemTray", "battery", "dankKDEConnect"]);
    for (const active of [false, true]) {
      const result = active ? busy : idle;
      const cc = center(data, active);
      assert.ok(cc.height <= screen[1] - 100);
      assert.ok(center(data, active, false).height <= screen[1] - 100);
      console.log(
        screen[0],
        data.controlCenterColumns, data === old || data === six ? "原" : "新",
        active ? "忙" : "闲",
        "收纳",
        result.more.join(",") || "无",
        "面板高度",
        cc.height,
        "亮度详情",
        cc.expanded,
        cc.expanded > screen[1] - 100 ? "需滚动" : "可容纳",
      );
    }
  }
}
assert.deepEqual(center(preset, true).slots.slice(0, -1), center(preset, false).slots.slice(0, -1));
const playing = center(refined, true).slots;
const idle = center(refined, false).slots;
assert.deepEqual(playing.slice(0, -1), idle.slice(0, -1));
assert.equal(playing.at(-1).id, "wardenMedia");
assert.equal(playing.at(-1).rows, 3);
assert.equal(idle.at(-1).rows, 1);
assert.deepEqual(playing.filter((s) => s.row === 5).map((s) => s.id), ["audioOutput", "audioInput"]);
for (const available of [false, true]) {
  assert.deepEqual(center(positioned, false, available, true), center(positioned, true, available));
  assert.deepEqual(center(moved, false, available, true), center(moved, true, available));
  for (const busy of [false, true])
    assert.deepEqual(center(moved, busy, available), center(refined, busy, available));
}
console.log("原版固定坐标匹配、拒绝异常、逐字节回退、六列排版与编辑器坐标回写通过");

writeFileSync(join(out, "preview.svg"), preview({ screens, old, preset, bar, center, docks }));
writeFileSync(join(out, "six.svg"), preview({ screens, old: six, preset: refined, bar, center }));
writeFileSync(join(out, "six-positioned.svg"), preview({ screens, old: positioned, preset: moved, bar, center }));
writeFileSync(join(out, "six-positioned.txt"), changes);
