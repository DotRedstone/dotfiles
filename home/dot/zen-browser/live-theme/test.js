"use strict";

const assert = require("node:assert/strict");
const {test} = require("node:test");
const {readFileSync} = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");

function harness() {
  const grants = new Set(["https://gemini.google.com/*"]);
  const tabs = new Map();
  const prefs = new Map();
  const hooks = {};
  const event = key => ({addListener(fn) { hooks[key] = fn; }});
  const browser = {
    runtime: {getURL: () => "options", onMessage: event("message")},
    permissions: {
      contains: ({origins}) => origins.every(o => grants.has(o)),
      remove: ({origins}) => origins.forEach(o => grants.delete(o)),
    },
    tabs: {
      onUpdated: event("update"), onRemoved: event("remove"),
      async query({url}) {
        if (Array.isArray(url)) {
          assert.ok(url.every(o => grants.has(o)));
          return [
            {id: 21, url: "https://demo.example.org/"}, {id: 22, url: "http://notexample.org/"},
            {id: 23, url: "https://gemini.google.com/"}, {id: 24, url: "https://github.com/"},
            {id: 25, url: "https://other.test/", discarded: true},
          ];
        }
        assert.ok(grants.has(url));
        return [{id: url}];
      },
      async insertCSS(id, {code, cssOrigin}) {
        assert.equal(cssOrigin, "user");
        assert.ok(!tabs.has(id));
        tabs.set(id, code);
      },
      async removeCSS(id, {code}) {
        assert.equal(tabs.get(id), code);
        tabs.delete(id);
      },
    },
  };
  const context = vm.createContext({
    URL, browser, console, localStorage: {getItem: key => prefs.get(key), setItem: (k,v) => prefs.set(k,v)},
  });
  for (const name of ["sites.js", "web.js"]) {
    vm.runInContext(readFileSync(path.join(__dirname, name), "utf8"), context);
  }
  const sync = vm.runInContext("(theme) => {updateSites(theme); return pending}", context);
  const toggle = (host, active) => hooks.message({host, active}, {url: "options"});
  return {tabs, grants, hooks, sync, toggle};
}

function theme(accent, mode = "dark") {
  return {properties: {color_scheme: mode},
    colors: {toolbar_text: "#eeeeee", frame: "#202031", toolbar_field: "#323240", tab_line: accent}};
}

test("默认只给 Gemini 注入样式，换色不叠加，浅色时撤回", async () => {
  const {sync, tabs} = harness();
  await sync(theme("#ffaa55"));
  assert.equal(tabs.size, 1);
  const id = "https://gemini.google.com/*";
  assert.match(tabs.get(id), /\.theme-host\)\.dark-theme/);
  for (const role of ["surface", "surface-background", "surface-dim", "surface-bright"]) {
    assert.ok(tabs.get(id).includes("--lumi-sys-color--" + role + ": color-mix("));
  }
  for (const key of ["--xhrugro", "--x1lxru9b", "--xes8i4n"]) {
    assert.ok(tabs.get(id).includes(key + ": color-mix("));
  }
  assert.match(tabs.get(id), /\.x11bkym0, \.xmtc9b4/);
  assert.doesNotMatch(tabs.get(id), /--code-background|--accent:|\.query-text|--xsnrajy:|--xyj9pdk:/);
  await sync(theme("#88ccff"));
  assert.match(tabs.get(id), /#88ccff/);
  assert.doesNotMatch(tabs.get(id), /#ffaa55/);
  await sync(theme("#448844", "light"));
  assert.equal(tabs.size, 0);
});

test("Gemini 首页输入框和模式栏保留原生形状，其他站点仍可独立填色", async () => {
  const {sync, tabs, grants, toggle} = harness();
  await sync(theme("#ffaa55"));
  const css = tabs.get("https://gemini.google.com/*");
  assert.doesNotMatch(css, /input-area-container|text-input-field|:is\(undefined\)/);
  assert.match(css, /--x1lxru9b: color-mix/);
  grants.add("https://chatgpt.com/*");
  await toggle("chatgpt.com", true);
  assert.match(tabs.get("https://chatgpt.com/*"), /unified-composer.*background-color/);
});

test("站点开关相互独立，停用时撤回 CSS 和可选权限", async () => {
  const {sync, grants, tabs, toggle} = harness();
  await sync(theme("#ffaa55"));
  await toggle("gemini.google.com", false);
  for (const host of ["chatgpt.com", "github.com", "www.youtube.com"]) {
    const url = "https://" + host + "/*";
    grants.add(url);
    assert.equal(await toggle(host, true), true);
    assert.equal(tabs.size, 1);
    assert.match(tabs.get(url), /forced-colors: none/);
    await toggle(host, false);
    assert.equal(tabs.size, 0);
    assert.ok(!grants.has(url));
  }
  await sync(theme("#aabbcc"));
  assert.equal(tabs.size, 0);
  await toggle("gemini.google.com", true);
  assert.equal(tabs.size, 1);
});

test("跳过相似域名、非 HTTPS 和非设置页消息", async () => {
  const {hooks, sync, tabs} = harness();
  for (const url of ["https://gemini.google.com.example.org/", "http://gemini.google.com/"]) {
    hooks.update(6, {status:"complete"}, {url});
  }
  assert.equal(hooks.message({host:"gemini.google.com", active:false}, {url:"other"}), undefined);
  await sync(theme("#aabbcc"));
  assert.equal(tabs.size, 1);
  assert.ok(!tabs.has(6));
});

test("Gemini 重开不再申请已有权限，其他站点拒绝授权后保持关闭", async () => {
  const inputs = [];
  const requests = [];
  const messages = [];
  const context = vm.createContext({
    document: {
      querySelector: () => ({append() {}}),
      createElement(tag) {
        const element = {append() {}};
        if (tag === "input") inputs.push(element);
        return element;
      },
    },
    browser: {
      runtime: {async sendMessage({host, active}) {
        if (typeof active === "boolean") messages.push([host, active]);
        return active ?? false;
      }},
      permissions: {async request({origins}) { requests.push(...origins); return false; }},
    },
  });
  for (const name of ["sites.js", "options.js"]) {
    vm.runInContext(readFileSync(path.join(__dirname, name), "utf8"), context);
  }
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(inputs.length, 5);
  for (const input of inputs) {
    input.checked = true;
    await input.onclick();
    assert.equal(input.disabled, false);
  }
  assert.deepEqual(messages, [["gemini.google.com", true]]);
  assert.deepEqual(requests, ["http://*/*", "https://*/*", "https://chatgpt.com/*", "https://github.com/*", "https://www.youtube.com/*"]);
  assert.deepEqual(inputs.map(input => input.checked), [false, true, false, false, false]);
});

test("全站同步需单独启用，排除子域、休眠标签和独立站点，关闭后释放权限", async () => {
  const {sync, tabs, grants, hooks, toggle} = harness();
  grants.add("http://*/*");
  grants.add("https://*/*");
  await sync(theme("#abd0aa"));
  assert.equal(tabs.size, 1);
  assert.equal(await toggle("@reader", true), true);
  assert.equal(tabs.size, 3);
  assert.match(tabs.get(21), /--wd-live-accent: #abd0aa/);
  await sync(theme("#ffaaaa"));
  assert.match(tabs.get(22), /--wd-live-accent: #ffaaaa/);
  await hooks.message({host: "@exclude", domains: "EXAMPLE.ORG"}, {url: "options"});
  assert.ok(!tabs.has(21) && tabs.has(22));
  await sync(theme("#ffaaaa", "light"));
  assert.equal(tabs.size, 0);
  await sync(theme("#abd0aa"));
  assert.ok(!tabs.has(21) && tabs.has(22));
  await toggle("@reader", false);
  assert.deepEqual([...grants], ["https://gemini.google.com/*"]);
  assert.deepEqual([...tabs.keys()], [...grants]);
});

test("ChatGPT 在系统深色和 Dark Reader 下覆盖局部色板，保留显式浅色", async () => {
  const {sync, tabs, grants, toggle} = harness();
  const url = "https://chatgpt.com/*";
  grants.add(url);
  await sync(theme("#abd0aa"));
  await toggle("chatgpt.com", true);
  const css = tabs.get(url);
  assert.match(css, /data-darkreader-scheme="dark"/);
  assert.match(css, /prefers-color-scheme: dark.*html:not\(\.light/s);
  assert.match(css, /#thread-bottom-container\) \{ --main-surface-primary:/);
  assert.match(css, /--bg-elevated-primary: color-mix/);
  await sync(theme("#ffaaaa"));
  assert.doesNotMatch(tabs.get(url), /#abd0aa/);
  await sync(theme("#abd0aa", "light"));
  assert.ok(!tabs.has(url));
});
