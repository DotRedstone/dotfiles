"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { mainBundlePatch, webviewAssetPatch } = require("../../scripts/patches/descriptor.js");
const { watchPalette } = require("./palette.js");
const css = fs.readFileSync(path.join(__dirname, "menu.css"), "utf8");
const { showEditMenu, routeEditMenu } = require("./edit.js");

// 只切换右键入口。普通点击、系统专用操作与其他窗口的原生 API 不变。
const nativeGate = "n=!el&&!(ec&&d.i())&&null!=window.showNativeContextMenu";


function once(source, needle, replacement) {
  if (source.split(needle).length !== 2) throw Error("Codex menu contract changed: " + needle);
  return source.replace(needle, () => replacement);
}

function patchMenu(source) {
  if (!source.includes('void 0===es?"contextmenu":es') || !source.includes("items:er,getItems:eo"))
    throw Error("Unexpected Codex menu props");
  const gate = nativeGate + '&&("contextmenu"!==ey||er?.some(item=>item.nativeRole))';
  const style = 'if(typeof document!=="undefined"&&!document.getElementById("warden-menus")){' +
    'const s=document.createElement("style");s.id="warden-menus";s.textContent=' +
    JSON.stringify(css) + ';document.head.append(s)}';
  return once(source, nativeGate, gate) + "\n;" + style + "\n";
}

function patchEditor(source) {
  if (!source.includes("installNativeContextMenu(e,t=e.webContents)")) return source;
  // 压缩器会重新分配 Electron 和 webContents 的局部名称。只接受已知的菜单结构。
  const start = source.match(/if\(p\.length>0\)\{let t=[\w$]+\.Menu\.buildFromTemplate\(p\);/);
  const end = source.match(/t\.popup\(n\)\}\},\(s=([\w$]+)\(n\)\)\.on\("context-menu",i\)/);
  const flags = source.indexOf("let{editFlags:s}=r", source.indexOf("installNativeContextMenu(e,t=e.webContents)"));
  if (!start || !end || flags < 0 || flags >= start.index || start.index >= end.index ||
      end.index - start.index > 512 || !source.slice(flags, start.index).includes(end[1] + "(n)"))
    throw Error("Unexpected Codex editing menu");
  const replacement = start[0].replace("let t=", "const native=()=>{let t=");
  const call = 't.popup(n)};(' + routeEditMenu + ')(' + end[1] + '(n),r,p,native,' +
    JSON.stringify(String(showEditMenu)) + ',' + JSON.stringify(css) + ') ' + end[0].slice("t.popup(n)".length);
  return once(once(source, start[0], replacement), end[0], call);
}

function patchPalette(source) {
  const gate = "super(),this.store=e,this.afterWrite=t,this.statsig=r}";
  if (!source.includes("applyWriteSideEffects(e){") || !source.includes("appearanceDarkChromeTheme"))
    throw Error("Unexpected Codex theme service");
  return once(source, gate, gate.slice(0, -1) +
    ';(' + watchPalette + ')(this,process.getBuiltinModule("os").homedir())}');
}

module.exports = { descriptors: [
  webviewAssetPatch({
    id: "menu-surface", phase: "webview-asset", order: 23101, ciPolicy: "optional",
    assetNeedles: [nativeGate, "--app-menu-item-height"],
    missingDescription: "Codex menu component", skipDescription: "Warden context menu",
    apply: patchMenu,
  }),
  mainBundlePatch({ id: "text-edit", order: 23102, ciPolicy: "optional", apply: patchEditor }),
  mainBundlePatch({ id: "palette-refresh", order: 23103, ciPolicy: "optional", apply: patchPalette }),
] };
