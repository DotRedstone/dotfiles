"use strict";

const choices = [...sites, reader];
const special = url => sites.find(s => url.startsWith("https://" + s.host + "/"));
let excluded = (localStorage.getItem("excluded") || "").split("\n").filter(Boolean);
function ordinary(url) {
  if (!/^https?:\/\//.test(url) || special(url)) return false;
  const host = new URL(url).hostname.replace(/\.$/, "");
  return !excluded.some(d => host === d || host.endsWith("." + d));
}
const applied = new Map();
let currentTheme;
let pending = Promise.resolve();

// 同一标签页的换色和撤销按顺序执行，避免快速切换时残留旧样式。
function enqueue(action) {
  const result = pending.then(action);
  pending = result.catch(() => console.warn("MD3 website update failed"));
  return result;
}

async function enabled(site) {
  return (site === sites[0] ? localStorage.getItem(site.host) !== "off" : localStorage.getItem(site.host) === "on") &&
    browser.permissions.contains({origins: originsFor(site)});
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

const ordinaryTabs = new Set();
async function paintReader(id, code) {
  if (code) ordinaryTabs.add(id);
  else ordinaryTabs.delete(id);
  await paint(id, code);
}

async function refresh(site, active) {
  if (site === reader) {
    const code = active ? readerCSS(currentTheme) : "";
    const tabs = code ? await browser.tabs.query({url: readerOrigins}) : [];
    const targets = new Set(tabs.filter(t => !t.discarded && ordinary(t.url)).map(t => t.id));
    for (const id of new Set([...ordinaryTabs, ...targets])) {
      try { await paintReader(id, targets.has(id) ? code : ""); }
      catch { forget(id); }
    }
    return;
  }
  const tabs = await browser.tabs.query({url: originsFor(site)[0]});
  const code = active ? siteCSS(site, currentTheme) : "";
  await Promise.all(tabs.map(tab => paint(tab.id, code).catch(() => applied.delete(tab.id))));
}

function updateSites(theme) {
  currentTheme = theme;
  enqueue(async () => {
    for (const site of choices) {
      if (await enabled(site)) await refresh(site, true);
    }
  });
}

function forget(id) {
  ordinaryTabs.delete(id);
  applied.delete(id);
}
browser.tabs.onRemoved.addListener(forget);
browser.tabs.onUpdated.addListener((id, change, tab) => {
  if (change.status === "loading") forget(id);
  if (change.status !== "complete" || !tab.url) return;
  const site = special(tab.url) || (localStorage.getItem(reader.host) === "on" && ordinary(tab.url) && reader);
  if (!site) return;
  enqueue(async () => {
    if (!await enabled(site)) return;
    if (site === reader) await paintReader(id, readerCSS(currentTheme));
    else await paint(id, siteCSS(site, currentTheme));
  });
}, {properties: ["status"]});

browser.runtime.onMessage.addListener(({host, active, domains}, sender) => {
  if (sender.url !== browser.runtime.getURL("options.html")) return;
  if (host === "@exclude") return enqueue(async () => {
    if (typeof domains === "string") {
      const names = domains.trim().toLowerCase().split(/\s+/).filter(Boolean);
      if (names.some(d => !/^[a-z0-9-]+(\.[a-z0-9-]+)*$/.test(d))) throw Error("Invalid domain");
      excluded = [...new Set(names)];
      localStorage.setItem("excluded", excluded.join("\n"));
      if (await enabled(reader)) await refresh(reader, true);
    }
    return excluded.join("\n");
  });
  const site = choices.find(s => s.host === host);
  if (!site) return;
  return enqueue(async () => {
    if (typeof active === "boolean") {
      localStorage.setItem(host, active ? "on" : "off");
      await refresh(site, await enabled(site));
      if (!active && site !== sites[0]) await browser.permissions.remove({origins: originsFor(site)});
    }
    return enabled(site);
  });
});
