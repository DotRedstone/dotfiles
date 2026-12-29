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
