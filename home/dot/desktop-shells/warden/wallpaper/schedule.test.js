"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const run = require("./schedule.js");

const guard = {};
vm.runInNewContext(fs.readFileSync(__dirname + "/guard.js", "utf8"), guard);

const original = "/sample/原 图.jpg";
function fixture() {
    const writes = [];
    const settings = {_hasLoaded: true, _parseError: false};
    const session = {
        ...settings, _isReadOnly: false, _hasUnsavedChanges: false,
        perMonitorWallpaper: false, perModeWallpaper: false,
        wallpaperCyclingEnabled: false, wallpaperCyclingFolderPath: "",
        wallpaperPathLight: "", wallpaperPathDark: "", monitorWallpapers: {},
        monitorWallpapersLight: {}, monitorWallpapersDark: {}, monitorCyclingSettings: {},
        wallpaperPath: original, wallpaperRevision: 0,
        setWallpaper(name) {
            writes.push(name);
            this.wallpaperPath = name;
            this.wallpaperRevision++;
        },
    };
    const f = {
        directory: "/lake", session, settings, writes, state: null, instance: "one", hour: 5,
        readable: () => true,
        save: state => { f.state = structuredClone(state); },
        inspect: () => guard.snapshot(session, settings, f.instance),
        swap: req => guard.swap(session, settings, f.instance, req),
        now: () => new Date(2026, 11, 1, f.hour),
        call: action => run(action, f.state, f),
    };
    return f;
}

test("未授权的启动、取消和定时触发不连接 DMS", () => {
    const f = fixture();
    f.inspect = () => assert.fail();
    for (const action of ["tick", "cancel", "restore"]) f.call(action);
    assert.equal(f.state, null);
});

test("启动、跨时段唤醒、重启与恢复原图，不补放或重复设置", () => {
    const f = fixture();
    f.call("start");
    f.call("tick");
    f.hour = 19;
    f.call("tick");
    f.instance = "two";
    f.session.wallpaperRevision = 1;
    f.hour = 0;
    f.call("tick");
    f.call("restore");
    f.call("tick");
    assert.deepEqual(f.writes, ["/lake/Dawn.png", "/lake/Sunset.png", "/lake/Night.png", original]);
    assert.equal(f.state, null);
});

test("取消后保留原图，重新启动不将上次景色当作原图", () => {
    const f = fixture();
    f.call("start");
    f.call("cancel");
    f.hour = 12;
    f.call("tick");
    assert.equal(f.writes.length, 1);
    f.call("start");
    f.call("restore");
    assert.equal(f.writes.at(-1), original);
});

test("未就绪、轮播、分屏、明暗路径和未知字段均拒绝写入", () => {
    for (const change of [
        {_hasLoaded: false}, {_parseError: true}, {_isReadOnly: true}, {_hasUnsavedChanges: true},
        {perMonitorWallpaper: true}, {perModeWallpaper: true}, {wallpaperCyclingEnabled: true},
        {wallpaperCyclingFolderPath: "/folder"}, {wallpaperPathLight: "/sun.png"},
        {wallpaperPathDark: "/moon.png"}, {monitorWallpapers: {A: "/a.png"}},
        {monitorCyclingSettings: {A: {enabled: true}}}, {monitorWallpapersDark: null},
        {wallpaperPath: "#abcdef"}, {wallpaperPath: "/lake/Night.png"}, {wallpaperPath: "/sample.mov"},
        {wallpaperCyclingEnabled: undefined},
    ]) {
        const f = fixture();
        Object.assign(f.session, change);
        assert.throws(() => f.call("start"));
        assert.equal(f.writes.length, 0);
    }
});

test("手动换图、同一会话换回同图均不抢回或恢复", () => {
    for (const back of [false, true]) {
        const f = fixture();
        f.call("start");
        f.session.setWallpaper("/manual.png");
        if (back) f.session.setWallpaper("/lake/Dawn.png");
        const count = f.writes.length;
        f.hour = 17;
        assert.throws(() => f.call("tick"));
        assert.equal(f.state.active, false);
        assert.throws(() => f.call("restore"));
        f.call("forget");
        assert.equal(f.writes.length, count);
    }
});

test("读取和写入间发生冲突，DMS 内部复核拒绝执行", () => {
    for (const mutate of [
        f => { f.session.wallpaperCyclingEnabled = true; },
        f => { f.session.perMonitorWallpaper = true; },
        f => { f.settings._parseError = true; },
        f => { f.instance = "new"; },
        f => { f.session.wallpaperRevision++; },
        f => { f.session.wallpaperPath = "/manual.png"; },
    ]) {
        const f = fixture();
        const swap = f.swap;
        f.swap = request => {
            assert.equal(f.state.original.path, original);
            assert.equal(f.state.active, false);
            mutate(f);
            return swap(request);
        };
        assert.throws(() => f.call("start"));
        assert.equal(f.writes.length, 0);
    }
});

test("原图不可读、记录损坏或落盘失败时不切换", () => {
    for (const mutate of [
        f => { f.readable = () => false; },
        f => { f.state = {}; },
        f => { f.save = () => { throw Error("disk"); }; },
        f => { f.inspect = () => "ERROR"; },
    ]) {
        const f = fixture();
        mutate(f);
        assert.throws(() => f.call("start"));
        assert.equal(f.writes.length, 0);
    }
    const f = fixture();
    f.call("start");
    f.readable = name => name !== original;
    assert.throws(() => f.call("restore"));
    assert.equal(f.state.active, false);
    assert.equal(f.writes.length, 1);
});

test("IPC 写入后丢失响应不认领，后续调度和恢复均不写", () => {
    const f = fixture();
    const swap = f.swap;
    f.swap = request => { swap(request); throw Error("timeout"); };
    assert.throws(() => f.call("start"));
    f.hour = 20;
    f.call("tick");
    assert.throws(() => f.call("restore"));
    assert.equal(f.writes.length, 1);
});

test("新实例已多次换图时拒绝恢复，即使路径相同", () => {
    const f = fixture();
    f.call("start");
    f.instance = "other";
    f.session.wallpaperRevision = 3;
    assert.throws(() => f.call("restore"));
    assert.equal(f.writes.length, 1);
});

test("模拟打包后的 CLI、IPC 参数、私有记录和异常响应", t => {
    const {spawnSync} = require("node:child_process");
    const dir = fs.mkdtempSync(__dirname + "/.test-");
    t.after(() => fs.rmSync(dir, {recursive: true, force: true}));
    const bin = dir + "/bin";
    fs.mkdirSync(bin);
    for (const name of ["scene.js", "schedule.js"])
        fs.symlinkSync(__dirname + "/" + name, bin + "/" + name);
    const initial = {path: dir + "/原 图.png", instance: "offline", revision: 1};
    fs.copyFileSync(__dirname + "/Night.png", initial.path);
    fs.writeFileSync(dir + "/view", JSON.stringify(initial));
    // 子进程只能找到合成的 dms，不能回退到宿主 PATH。
    fs.writeFileSync(bin + "/dms", `#!${process.execPath}
const fs = require("node:fs");
const [ipc, call, target, action, payload] = process.argv.slice(2);
if (ipc !== "ipc" || call !== "call" || target !== "wardenLake") process.exit(1);
const view = JSON.parse(fs.readFileSync("view", "utf8"));
if (action === "swap") {
    const req = JSON.parse(payload);
    if (req.path !== view.path || req.revision !== view.revision) process.exit(2);
    view.path = req.target;
    view.revision++;
    fs.writeFileSync("view", JSON.stringify(view));
}
console.log(process.env.INVALID || JSON.stringify(view));
`, {mode: 0o700});
    const file = dir + "/owner.json";
    function invoke(action, invalid = "") {
        const result = spawnSync(process.execPath,
            ["--preserve-symlinks-main", bin + "/schedule.js", action, __dirname, file],
            {cwd: dir, env: {PATH: bin, HOME: dir, INVALID: invalid}, encoding: "utf8"});
        assert.equal(result.status, invalid ? 1 : 0, result.stderr);
    }
    invoke("start", "ERROR: unavailable");
    assert.equal(fs.existsSync(file), false);
    invoke("start");
    assert.equal(fs.statSync(file).mode & 0o777, 0o600);
    assert.deepEqual(JSON.parse(fs.readFileSync(file)).original, initial);
    invoke("restore");
    assert.equal(JSON.parse(fs.readFileSync(file)), null);
    assert.equal(JSON.parse(fs.readFileSync(dir + "/view")).path, initial.path);
});
