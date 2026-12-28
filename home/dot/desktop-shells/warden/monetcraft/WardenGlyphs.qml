pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string base: Quickshell.env("HOME") + "/.local/share/warden-monetcraft/current/"
    property var table: null
    readonly property bool ready: table !== null && face.status === FontLoader.Ready
    readonly property string family: face.name

    FileView {
        id: mapping
        path: root.base + "map.json"
        printErrors: false
        onLoaded: {
            try {
                root.table = JSON.parse(mapping.text());
            } catch (e) {
                root.table = null;
            }
        }
    }

    readonly property string rendered: Quickshell.env("HOME") + "/.local/share/warden-monetcraft/rendered/"
    property var dock: null

    FileView {
        id: dockIndex
        path: root.rendered + "dock.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const index = JSON.parse(text());
                root.dock = /^(Light|Dark)-[0-9a-f]{64}$/.test(index.theme) && Array.isArray(index.apps) ? index : null;
            } catch (e) {
                root.dock = null;
            }
        }
        onLoadFailed: root.dock = null
    }

    function dockIcon(name) {
        if (!dock || !name || !/^[A-Za-z0-9_.+-]+$/.test(name) || !dock.apps.includes(name))
            return "";
        return "file://" + rendered + dock.theme + "/scalable/apps/" + name + ".svg";
    }

    FontLoader {
        id: face
        source: root.table ? "file://" + root.base + "MonetCraftSymbols-VF.ttf" : ""
    }

    function lookup(group, key) {
        const cp = ready && key ? table[group]?.[key] : null;
        return Number.isInteger(cp) && cp >= 0x100000 && cp <= 0x10fffd ? String.fromCodePoint(cp) : "";
    }

    function isQQMenu(entries) {
        return entries.some(entry => /^(?:退出\s*QQ|(?:Exit|Quit)\s+QQ)$/i.test((entry.text ?? "").replace(/&/g, "").trim()));
    }

    function tray(item, source) {
        const id = item?.id ?? "";
        // Blueman 通过图标名而非 SNI 状态区分开关和设备连接。
        if (id === "blueman") {
            const name = String(source || item?.icon || "").split("?")[0].split("/").pop()
                .replace(/\.(svg|png)$/, "").replace(/-symbolic$/, "");
            switch (name) {
            case "blueman-active": return lookup("symbols", "bluetooth_connected");
            case "blueman-disabled": return lookup("symbols", "bluetooth_disabled");
            case "blueman-tray": return lookup("symbols", "bluetooth");
            default: return "";
            }
        }
        // Tauri 的 main-tray ID 可由多个程序共用，不能单独作为应用标识。
        if (id === "tray-icon tray app main-tray" && item?.title === "am-gui")
            return app(item.title);
        // Chromium 托盘序号可重复，只有产品名也匹配才替换图标。
        if (/^chrome_status_icon_[0-9]+$/.test(id)) {
            const product = item?.tooltipTitle?.toLowerCase() ?? "";
            return app(product === "chatgpt" ? "codex" : product);
        }
        return app(id) || app(source);
    }

    // 应用别名与 Material 名称分离，避免把 code 操作显示为编辑器标志。
    function app(value) {
        if (!ready || !value)
            return "";
        const key = String(value).toLowerCase().split("?")[0].replace(/^image:\/\/icon\//, "");
        if (key.startsWith("org.feeluown.mobile.nucleus.nucleusmainkt"))
            return lookup("desktop", "mc_fuoevolve");
        if (key.includes("/") && !/\/(icons|pixmaps)\/.*\.(svg|png|xpm)$/.test(key))
            return "";
        // org.telegram.desktop 等应用 ID 本身以 .desktop 结尾。
        const name = key.split("/").pop();
        return lookup("apps", name) || lookup("apps", name.replace(/\.(desktop|svg|png|xpm)$/, ""));
    }
}
