// 在没有桌面、剪贴板和应用进程的环境中执行实际 DMS 查询和文件动作函数。
const assert = require("node:assert/strict");
const { spawnSync } = require("node:child_process");
const { readFileSync } = require("node:fs");
const { dirname } = require("node:path");
const vm = require("node:vm");

const [ui, patched, mode] = process.argv.slice(2);
const read = path => readFileSync(path, "utf8");
const controller = read(patched + "/Modals/DLauncherV2/Controller.qml");
const service = read(patched + "/Services/DSearchService.qml");
const forwarded = [];
let refreshed = 0;
const ctx = {
    active: true, searchQuery: "", _searchVersion: 1, searchMode: "files",
    fileSearchSort: "score", fileSearchExt: "", fileSearchFolder: "",
    SettingsData: {}, quickCalc: {query: ""}, explicitQuerySession: false,
    SessionData: {addLauncherHistory() {}, resolveTerminal: () => "stub"},
    SessionService: {openPath: path => forwarded.push(path)},
    DMSService: {appPickerRequested: ({target}) => forwarded.push(target)},
    Quickshell: {
        execDetached: ({workingDirectory}) => forwarded.push(workingDirectory),
        env: name => process.env[name]
    },
    itemExecuted() {}, performSearch() { refreshed++; },
    searchResultsReceived() {}, errorOccurred: assert.fail,
    checking: false, _checked: false, dsearchAvailable: false,
    Proc: {
        runCommand(id, args, callback) {
            assert.equal(args[0], process.env.WARDEN_DSEARCH);
            const p = spawnSync(args[0], args.slice(1), {encoding: "utf8", timeout: 4500});
            assert.ifError(p.error);
            callback(p.stdout, p.status);
        }
    }
};
ctx.root = ctx.Utils = ctx.DSearchService = ctx;
vm.createContext(ctx);
const load = code => vm.runInContext(code, ctx);
function functions(code, first, last) {
    const start = code.indexOf("    function " + first + "(");
    const end = last ? code.indexOf("    function " + last + "(", start) : code.lastIndexOf("}");
    assert(start >= 0 && end > start);
    load(code.slice(start, end));
}

functions(controller, "performFileSearch", "_applyFileSearchResults");
functions(controller, "executeItem", "_resolveDesktopEntry");
functions(controller, "openFile", "copyToClipboard");
functions(service, "ensureChecked");
load(read(ui + "/Modals/DLauncherV2/ControllerUtils.js").replace(".pragma library", ""));
const transform = load("(" + read(ui + "/Modals/DLauncherV2/ItemTransformers.js")
    .match(/function transformFileResult\([\s\S]*?\n\}/)[0] + ")");
ctx.transformFileResult = f => transform(f, "打开", "位置", "路径", "终端", "方式");
ctx.clientPath = "dsearch";
ctx.recheck();
assert(!ctx.dsearchAvailable);
ctx.clientPath = load(service.match(/readonly property string clientPath: (.+)/)[1]);
ctx.recheck();
assert(ctx.dsearchAvailable && ctx.indexVersion === 5);

if (mode === "query") {
    const items = [];
    ctx._applyFileSearchResults = hits => items.push(...hits);
    const queries = ["/f 第一章 复习", "/d 计算机网络"];
    for (const query of queries) {
        ctx.searchQuery = query;
        ctx.fileSearchType = ctx.parseFileSearchPrefix(query).type;
        ctx.performFileSearch();
    }
    process.stdout.write(JSON.stringify(items));
} else {
    const items = JSON.parse(read(0));
    const expected = [];
    for (const item of items) {
        const path = item.data.path;
        assert(item.data.wardenId);
        ctx.executeItem(item);
        ctx.executeAction(item, item.primaryAction);
        expected.push(path, path);
        for (const action of item.actions) {
            if (action.action === "copy_path")
                continue;
            ctx.executeAction(item, action);
            expected.push(action.action === "open_folder" ? dirname(path) : path);
        }
    }
    assert.deepEqual(forwarded, mode === "valid" ? expected : []);
    assert.equal(refreshed, mode === "valid" ? 0 : expected.length);

    // 旧版缓存没有对象标识，不能把它当作刚刚验证过的新结果。
    const missing = {...items[0], data: {...items[0].data, wardenId: ""}};
    ctx.Proc.runCommand = () => assert.fail("missing identity");
    ctx.executeItem(missing);
    ctx.executeAction(missing, missing.primaryAction);

    // 验证完成前切换查询或关闭面板，迟到的成功结果不得打开旧路径。
    let complete;
    ctx.Proc.runCommand = (_, args, callback) => { complete = callback; };
    ctx.executeItem(items[0]);
    ctx._searchVersion++;
    complete("ok", 0);
    ctx.executeItem(items[0]);
    ctx.active = false;
    complete("ok", 0);
    assert.deepEqual(forwarded, mode === "valid" ? expected : []);
    process.stdout.write(JSON.stringify(expected.length));
}
