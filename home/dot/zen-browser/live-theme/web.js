"use strict";

const readerOrigins = ["http://*/*", "https://*/*"];
const applied = new Map();
let excluded = (localStorage.getItem("excluded") || "").split("\n").filter(Boolean);
let currentCSS = "";
let pending = Promise.resolve();

function eligible(url) {
  if (!/^https?:\/\//.test(url)) return false;
  const host = new URL(url).hostname.replace(/\.$/, "");
  return !excluded.some(d => host === d || host.endsWith("." + d));
}

function enabled() {
  return localStorage.getItem("@reader") === "on" &&
    browser.permissions.contains({origins: readerOrigins});
}

// 仅传递色值。是否转换网页由 Dark Reader 决定。
function readerCSS(theme, surface) {
  if (theme.properties.color_scheme !== "dark") return "";
  const {frame, toolbar_text, tab_line} = theme.colors;
  if (![surface, frame, toolbar_text, tab_line].every(c => /^#[0-9a-f]{6}$/i.test(c))) return "";
  return `@media (prefers-color-scheme: dark) and (forced-colors: none) {
    :root[data-darkreader-mode="dynamic"][data-darkreader-scheme="dark"] {
      --wd-live-surface: ${surface} !important;
      --wd-live-container: ${frame} !important;
      --wd-live-ink: ${toolbar_text} !important;
      --wd-live-accent: ${tab_line} !important;
    }
  }`;
}

// 串行处理换色和撤销，避免快速切换时叠加旧样式。
function enqueue(action) {
  const result = pending.then(action);
  pending = result.catch(() => console.warn("MD3 website update failed"));
  return result;
}

async function paint(id, code) {
  const old = applied.get(id);
  if (old === code) return;
  if (old) {
    await browser.tabs.removeCSS(id, {code: old, cssOrigin: "user"});
    applied.delete(id);
  }
  if (code) {
    await browser.tabs.insertCSS(id, {code, cssOrigin: "user"});
    applied.set(id, code);
  }
}

async function refresh() {
  const code = await enabled() ? currentCSS : "";
  const tabs = code ? await browser.tabs.query({url: readerOrigins}) : [];
  const targets = new Set(tabs.filter(t => !t.discarded && eligible(t.url)).map(t => t.id));
  for (const id of new Set([...applied.keys(), ...targets])) {
    try { await paint(id, targets.has(id) ? code : ""); }
    catch { applied.delete(id); } // 受保护或已关闭的页面不影响其余页面。
  }
}

function updateReader(theme, surface) {
  currentCSS = readerCSS(theme, surface);
  return enqueue(refresh);
}

browser.tabs.onRemoved.addListener(id => applied.delete(id));
browser.tabs.onUpdated.addListener((id, change, tab) => {
  if (change.status === "loading") applied.delete(id);
  if (change.status !== "complete" || !currentCSS || localStorage.getItem("@reader") !== "on") return;
  enqueue(async () => {
    if (eligible(tab.url) && await enabled()) await paint(id, currentCSS);
  });
}, {properties: ["status"]});

browser.runtime.onMessage.addListener(({host, active, domains}, sender) => {
  if (sender.url !== browser.runtime.getURL("options.html")) return;
  if (host === "@exclude") {
    if (typeof domains !== "string") return Promise.resolve(excluded.join("\n"));
    const names = domains.trim().toLowerCase().split(/\s+/).filter(Boolean);
    if (names.some(d => !/^[a-z0-9-]+(\.[a-z0-9-]+)*$/.test(d))) return Promise.reject(Error("Invalid domain"));
    return enqueue(async () => {
      excluded = [...new Set(names)];
      localStorage.setItem("excluded", excluded.join("\n"));
      await refresh();
      return excluded.join("\n");
    });
  }
  if (host !== "@reader") return;
  return enqueue(async () => {
    if (typeof active === "boolean") {
      if (active && !await browser.permissions.contains({origins: readerOrigins})) return false;
      localStorage.setItem("@reader", active ? "on" : "off");
      await refresh();
      if (!active) await browser.permissions.remove({origins: readerOrigins});
    }
    return enabled();
  });
});
