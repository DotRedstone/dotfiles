import QtQuick
import Quickshell

ShellRoot {
    QuickCalc {
        id: calc
        query: ""
        property int index: 0
        property var cases: [
            ["=2*(3+4)", "14"], ["= -2+1", "-1"], ["=2^10", "1024"],
            ["=2 GiB to MiB", "2048 MiB"], ["=1 in to mm", "25.4 mm"],
            ["=（１．５＋２）×４", "14"], ["＝１２÷３", "4"], ["=−.5×2", "-1"],
            ["=1--2", "3"], ["=２＊３／４", "1.5"], ["=－１．５　km to m", "-1500 m"],
            ["=32 °F to °C", "0 °C"], ["=1/0", ""]
        ]

        Component.onCompleted: {
            for (const invalid of ["=", "> hello", "; host", "=1+", "=1 2", "=2(3)", "=(1", "=m", "=1 kg to mm",
                    "=1，2", "=1。5", "=1.2.3", "=1---2", "=--2", "=1＋", "=1 USD to EUR", "=1;ls", "=plot(2)", "=--help", "=1\n2", "=1^9999", "=2^2^2"]) {
                if (expression(invalid))
                    throw Error("accepted " + invalid);
            }
            query = "=1＋";
            if (!message.includes("运算符") || row().primaryAction)
                throw Error("invalid expression hint");
            query = "=1 kg to mm";
            if (!message.includes("单位") || row().primaryAction)
                throw Error("invalid unit hint");
            query = "=999";
            query = cases[0][0];
        }

        onRefreshed: {
            const expected = cases[index][1];
            const item = row();
            let copied = null;
            const accepted = accept(item, value => { copied = value; });
            if (result !== expected || accepted !== !!expected || copied !== (expected || null))
                throw Error(query + " returned " + item.name);
            ++index;
            query = index < cases.length ? cases[index][0] : "";
            if (accept(row(), () => { throw Error("pending copy"); }))
                throw Error("pending row");
            if (accept(item, () => { throw Error("stale copy"); }))
                throw Error("stale row");
            if (index === cases.length) {
                console.warn("PASS results");
                Qt.quit();
            }
        }
    }
}
