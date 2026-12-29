"use strict";
const fs = require("node:fs");
const path = require("node:path");
const {execFileSync} = require("node:child_process");
const sceneAt = require("./scene.js");

function valid(view) {
    return view && typeof view.instance === "string" && view.instance.length > 0 &&
        Number.isSafeInteger(view.revision) && view.revision >= 0 &&
        typeof view.path === "string" && /^\/[^\r\n?#]+\.(png|jpe?g|webp|bmp)$/i.test(view.path);
}

function run(action, state, {inspect, swap, save, readable, directory, now}) {
    if (!["start", "tick", "cancel", "restore", "forget"].includes(action))
        throw Error("请指定 start、tick、cancel、restore 或 forget");
    if (action === "forget") {
        save(null);
        return "已放弃恢复记录";
    }
    if (state !== null && (state?.version !== 1 || typeof state.active !== "boolean" ||
        !valid(state.original) || !valid(state.last) ||
        path.dirname(state.original.path) === directory ||
        (state.last.path !== state.original.path &&
         !["Dawn", "Noon", "Sunset", "Night"].some(name =>
             state.last.path === path.join(directory, name + ".png"))) ||
        (state.active && state.last.path === state.original.path)))
        throw Error("恢复记录损坏");
    if (action === "cancel" || action === "restore") {
        if (!state) return "无恢复记录";
        state = {...state, active: false};
        save(state);
        if (action === "cancel") return "已暂停，保留恢复记录";
    }
    if (action === "tick" && !state?.active) return "未启用";

    const current = inspect();
    if (!valid(current)) throw Error("无法确认 DMS 单图状态");
    // 新 DMS 实例只接受由空路径首次加载的单图。多次变更无法证明仍由本模块持有。
    if (state && (current.path !== state.last.path ||
        current.revision !== (current.instance === state.last.instance ? state.last.revision : 1))) {
        save({...state, active: false});
        throw Error("壁纸已由其他操作更改，已暂停");
    }
    const target = action === "restore" ? state.original.path :
        path.join(directory, sceneAt(now()) + ".png");
    if (!readable(current.path) || !readable(target) || (state && !readable(state.original.path)))
        throw Error("壁纸或原图不可读");
    if (!state) {
        if (path.dirname(current.path) === directory)
            throw Error("当前已是受管图片，无法认定原图");
        state = {version: 1, original: current, last: current, active: false};
    }
    if (current.path === target) {
        if (action === "restore") throw Error("未取得切换凭据");
        if (!state.active || current.instance !== state.last.instance)
            save({...state, last: current, active: true});
        return "当前时段已生效";
    }

    // 先落盘原图并暂停。超时、崩溃或响应异常时不推测写入结果。
    save({...state, active: false});
    const next = swap({...current, target});
    if (!valid(next) || next.path !== target || next.instance !== current.instance ||
        next.revision !== current.revision + 1)
        throw Error("切换未确认，保持暂停");
    save(action === "restore" ? null : {...state, last: next, active: true});
    return action === "restore" ? "已恢复原图并停用" : "已按本地时间选景";
}

function main([action, directory, file]) {
    function ipc(method, ...args) {
        const reply = execFileSync("dms", ["ipc", "call", "wardenLake", method, ...args],
            {encoding: "utf8", timeout: 5000, stdio: ["ignore", "pipe", "ignore"]});
        return JSON.parse(reply);
    }
    let state = null;
    if (action !== "forget") {
        try {
            state = JSON.parse(fs.readFileSync(file, "utf8"));
        } catch (error) {
            if (error.code !== "ENOENT") throw Error("无法读取恢复记录");
        }
    }
    return run(action, state, {
        directory, now: () => new Date(),
        inspect: () => ipc("inspect"),
        swap: request => ipc("swap", JSON.stringify(request)),
        readable(name) {
            fs.accessSync(name, fs.constants.R_OK);
            return fs.statSync(name).isFile();
        },
        save(value) {
            const temp = file + ".new";
            fs.writeFileSync(temp, JSON.stringify(value), {mode: 0o600, flush: true});
            fs.renameSync(temp, file);
        },
    });
}

module.exports = run;
if (require.main === module) {
    try {
        console.log(main(process.argv.slice(2)));
    } catch (error) {
        // 子进程异常可能包含完整 IPC 参数和个人路径。
        console.error(error.code || error instanceof SyntaxError ? "无法核实文件或 DMS 响应" : error.message);
        process.exitCode = 1;
    }
}
