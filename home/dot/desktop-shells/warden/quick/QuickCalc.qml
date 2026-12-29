pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
    id: root

    required property string query
    property var current: null
    property string result: ""
    property string message: ""
    signal refreshed()

    // 只映射含义明确的算术字符，保留原查询用于过期检查。
    function normalizeInput(text) {
        return text.replace(/[０-９（）＋－．／＊＝＾]/g, c => String.fromCharCode(c.charCodeAt(0) - 0xfee0))
                   .replace(/　/g, " ").replace(/−/g, "-").replace(/×/g, "*").replace(/÷/g, "/");
    }

    // 只允许数字运算和同量纲转换。qalc 会容忍残缺输入，甚至原样返回不兼容的单位。
    function expression(text) {
        if (text.length > 128)
            return "";
        text = normalizeInput(text);
        if (!text.startsWith("=") || /[^ -~°]/.test(text))
            return "";
        const s = text.slice(1).trim();
        const units = /^(-?(?:\d+(?:\.\d+)?|\.\d+)) *([a-zA-Z°]+) +to +([a-zA-Z°]+)$/.exec(s);
        if (units) {
            const groups = ["mm cm m km in ft yd mi", "mg g kg oz lb", "ms s min h", "mL L", "°C °F", "B KiB MiB GiB TiB kB MB GB TB"];
            const valid = groups.some(group => {
                const names = group.split(" ");
                return names.includes(units[2]) && names.includes(units[3]);
            });
            return valid ? units[1] + " " + units[2] + " to " + units[3] : "";
        }

        const tokens = s.match(/\d+(?:\.\d+)?|\.\d+|[()+*/^-]/g);
        if (!tokens || tokens.join("") !== s.replace(/ /g, ""))
            return "";
        let depth = 0;
        let operand = true;
        let powers = 0;
        for (let i = 0; i < tokens.length; ++i) {
            const t = tokens[i];
            if (operand) {
                if (t === "(")
                    ++depth;
                else if (/^[.0-9]/.test(t))
                    operand = false;
                else if (t !== "-" || tokens[i + 1] === "-")
                    return "";
            } else if (t === ")") {
                if (--depth < 0)
                    return "";
            } else if (/^[+*/^-]$/.test(t)) {
                if (t === "^" && (++powers > 1 || !/^\d{1,3}$/.test(tokens[i + 1])))
                    return "";
                operand = true;
            } else {
                return "";
            }
        }
        return !operand && depth === 0 ? tokens.join("") : "";
    }

    function cancel() {
        delay.stop();
        deadline.stop();
        const old = current;
        current = null;
        if (old) {
            if (old.running)
                old.signal(9);
            old.destroy();
        }
    }

    onQueryChanged: {
        cancel();
        result = "";
        message = "输入算式或单位换算";
        if (!query.slice(1).trim())
            return;
        if (!expression(query)) {
            message = query.length > 128 ? "输入不能超过 128 个字符"
                    : query.includes("to") ? "请检查单位拼写和量纲"
                    : "请检查数字、运算符和括号";
            return;
        }
        message = "正在计算…";
        delay.restart();
    }

    Timer {
        id: delay
        interval: 100
        onTriggered: {
            root.current = processFactory.createObject(root, {
                command: ["@qalc@", "-defaults", "-nocurrencies", "-nodatasets", "-t", "-m", "500", root.expression(root.query)]
            });
            deadline.start();
            root.current.running = true;
        }
    }

    Timer {
        id: deadline
        interval: 1200
        onTriggered: {
            root.cancel();
            root.message = "计算超时";
            root.refreshed();
        }
    }

    Component {
        id: processFactory
        Process {
            id: job
            clearEnvironment: true
            environment: ({ HOME: "/nonexistent", LC_ALL: "C.UTF-8" })
            stdout: StdioCollector {}
            stderr: StdioCollector {}
            onExited: (code, status) => {
                if (root.current !== job)
                    return;
                deadline.stop();
                root.current = null;
                const value = stdout.text.trim().replace(/−/g, "-");
                const unit = root.expression(root.query).split(" to ")[1];
                const suffix = unit ? " " + unit : "";
                const number = value.slice(0, value.length - suffix.length);
                if (!code && !status && !stderr.text && value.endsWith(suffix) && /^-?\d+(?:\.\d+)?(?:E[+-]?\d+)?$/.test(number))
                    root.result = value;
                else
                    root.message = "无法计算，请检查输入";
                job.destroy();
                root.refreshed();
            }
        }
    }

    function row() {
        return {
            id: "wardenQuick", type: "wardenQuick", section: "wardenQuick",
            name: result || message, subtitle: result ? "回车复制" : "=2*(3+4)   ·   =2 GiB to MiB",
            icon: "calculate", badgeLabel: "计算", iconType: "material", actions: [],
            data: { query: query, value: result },
            primaryAction: result ? { name: "复制", icon: "content_copy", action: "execute" } : null
        };
    }

    function accept(item, copy) {
        if (!query || !result || item.data.query !== query || item.data.value !== result)
            return false;
        copy(result);
        return true;
    }
}
