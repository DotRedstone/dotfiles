// 独立构造六列输入，预览只使用迁移命令实际写出的合成结果。
import assert from "node:assert/strict";
import { readFileSync, statSync, writeFileSync } from "node:fs";

function sample() {
  const widgets = (ids) => ids.split(" ").map((id) => ({ id, enabled: true }));
  const bar = {
    id: "demo", enabled: true, position: 0, widgetStyle: "pills", screenPreferences: ["A", "B"],
    spacing: 8, innerPadding: 6, barInsetPadding: 2, wardenExpressive: true,
    leftWidgets: widgets("launcherButton workspaceSwitcher cpuUsage memUsage focusedWindow githubHeatmapRevive"),
    centerWidgets: widgets("music clock dankKDEConnect dmsScreenshot"),
    rightWidgets: widgets("orcaStatus rclone easytier fcitx5Indicator systemTray battery controlCenterButton notificationButton"),
  };
  bar.leftWidgets[4].focusedWindowSize = 1;
  bar.centerWidgets[0].mediaShowLyrics = false;
  bar.centerWidgets[1].clockNotificationBadge = false;
  bar.rightWidgets[6].showVpnIcon = false;
  const widths = {
    user: 4, settings: 1, power: 1, wifi: 3, bluetooth: 3, doNotDisturb: 3, nightMode: 3,
    brightnessSlider: 6.5, volumeSlider: 6, wardenMedia: 6, audioOutput: 3, audioInput: 3,
    darkMode: 1, idleInhibitor: 1, lock: 1, plugin_dmsScreenshot: 2, edit: 1, diskUsage: 1,
    runningApps: 1, builtin_vpn: 1, quickTiles: 2, plugin_easytier: 1,
  };
  const tiles = Object.entries(widths).map(([id, w]) => {
    const tile = { id, w, h: id === "wardenMedia" ? 3 : 1, enabled: true };
    if (id === "quickTiles") tile.instanceId = "demo-group";
    if (["diskUsage", "runningApps"].includes(id)) tile.group = "demo-group";
    if (id.endsWith("Slider")) tile.small = true;
    if (id === "diskUsage") tile.showMountPath = false;
    return tile;
  });
  return {
    centeringMode: "index",
    barConfigs: [bar, { ...structuredClone(bar), id: "off", enabled: false }],
    controlCenterColumns: 6,
    controlCenterWidgets: tiles,
    dockConfigs: [{ id: "dock", enabled: true, separatePinnedAndRunningApps: true }],
  };
}

export function checkSix(file, call) {
  const before = sample();
  const read = () => readFileSync(file, "utf8");
  const raw = JSON.stringify(before, null, "\t") + "\r\n";
  writeFileSync(file, raw);
  const flags = ["--six", "--bar", "demo", "--center"];
  assert.match(call(flags.slice(1)), /无变动/);
  call([...flags, "--dock", "dock"], false);
  call(["--six", "--bar", "off"], false);
  const planOf = (args) => call(args).match(/PLAN ([a-f0-9]{64})/)[1];
  const plan = planOf(flags);
  assert.equal(read(), raw);
  for (const region of [["--center"], ["--bar", "demo"]]) {
    const args = ["--six", ...region];
    const partial = planOf(args);
    assert.notEqual(partial, plan);
    call([...args, "--apply", partial]);
    const saved = JSON.parse(read());
    const other = region[0] === "--center" ? "barConfigs" : "controlCenterWidgets";
    assert.deepEqual(saved[other], before[other]);
    call(["--rollback", partial]);
    assert.equal(read(), raw);
  }
  const apply = [...flags, "--apply", plan];
  writeFileSync(file, raw + " ");
  call(apply, false);
  assert.equal(read(), raw + " ");
  writeFileSync(file, raw);
  call(apply);
  const result = read();
  const after = JSON.parse(result);
  const backup = file + ".bak." + plan;
  assert.equal(readFileSync(backup, "utf8"), raw);
  for (const path of [file, backup]) assert.equal(statSync(path).mode & 0o777, 0o600);
  const bar = after.barConfigs[0];
  assert.deepEqual(bar.centerWidgets.map((w) => w.id), ["clock"]);
  const entries = (b) => [...b.leftWidgets, ...b.centerWidgets, ...b.rightWidgets];
  const original = entries(before.barConfigs[0]);
  const changed = entries(bar);
  assert.deepEqual(changed.map((w) => w.id).sort(), original.map((w) => w.id).sort());
  for (const { overflowMode, overflowPriority, ...widget } of changed) {
    if (widget.id === "focusedWindow") {
      assert.equal(widget.focusedWindowSize, 0);
      widget.focusedWindowSize = 1;
    }
    assert.deepEqual(widget, original.find((w) => w.id === widget.id));
  }
  const order = ("user settings power wifi bluetooth doNotDisturb nightMode brightnessSlider volumeSlider " +
    "audioOutput audioInput darkMode idleInhibitor builtin_vpn plugin_easytier quickTiles diskUsage runningApps " +
    "plugin_dmsScreenshot lock edit wardenMedia").split(" ");
  const { leftWidgets, centerWidgets, rightWidgets } = bar;
  assert.deepEqual(after, {
    ...before,
    barConfigs: [{ ...before.barConfigs[0], leftWidgets, centerWidgets, rightWidgets }, before.barConfigs[1]],
    controlCenterWidgets: order.map((id) => before.controlCenterWidgets.find((t) => t.id === id)),
  });
  call(flags, false);
  writeFileSync(file, result + " ");
  call(["--rollback", plan], false);
  assert.equal(read(), result + " ");
  writeFileSync(file, result);
  call(["--rollback", plan]);
  assert.equal(read(), raw);

  for (const change of [
    (s) => s.controlCenterColumns = 8,
    (s, b) => b.widgetStyle = "flat",
    (s, b) => b.enabled = false,
    (s, b) => b.leftWidgets[4].focusedWindowSize = 0,
    (s, b) => b.centerWidgets[3].enabled = false,
    (s, b) => b.rightWidgets.reverse(),
    (s, b) => b.leftOverflowPosition = 0,
    (s, b) => b.rightWidgets[0].overflowPriority = 3,
    (s, b) => s.barConfigs.push(b),
    (s) => s.controlCenterWidgets[7].w = 6,
    (s) => s.controlCenterWidgets[9].h = 2,
    (s) => s.controlCenterWidgets[12].enabled = false,
    (s) => s.controlCenterWidgets[17].group = "other",
    (s) => s.controlCenterWidgets[0].col = 0,
    (s) => s.controlCenterWidgets.reverse(),
  ]) {
    const s = sample();
    change(s, s.barConfigs[0]);
    const custom = JSON.stringify(s);
    writeFileSync(file, custom);
    assert.doesNotMatch(call(flags, false), /PLAN/);
    assert.equal(read(), custom);
  }
  return [before, after];
}

export function checkPositioned(file, call, refined) {
  // 独立列出原数组位置，末行数组顺序和从左到右的坐标顺序不同。
  const original = [
    [0, 0], [0, 4], [0, 5], [1, 0], [1, 3], [2, 0], [2, 3], [3, 0], [4, 0],
    [5, 0], [8, 0], [8, 3], [9, 0], [9, 1], [9, 2], [9, 3], [9, 5],
    null, null, [10, 3], [10, 0], [10, 2],
  ];
  const before = sample();
  const disk = before.controlCenterWidgets.find((t) => t.id === "diskUsage");
  disk.instanceId = "demo-disk";
  const flags = ["--six", "--center", "--positioned"];
  const both = [...flags, "--bar", "demo"];
  const read = () => readFileSync(file, "utf8");
  writeFileSync(file, JSON.stringify(before));
  call(flags, false); // 自动布局不接受定位迁移
  before.controlCenterWidgets.forEach((tile, i) => {
    if (original[i]) [tile.row, tile.col] = original[i];
  });
  const raw = JSON.stringify(before, null, "\t") + "\r\n";
  writeFileSync(file, raw);
  for (const args of [
    ["--six", "--center"], ["--center", "--positioned"], ["--six", "--bar", "demo", "--positioned"],
    [...flags, "--dock", "dock"],
  ]) call(args, false);
  const preview = call(both);
  assert.equal(read(), raw);
  const plan = preview.match(/PLAN ([a-f0-9]{64})/)[1];
  const apply = [...both, "--apply", plan];
  const edited = structuredClone(before);
  edited.controlCenterWidgets[19].col = 4;
  const drift = JSON.stringify(edited);
  writeFileSync(file, drift);
  call(apply, false);
  assert.equal(read(), drift);
  writeFileSync(file, raw);
  const expected = structuredClone(refined);
  const target = [
    ...original.slice(0, 9), [5, 0], [5, 3], [6, 0], [6, 1], [6, 2], [6, 3], [6, 4],
    null, null, [7, 0], [7, 2], [7, 3], [8, 0],
  ];
  expected.controlCenterWidgets.forEach((tile, i) => {
    if (tile.id === "diskUsage") tile.instanceId = disk.instanceId;
    if (!target[i]) return;
    [tile.row, tile.col] = target[i];
    const src = before.controlCenterWidgets.find((t) => t.id === tile.id);
    if (src.row !== tile.row || src.col !== tile.col)
      assert.ok(preview.includes(`${tile.id} (${src.row}, ${src.col}) → (${tile.row}, ${tile.col})`));
  });
  const partial = call(flags).match(/PLAN ([a-f0-9]{64})/)[1];
  call([...flags, "--apply", partial]);
  assert.deepEqual(JSON.parse(read()), { ...before, controlCenterWidgets: expected.controlCenterWidgets });
  call(["--rollback", partial]);
  assert.equal(read(), raw);
  call(apply);
  const result = read();
  const after = JSON.parse(result);
  assert.deepEqual(after, expected);
  assert.equal(readFileSync(file + ".bak." + plan, "utf8"), raw);
  call(both, false);
  writeFileSync(file, result + " ");
  call(["--rollback", plan], false);
  assert.equal(read(), result + " ");
  writeFileSync(file, result);
  call(["--rollback", plan]);
  assert.equal(read(), raw);
  for (const change of [
    (t) => t[19].col = 2,
    (t) => t[9].row = 5.5,
    (t) => delete t[3].row,
    (t) => delete t[8].col,
    (t) => t[0].col = false,
    (t) => t[3].row = true,
    (t) => t[1].col = "4",
    (t) => t[17].row = null,
    (t) => t[18].col = 0,
    (t) => delete t[17].instanceId,
    (t) => t[17].instanceId = t[20].instanceId,
    (t) => t[18].group = t[17].instanceId,
  ]) {
    const s = structuredClone(before);
    change(s.controlCenterWidgets);
    const custom = JSON.stringify(s);
    writeFileSync(file, custom);
    assert.doesNotMatch(call(both, false), /PLAN/);
    assert.equal(read(), custom);
  }
  return [before, after, preview];
}
