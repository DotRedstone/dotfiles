// 从已打补丁的本地 QML 中取出启动逻辑，用替身记录参数，不启动终端或读取个人设置。
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";

const source = readFileSync(process.argv[2], "utf8");
const calls = [];
const errors = [];
const env = {
    server_list: [{server: "demo", options: "-p 2222"}],
    history: ["first", "second", "third"],
    max_history: 20,
    pluginService: null,
    terminal: "ghostty",
    ssh_command: "ssh",
    itemsChanged() {},
    ToastService: { showError: e => errors.push(e) },
    Quickshell: { execDetached: args => calls.push(Array.from(args)) }
};
runInNewContext(source.slice(source.indexOf("    function matchQuery"), source.lastIndexOf("}")), env);
function open(server) {
    const item = env.getItems(server).find(x => x.name === server || x.name === "SSH to: " + server);
    assert(item);
    env.executeItem(item);
}
open("second");
assert.deepEqual(env.history, ["second", "first", "third"]);
assert.deepEqual(calls.pop(), ["ghostty", "-e", "ssh", "--", "second"]);
for (const [host, args] of [
    ["demo@example.invalid:2222", ["-p", "2222", "--", "demo@example.invalid"]],
    ["[2001:db8::1]:2200", ["-p", "2200", "--", "2001:db8::1"]],
    ["demo@[2001:db8::1]", ["--", "demo@2001:db8::1"]],
    ["2001:db8::2", ["--", "2001:db8::2"]],
    ["test-host", ["--", "test-host"]]
]) {
    open(host);
    assert.deepEqual(calls.pop(), ["ghostty", "-e", "ssh", ...args]);
}
const history = [...env.history];
for (const invalid of ["-V", "demo:65536", "demo:0", "bad host", "wrong:port", "bad;name"]) open(invalid);
assert.equal(errors.length, 6);
assert.deepEqual(env.history, history);
assert.equal(calls.length, 0);
open("demo");
assert.deepEqual(calls.pop(), ["ghostty", "-e", "sh", "-c", 'exec ssh -p 2222 "$@"', "ssh", "--", "demo"]);
console.log("PASS 13 个合成目标、预设参数、历史去重和无效输入");
