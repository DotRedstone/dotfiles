"use strict";

// 每项仅匹配一个 HTTPS 主机。只修改原生深色界面的背景层，不覆盖代码和媒体。
const sites = [
  {
    name: "Gemini", host: "gemini.google.com",
    dark: ":is(body, .theme-host).dark-theme",
    // Gemini Islands 独立声明背景变量。升级时核对公开 islands-*.css 中的两个深色主题类。
    islands: ":is(.x11bkym0, .xmtc9b4)",
    base: "bard-sidenav-container, .mat-drawer-content, main, chat-window, .conversation-container, .chat-window, .bottom-container",
    panel: "bard-sidenav, .mat-drawer, .sidenav-container, .side-nav, .gds-side-nav",
    // 首页输入区还包含模式切换，保留透明外层，由原生圆角控件消费色板。
    tokens: {
      // Gemini 新版聊天区使用 Lumi，导航和旧页面仍然使用 Gem 与 Material。
      "--xhrugro": "base",
      "--x1lxru9b": "field",
      "--xes8i4n": "inset",
      "--lumi-sys-color--surface": "base",
      "--lumi-sys-color--surface-background": "base",
      "--lumi-sys-color--surface-dim": "inset",
      "--lumi-sys-color--surface-bright": "field",
      "--gem-sys-color--surface": "base",
      "--gem-sys-color--surface-container-low": "panel",
      "--gem-sys-color--surface-container": "panel",
      "--gem-sys-color--surface-container-high": "field",
      "--gem-sys-color--surface-container-highest": "field",
      "--mat-sidenav-content-background-color": "base",
      "--mat-sidenav-container-background-color": "panel",
    },
  },
  {
    name: "ChatGPT", host: "chatgpt.com",
    dark: 'html:is(.dark, [data-theme="dark"], [data-darkreader-scheme="dark"])',
    auto: 'html:not(.light, [data-theme="light"], [data-darkreader-scheme="light"])',
    // 深色页面可在布局容器上重新定义变量，避免旧色板覆盖根节点。
    scopes: "body, main, #thread, #stage-slideover-sidebar, #thread-bottom-container",
    base: "body, main, #thread, #thread-bottom-container, #page-header, #thread-main, .bg-token-bg-primary, .bg-token-main-surface-primary",
    panel: "#stage-slideover-sidebar, #stage-sidebar-tiny-bar, #sidebar-header, #sidebar, .bg-token-sidebar-surface-primary, [data-testid='sidebar']",
    field: "[data-type='unified-composer'], .user-message-bubble, form:has(#prompt-textarea) .bg-token-bg-primary, .bg-token-composer-surface",
    tokens: {
      "--main-surface-primary": "base", "--main-surface-secondary": "panel",
      "--sidebar-surface-primary": "panel", "--composer-surface": "field",
      "--bg-elevated-primary": "field", "--bg-elevated-secondary": "panel",
      "--bg-tertiary": "field", "--sidebar-surface-secondary": "field",
      "--main-surface-tertiary": "field", "--message-surface": "field", "--bg-primary": "base", "--bg-secondary": "panel",
    },
  },
  {
    name: "GitHub", host: "github.com",
    dark: "html[data-color-mode='dark']:not([data-dark-theme*='high_contrast'])",
    auto: "html[data-color-mode='auto']:not([data-dark-theme*='high_contrast'])",
    base: "body, main, .application-main",
    panel: ".AppHeader, .Layout-sidebar, .discussion-sidebar",
    field: "textarea.comment-form-textarea, .search-input",
  },
  {
    name: "YouTube", host: "www.youtube.com", dark: "html[dark]",
    base: "body, ytd-app, ytd-browse, ytd-watch-flexy",
    panel: "ytd-masthead, ytd-guide-renderer, #guide-content, ytd-mini-guide-renderer",
    field: "ytd-searchbox #container, .ytSearchboxComponentInputBox, #description.ytd-watch-metadata",
  },
];

function siteCSS(site, theme) {
  if (theme?.properties.color_scheme !== "dark") return "";
  const {frame, toolbar_field: field, tab_line: accent} = theme.colors;
  const colors = {
    base: `color-mix(in srgb, ${frame} 96%, ${accent})`,
    inset: `color-mix(in srgb, ${frame} 93%, ${accent})`,
    panel: `color-mix(in srgb, ${frame} 90%, ${accent})`,
    field: `color-mix(in srgb, ${field} 92%, ${accent})`,
  };
  const tokens = Object.entries(site.tokens || {})
    .map(([key, role]) => `${key}: ${colors[role]} !important;`).join("\n");
  // 用户可在站内单独选择深色，只有自动模式依赖浏览器的网页配色偏好。
  const rules = root => `
    ${root}${site.scopes ? `, ${root} :is(${site.scopes})` : ""} { ${tokens} }
    ${root}, ${root} :is(${site.base}) { background-color: ${colors.base} !important; }
    ${root} :is(${site.panel}) { background-color: ${colors.panel} !important; }
    ${site.field ? `${root} :is(${site.field}) { background-color: ${colors.field} !important; }` : ""}
  `;
  const auto = site.auto ? `@media (prefers-color-scheme: dark) { ${rules(site.auto)} }` : "";
  const islands = site.islands ? `${site.islands} { ${tokens} }` : "";
  return `@media (forced-colors: none) { ${rules(site.dark)} ${auto} ${islands} }`;
}

const reader = {name: "Dark Reader 全站实时取色", host: "@reader"};
const readerOrigins = ["http://*/*", "https://*/*"];
const originsFor = site => site === reader ? readerOrigins : ["https://" + site.host + "/*"];

// 只传递颜色给 userContent.css，普通网页与站点特调不叠加。
function readerCSS(theme) {
  if (theme?.properties.color_scheme !== "dark") return "";
  const {frame, toolbar_text, toolbar_field, tab_line} = theme.colors;
  if (![frame, toolbar_text, toolbar_field, tab_line].every(c => /^#[0-9a-f]{6}$/i.test(c))) return "";
  return `@media (prefers-color-scheme: dark) and (forced-colors: none) {
    :root[data-darkreader-mode="dynamic"][data-darkreader-scheme="dark"] {
      --wd-live-surface: color-mix(in srgb, ${frame} 50%, ${toolbar_field}) !important;
      --wd-live-ink: ${toolbar_text} !important;
      --wd-live-accent: ${tab_line} !important;
      --wd-live-base: ${frame} !important;
    }
  }`;
}
