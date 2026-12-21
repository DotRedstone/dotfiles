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
