import QtQuick
import "NavigationHelpers.js" as Nav

QtObject {
    property bool active
    property bool forceLinearNavigation
    property string viewModeContext
    property string searchMode: "apps"
    property string dmenuMesg: ""
    property string activePluginName: ""
    property string activePluginId: ""
    property bool keyboardNavigationActive
    property int selectedFlatIndex: 1
    property int viewModeVersion
    property int gridColumns: 4
    property var selectedItem
    property var sections: []
    property var flatModel: []
    property int executions
    property int acceptedIndex
    property string searchQuery
    signal itemExecuted()
    signal searchQueryRequested(string query)
    signal modeChanged(string mode, bool userInitiated)
    signal sectionExpanded(string sectionId)

    function getSectionViewMode(id) { return "list" }
    function canChangeSectionViewMode(id) { return false }
    function canCollapseSection(id) { return false }
    function clearPluginFilter() { return false }
    function _cancelPendingSelectionReset() {}
    function executeSelected() { executions++; acceptedIndex = selectedFlatIndex }
    function reset() { setSearchQuery("") }
    function setSearchQuery(query) {
        searchQuery = query
        const list = []
        const section = { id: "apps", title: "应用", flatStartIndex: 1, items: list }
        const flat = [{isHeader: true, section}]
        const names = ["中文 Studio", "中英 Lab & Tools <Demo> \"v2\" O'Neil", "中文 " + "Atlas Studio 工具箱 ".repeat(9), "中央索引", "中文 Reader", "中英 Notes"]
        for (let n = 0; n < 36 && query === "中"; n++) {
            const item = {id: "demo" + n, name: names[n] || "中文 Sample " + n, type: "app",
                          subtitle: n === 1 ? "An offline synthetic application for a very long English subtitle ".repeat(3) :
                                    n === 3 ? "" : "中英混排 · Local preview " + (n + 1),
                          iconType: n % 3 ? "image" : "unicode", icon: n % 3 ? "" : "★", data: {}}
            list.push(item)
            flat.push({item, sectionId: "apps", isHeader: false})
        }
        const result = list.length ? [section] : []
        _applyHighlights(result, query)
        flatModel = flat
        sections = result
        selectedFlatIndex = list.length ? 1 : -1
        updateSelectedItem()
    }

    // 从已安装的 Controller 注入高亮与导航方法。
}
