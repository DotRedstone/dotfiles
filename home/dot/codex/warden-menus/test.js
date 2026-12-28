"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { routeEditMenu, showEditMenu } = require("./edit.js");

async function check({ id = "copy", enabled = true, result = 0, view = {}, params = {} } = {}) {
  const events = [];
  const page = {
    getURL: () => "app://-/index.html", isDestroyed: () => false, isFocused: () => true,
    executeJavaScriptInIsolatedWorld: async (world, [{ code }]) => {
      events.push("open");
      assert.doesNotMatch(code, /sample-selection|example\.invalid/);
      return result;
    },
    ...view,
  };
  const menu = [{ id, enabled, click: () => events.push(id) }, { type: "separator" }];
  await routeEditMenu(page, { x: 8, y: 30, selectionText: "sample-selection",
    linkURL: "https://example.invalid", ...params }, menu,
    () => events.push("native"), String(showEditMenu), "");
  return events;
}

test("操作沿用原回调，禁用、取消、失焦或无效编号不执行", async () => {
  for (const id of ["cut", "copy", "paste", "selectAll", "copyLink", "searchWithGoogle"])
    assert.deepEqual(await check({ id }), ["open", id]);
  for (const result of [-1, 1, 2, null, "0"])
    assert.deepEqual(await check({ result }), ["open"]);
  assert.deepEqual(await check({ enabled: false }), ["open"]);
  assert.deepEqual(await check({ view: { isFocused: () => false } }), ["open"]);
});
test("外部页面、子框架和非文本动作保留原生菜单", async () => {
  assert.deepEqual(await check({ view: { getURL: () => "https://example.invalid" } }), ["native"]);
  assert.deepEqual(await check({ params: { frame: {} } }), ["native"]);
  assert.deepEqual(await check({ id: "saveImageAs" }), ["native"]);
  assert.deepEqual(await check({ view: { executeJavaScriptInIsolatedWorld: null } }), ["native"]);
  assert.deepEqual(await check({ view: { executeJavaScriptInIsolatedWorld: async () => { throw Error(); } } }), ["native"]);
});

test("色板原子替换刷新两套窗口配色，略过损坏色板和正在保存的偏好", async t => {
  const fs = require("node:fs");
  const os = require("node:os");
  const { setTimeout: delay } = require("node:timers/promises");
  const { watchPalette } = require("./palette.js");
  const home = fs.mkdtempSync(os.tmpdir() + "/codex-palette-");
  fs.mkdirSync(home + "/.cache/dms", {recursive: true});
  const file = home + "/.cache/dms/codex-palettes.json";
  const keys = ["appearanceLightChromeTheme", "appearanceDarkChromeTheme"];
  const state = new Map(keys.map(k => [k, {accentSource:"custom", fonts:{ui:"Example"}}]));
  const updates = [], effects = [];
  const pendingWrites = new Map();
  const stop = watchPalette({
    store: {configClient: {}, state, pendingWrites, get: k => state.get(k),
      notifyChangeListeners: k => updates.push(k)},
    applyWriteSideEffects: k => effects.push(k),
  }, home);
  t.after(() => { stop?.(); fs.rmSync(home, {recursive: true}); });
  assert.equal(typeof stop, "function");
  async function apply(accent) {
    const palette = { accent, surface:"#124123", ink:"#ffffff", fonts:{ui:"Ignore"},
      semanticColors:{diffAdded:"#123456",diffRemoved:"#456789",skill:"#654321"} };
    fs.writeFileSync(file + ".tmp", JSON.stringify(Object.fromEntries(keys.map(k => [k, palette]))));
    fs.renameSync(file + ".tmp", file);
    await delay(500);
  }
  await apply("#abcdef");
  assert.deepEqual(updates, keys);
  await apply("#abcdef");
  await apply("invalid");
  assert.deepEqual(updates, keys);
  pendingWrites.set(keys[0], {});
  await apply("#102030");
  assert.deepEqual(updates, [...keys,keys[1]]);
  assert.deepEqual(effects, updates);
  assert.equal(state.get(keys[0]).accent, "#abcdef");
  assert.equal(state.get(keys[1]).accent, "#102030");
  assert.equal(state.get(keys[1]).fonts.ui, "Example");
});
