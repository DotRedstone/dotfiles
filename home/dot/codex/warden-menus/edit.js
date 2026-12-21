"use strict";

// 不跨窗口或框架转交操作，不传递选区、链接或剪贴板内容。
async function routeEditMenu(view, params, items, fallback, render, css) {
  const allowed = new Set(["cut", "copy", "paste", "selectAll", "copyLink", "searchWithGoogle"]);
  const url = view.getURL();
  if (!url.startsWith("app://-/") || (params.frame && params.frame !== view.mainFrame) ||
      !view.executeJavaScriptInIsolatedWorld || !Number.isFinite(params.x) || !Number.isFinite(params.y) ||
      items.some(item => item.type !== "separator" && (!allowed.has(item.id) ||
        typeof item.click !== "function" || item.submenu || item.role))) return fallback();

  const spec = items.map(item => item.type === "separator" ? null : [item.id, item.enabled !== false]);
  const args = JSON.stringify([spec, params.x, params.y, css]);
  const current = () => !view.isDestroyed() && view.getURL() === url && view.isFocused();
  let index;
  try {
    index = await view.executeJavaScriptInIsolatedWorld(1088, [{ code: "(" + render + ")(..." + args + ")" }]);
  } catch {
    if (current()) fallback();
    return;
  }
  if (!current() || !Number.isInteger(index) || !spec[index]?.[1]) return;
  items[index].click(items[index]);
}

// 仅用于本地应用顶层文档。保留编辑器焦点，菜单关闭后由客户端执行原动作。
function showEditMenu(spec, x, y, css) {
  const labels = {
    cut: ["剪切", "Cut", "Ctrl+X"], copy: ["复制", "Copy", "Ctrl+C"],
    paste: ["粘贴", "Paste", "Ctrl+V"], selectAll: ["全选", "Select all", "Ctrl+A"],
    copyLink: ["复制链接", "Copy link"], searchWithGoogle: ["使用 Google 搜索", "Search with Google"],
  };
  const zh = /^zh/i.test(document.documentElement.lang) || /^zh/i.test(navigator.language);
  const sheet = new CSSStyleSheet();
  sheet.replaceSync(css);
  globalThis.wardenCloseMenu?.();
  const host = document.createElement("div");
  const shadow = host.attachShadow({ mode: "closed" });
  shadow.adoptedStyleSheets = [sheet];
  const menu = document.createElement("div");
  menu.popover = "manual";
  menu.dataset.wardenEdit = "";
  menu.setAttribute("role", "menu");
  menu.setAttribute("aria-label", zh ? "编辑" : "Edit");
  const rows = [];
  for (const [index, item] of spec.entries()) {
    const row = document.createElement("div");
    menu.append(row);
    row.setAttribute("role", item ? "menuitem" : "separator");
    if (!item) continue;
    const [id, enabled] = item;
    row.textContent = labels[id][zh ? 0 : 1];
    if (labels[id][2]) {
      const key = document.createElement("kbd");
      key.textContent = labels[id][2];
      row.append(key);
    }
    if (enabled) rows.push({ row, index });
    else {
      row.dataset.disabled = "";
      row.setAttribute("aria-disabled", "true");
    }
  }

  return new Promise((resolve, reject) => {
    const listeners = new AbortController();
    const on = (el, event, fn) => el.addEventListener(event, fn, { capture: true, signal: listeners.signal });
    const finish = index => {
      listeners.abort();
      host.remove();
      delete globalThis.wardenCloseMenu;
      resolve(index);
    };
    const cancel = () => finish(-1);
    globalThis.wardenCloseMenu = cancel;
    try {
      shadow.append(menu);
      document.body.append(host);
      menu.showPopover();
      const left = x + menu.offsetWidth + 8 > innerWidth ? innerWidth - menu.offsetWidth - 8 : x;
      const top = y + menu.offsetHeight + 8 > innerHeight ? innerHeight - menu.offsetHeight - 8 : y;
      menu.style.left = Math.max(8, left) + "px";
      menu.style.top = Math.max(8, top) + "px";
      const focus = document.activeElement;
      let active = -1;
      function highlight(i) {
        rows[active]?.row.removeAttribute("data-highlighted");
        active = i;
        rows[i]?.row.setAttribute("data-highlighted", "");
        rows[i]?.row.scrollIntoView({ block: "nearest" });
      }
      for (const [i, { row, index }] of rows.entries()) {
        on(row, "pointerenter", () => highlight(i));
        on(row, "click", e => {
          if (e.isTrusted && e.button === 0 && document.activeElement === focus) finish(index);
        });
      }
      on(menu, "mousedown", e => e.preventDefault());
      on(window, "pointerdown", e => { if (e.target !== host) cancel(); });
      on(window, "blur", cancel);
      on(window, "resize", cancel);
      on(window, "pagehide", cancel);
      on(document, "focusin", e => { if (e.target !== focus) cancel(); });
      on(document, "scroll", cancel);
      on(window, "keydown", e => {
        if (!e.isTrusted) return;
        if (!["Escape", "Enter", " ", "ArrowDown", "ArrowUp", "Home", "End"].includes(e.key)) return cancel();
        e.preventDefault();
        e.stopImmediatePropagation();
        if (e.key === "Escape" || !rows.length) return cancel();
        if (e.key === "Enter" || e.key === " ") return finish(rows[active]?.index ?? -1);
        const n = rows.length;
        if (e.key === "Home") highlight(0);
        if (e.key === "End") highlight(n - 1);
        if (e.key === "ArrowDown") highlight((active + 1) % n);
        if (e.key === "ArrowUp") highlight(active <= 0 ? n - 1 : active - 1);
      });
    } catch (err) {
      listeners.abort();
      host.remove();
      delete globalThis.wardenCloseMenu;
      reject(err);
    }
  });
}

module.exports = { showEditMenu, routeEditMenu };
