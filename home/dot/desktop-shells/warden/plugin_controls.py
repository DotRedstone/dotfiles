"""修正插件通用表单的回写、焦点与窄屏排版，保留插件导入路径。"""


def install(root, edit):
    plugins = root / "Modules/Plugins"
    widgets = root / "DCommon/Widgets"

    # 插件服务会在保存后广播更新。初始化和重读不应再次触发 savePluginData。
    for component in ("SliderSetting", "SelectionSetting"):
        edit(plugins / f"{component}.qml", [
            ("    function loadValue() {", """    property bool _wardenReading: true

    function loadValue() {"""),
            ("            value = settings.loadValue(settingKey, defaultValue);", """            _wardenReading = true;
            try {
                value = settings.loadValue(settingKey, defaultValue);
            } finally {
                _wardenReading = false;
            }"""),
            ("    onValueChanged: {", """    onValueChanged: {
        if (_wardenReading)
            return;"""),
        ])
    for component, indent in (("ToggleSetting", 12), ("ColorSetting", 8)):
        load = "const loadedValue = settings.loadValue(settingKey, defaultValue);"
        edit(plugins / f"{component}.qml", [(load, "isInitialized = false;\n" + " " * indent + load)])

    # 文字与控件分开的设置行也需要可供读屏软件使用的名称。
    for component, control in (("ToggleSetting", "DToggle"), ("StringSetting", "DTextField"),
                               ("SliderSetting", "DSlider"), ("SelectionSetting", "DDropdown")):
        edit(plugins / f"{component}.qml", [
            (f"    {control} {{", f"""    {control} {{
        Accessible.name: root.label
        Accessible.description: root.description"""),
        ])
    for component in ("StringSetting", "SliderSetting", "ColorSetting", "ListSetting"):
        edit(plugins / f"{component}.qml", [
            ("        text: root.label\n", """        text: root.label
        width: Theme.warden ? parent.width : implicitWidth
        wrapMode: Theme.warden ? Text.Wrap : Text.WordWrap
"""),
            ("wrapMode: Text.WordWrap", "wrapMode: Theme.warden ? Text.Wrap : Text.WordWrap"),
        ])
    edit(plugins / "ToggleSetting.qml", [
        ("width: parent.width - toggle.width - Theme.spacingM", "width: Math.max(0, parent.width - toggle.width - root.spacing)"),
        ("            text: root.label\n", """            text: root.label
            wrapMode: Theme.warden ? Text.Wrap : Text.WordWrap
"""),
        ("wrapMode: Text.WordWrap", "wrapMode: Theme.warden ? Text.Wrap : Text.WordWrap"),
    ])
    edit(plugins / "SelectionSetting.qml", [
        ("    DDropdown {", """    readonly property bool _wardenStacked: !!Theme.warden && width < Theme.fontSizeMedium * 28

    Column {
        visible: root._wardenStacked
        width: parent.width
        spacing: Theme.spacingXS
        StyledText {
            width: parent.width
            wrapMode: Text.Wrap
            text: root.label
            font.weight: Theme.fontWeightMedium
        }
        StyledText {
            width: parent.width
            wrapMode: Text.Wrap
            text: root.description
            visible: text.length > 0
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }

    DDropdown {
        compactMode: root._wardenStacked || !showLabel || (text === "" && description === "")"""),
        ("root.labelToValue[newValue] || newValue", "root.labelToValue[newValue] ?? newValue"),
    ])

    # 使用原生按钮键盘语义，保留上游的拾色器和删除信号。
    edit(plugins / "ColorSetting.qml", [
        ("            width: 100", "            width: Math.max(0, Math.min(100, parent.width - colorLabel.implicitWidth - parent.spacing))"),
        ("""            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor""", """            StyledButton {
                id: colorButton
                anchors.fill: parent
                radius: parent.radius
                Accessible.name: root.label
                Accessible.description: root.value.toString()
                FocusRing { visible: colorButton.visualFocus }"""),
        ("            text: root.value.toString()", "            id: colorLabel\n            text: root.value.toString()"),
    ])
    edit(plugins / "ListSettingRemoveButton.qml", [
        ("    color: removeArea.containsMouse ?", "    color: removeArea.hovered || removeArea.pressed ?"),
        ("""    MouseArea {
        id: removeArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }""", """    StyledButton {
        id: removeArea
        anchors.fill: parent
        radius: root.radius
        Accessible.name: I18n.tr("Remove")
        onClicked: root.clicked()
        FocusRing { visible: removeArea.visualFocus }
    }"""),
    ])
    for component in ("ListSetting", "ListSettingWithInput"):
        edit(plugins / f"{component}.qml", [
            ("            ListSettingRemoveButton {", "            ListSettingRemoveButton {\n                id: removeButton"),
        ])
    edit(plugins / "ListSetting.qml", [
        ("                text: modelData", """                anchors.right: removeButton.left
                anchors.rightMargin: Theme.spacingS
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                text: modelData"""),
    ])
    edit(plugins / "ListSettingWithInput.qml", [
        ("width: modelData.width || 200", "width: Math.min(parent.width, modelData.width || 200)", 2),
        ("                    placeholderText:", "                    Accessible.name: modelData.label || placeholderText\n                    placeholderText:"),
        ("                property var itemData: parent.modelData", """                property var itemData: parent.modelData
                readonly property real cellWidth: Math.max(0, parent.width - removeButton.width - Theme.spacingM * 2 - spacing * root.fields.length) / Math.max(1, root.fields.length)"""),
        ("width: modelData ? (modelData.width || 200) : 200", """width: Math.min(itemRow.cellWidth, modelData?.width || 200)
                        wrapMode: Text.NoWrap"""),
        ('return item[field.id] || "";', 'return item[field.id] ?? "";'),
    ])
    edit(plugins / "PopoutComponent.qml", [
        ("        height: 40", "        height: Math.max(40, headerActionsLoader.height, heading.implicitHeight)"),
        ("            text: root.headerText", """            id: heading
            width: Math.max(0, parent.width - headerActionsLoader.width - Theme.spacingS * 2)
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            text: root.headerText"""),
        ("wrapMode: Text.WordWrap", "wrapMode: Text.Wrap"),
    ])

    # 先计算自然宽度给布局使用，再限制单个标签，不用裁剪整个容器。
    edit(widgets / "DFilterChips.qml", [
        ("chipRepeater.itemAt(i)?.width ?? 0", "chipRepeater.itemAt(i)?.preferredChipWidth ?? 0"),
        ("            width: contentRow.implicitWidth + leadingPadding + root.chipPadding", """            readonly property real labelInset: leadingPadding + root.chipPadding + (hasLeadingIcon ? Style.chipIconSize + contentRow.spacing : 0)
            readonly property real preferredChipWidth: chipLabel.implicitWidth + labelInset
            width: Style.warden && root.width > 0 ? Math.min(root.width, preferredChipWidth) : preferredChipWidth"""),
        ("tooltipText: chip.tooltip || null", "tooltipText: chip.tooltip || (chipLabel.truncated ? chipLabel.text : null)"),
        ("                    text: chip.label +", """                    id: chipLabel
                    width: Math.max(0, chip.width - chip.labelInset)
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    text: chip.label +"""),
    ])
    edit(widgets / "DTabBar.qml", [
        ("                        text: modelData.text ||", """                        id: tabLabel
                        width: Style.warden && tabBar.equalWidthTabs ? Math.min(implicitWidth, Math.max(0, tabItem.width - Style.spacingM)) : implicitWidth
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        text: modelData.text ||"""),
        ("                    control: tabItem", """                    control: tabItem
                    tooltipText: tabLabel.truncated ? tabLabel.text : null"""),
    ])
