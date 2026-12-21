"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { mainBundlePatch, webviewAssetPatch } = require("../../scripts/patches/descriptor.js");
const css = fs.readFileSync(path.join(__dirname, "menu.css"), "utf8");
const { showEditMenu, routeEditMenu } = require("./edit.js");

// 只切换右键入口。普通点击、系统专用操作与其他窗口的原生 API 不变。
const nativeGate = "n=!el&&!(ec&&d.i())&&null!=window.showNativeContextMenu";
const editGate = "if(p.length>0){let t=tR.Menu.buildFromTemplate(p);";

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
  if (!source.includes(editGate)) return source;
  if (!source.includes("installNativeContextMenu(e,t=e.webContents)") ||
      !source.includes("let{editFlags:s}=r")) throw Error("Unexpected Codex editing menu");
  // 使用客户端原有菜单作为回退。只传递动作编号、启用状态与坐标。
  const replacement = 'if(p.length>0){const native=()=>{let t=tR.Menu.buildFromTemplate(p);';
  const end = 't.popup(n)}},(s=eYr(n)).on("context-menu",i)';
  const call = 't.popup(n)};(' + routeEditMenu + ')(eYr(n),r,p,native,' +
    JSON.stringify(String(showEditMenu)) + ',' + JSON.stringify(css) + ') }},(s=eYr(n)).on("context-menu",i)';
  return once(once(source, editGate, replacement), end, call);
}

module.exports = { descriptors: [
  webviewAssetPatch({
    id: "menu-surface", phase: "webview-asset", order: 23101, ciPolicy: "optional",
    assetNeedles: [nativeGate, "--app-menu-item-height"],
    missingDescription: "Codex menu component", skipDescription: "Warden context menu",
    apply: patchMenu,
  }),
  mainBundlePatch({ id: "text-edit", order: 23102, ciPolicy: "optional", apply: patchEditor }),
] };
