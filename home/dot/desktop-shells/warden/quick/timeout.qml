import QtQuick
import Quickshell

ShellRoot {
    QuickCalc {
        id: calc
        query: ""
        Component.onCompleted: query = "=10"
        Timer {
            running: true
            interval: 300
            onTriggered: {
                if (!calc.current?.running)
                    throw Error("missing first job");
                calc.query = "=11";
                if (calc.current)
                    throw Error("job retained");
            }
        }
        onRefreshed: {
            if (query !== "=11" || result || message !== "计算超时" || current)
                throw Error("unexpected completion");
            console.warn("PASS timeout")
            Qt.quit();
        }
    }
}
