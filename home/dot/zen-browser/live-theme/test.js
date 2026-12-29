"use strict";

const assert = require("node:assert/strict");
const {test} = require("node:test");
const {readFileSync} = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");

const source = name => readFileSync(path.join(__dirname, name), "utf8");
const origins = ["http://*/*", "https://*/*"];
const hosts = ["chatgpt.com", "gemini.google.com", "github.com", "www.youtube.com", "demo.example.org"];

function harness() {
  const grants = new Set();
  const tabs = new Map();
  const prefs = new Map();
  const hooks = {};
  const event = key => ({addListener(fn) { hooks[key] = fn; }});
  const browser = {
    runtime: {
      getURL: () => "options", onMessage: event("message"),
      connectNative: () => ({onMessage: event("palette"), onDisconnect: event("disconnect")}),
    },
    theme: {async update(theme) { hooks.theme = theme; }},
    permissions: {
      contains: ({origins}) => origins.every(o => grants.has(o)),
      remove: ({origins}) => origins.forEach(o => grants.delete(o)),
    },
    tabs: {
      onUpdated: event("update"), onRemoved: event("remove"),
      async query({url}) {
        assert.deepEqual([...url], origins);
        assert.ok(url.every(o => grants.has(o)));
        return [
          ...hosts.map(host => ({id: host, url: "https://" + host + "/"})),
          {id: "http", url: "http://notexample.org/"},
          {id: "asleep", url: "https://other.test/", discarded: true},
        ];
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
  for (const name of ["web.js", "background.js"]) vm.runInContext(source(name), context);
  const flush = () => vm.runInContext("pending", context);
  function sync(accent = "#abd0aa", mode = "dark") {
    hooks.palette({surface: "#121212", properties: {color_scheme: mode},
      colors: {toolbar_text: "#eeeeee", frame: "#202031", tab_line: accent}});
    return flush();
  }
  const message = data => hooks.message(data, {url: "options"});
  const toggle = active => message({host: "@reader", active});
  const grant = () => origins.forEach(o => grants.add(o));
  return {tabs, grants, hooks, prefs, sync, toggle, grant, message, flush};
}

test("默认只更新窗口，旧单站开关和授权不能开启全站同步", async () => {
  const {sync, tabs, hooks, grants, prefs, message, toggle, grant} = harness();
  prefs.set("chatgpt.com", "on");
  grants.add("https://chatgpt.com/*");
  await sync();
  assert.equal(hooks.theme.colors.frame, "#202031");
  assert.ok(!("surface" in hooks.theme));
  assert.equal(message({host: "chatgpt.com", active: true}), undefined);
  assert.equal(await toggle(true), false);
  grant();
  await sync();
  assert.equal(tabs.size, 0);
  assert.equal(hooks.message({host: "@reader", active: true}, {url: "other"}), undefined);
});

test("所有网站共用动态深色变量，跳过休眠页面，不设置网页背景或站点选择器", async () => {
  const {sync, tabs, grant, toggle} = harness();
  grant();
  await sync();
  assert.equal(await toggle(true), true);
  assert.deepEqual([...tabs.keys()], [...hosts, "http"]);
  assert.equal(new Set(tabs.values()).size, 1);
  const css = tabs.get("http");
  assert.match(css, /prefers-color-scheme: dark.*forced-colors: none/);
  assert.match(css, /:root\[data-darkreader-mode="dynamic"\]\[data-darkreader-scheme="dark"\]/);
  assert.match(css, /--wd-live-surface: #121212/);
  assert.match(css, /--wd-live-container: #202031/);
  assert.match(css, /--wd-live-ink: #eeeeee/);
  assert.match(css, /--wd-live-accent: #abd0aa/);
  assert.doesNotMatch(css, /background-color|\.dark-theme|#thread|--gem-|--main-surface/);
});

test("换色不叠加，浅色、异常色值或关闭时撤回，关闭时释放权限", async () => {
  const {sync, tabs, grant, grants, toggle} = harness();
  grant();
  await toggle(true);
  await sync();
  await sync("#ffaaaa");
  assert.match(tabs.get("http"), /#ffaaaa/);
  assert.doesNotMatch(tabs.get("http"), /#abd0aa/);
  await sync("#ffaaaa", "light");
  assert.equal(tabs.size, 0);
  await sync();
  await sync("#aaa; color: red");
  assert.equal(tabs.size, 0);
  await sync();
  assert.equal(await toggle(false), false);
  assert.equal(grants.size, 0);
  assert.equal(tabs.size, 0);
});

test("保留旧全站开关和域名排除，已打开与新加载页面都遵循相同边界", async () => {
  const {sync, tabs, grant, prefs, hooks, message, flush} = harness();
  prefs.set("@reader", "on");
  grant();
  await sync();
  assert.equal(await message({host: "@exclude", domains: "EXAMPLE.ORG\nexample.org"}), "example.org");
  assert.ok(!tabs.has("demo.example.org") && tabs.has("http"));
  await assert.rejects(message({host: "@exclude", domains: "https://example.org/"}), /Invalid domain/);
  for (const url of ["about:blank", "https://a.example.org/", "https://new.test/"]) {
    hooks.update(url, {status: "complete"}, {url});
  }
  await flush();
  assert.ok(!tabs.has("about:blank") && !tabs.has("https://a.example.org/"));
  assert.equal(tabs.get("https://new.test/"), tabs.get("http"));
});

test("设置页只在点击时请求全站授权，拒绝后保持关闭", async () => {
  const input = {};
  const requests = [];
  const context = vm.createContext({
    document: {querySelector: selector => selector === "#reader" ? input : {}},
    browser: {
      runtime: {async sendMessage({active}) { assert.equal(active, undefined); return false; }},
      permissions: {async request({origins}) { requests.push(...origins); return false; }},
    },
  });
  vm.runInContext(source("options.js"), context);
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(requests.length, 0);
  input.checked = true;
  await input.onclick();
  assert.deepEqual(requests, origins);
  assert.equal(input.disabled, false);
  assert.equal(input.checked, false);
});
