pragma ComponentBehavior: Bound
import QtQuick
import qs.Common
import qs.Modules.Settings.Widgets

SettingsCard {
    tab: "theme"
    title: "Warden UI"
    settingKey: "wardenAppearance"
    visible: Theme.wardenAvailable

    SettingsToggleRow {
        tab: "theme"
        settingKey: "wardenUiEnabled"
        text: I18n.tr("Use Warden controls across the desktop and plugins")
        description: I18n.tr("Keep the bar and control center layout when disabled.")
        checked: !!Theme.warden
        onToggled: checked => SettingsData.set("wardenUiEnabled", checked)
    }

    SettingsButtonGroupRow {
        tab: "theme"
        settingKey: "wardenSelectionRole"
        visible: !!Theme.warden
        text: I18n.tr("Selection color")
        description: I18n.tr("Use a wallpaper color for tabs, menus and sliders.")
        model: [I18n.tr("Primary"), I18n.tr("Secondary"), I18n.tr("Tertiary color")]
        values: ["primary", "secondary", "tertiary"]
        value: SettingsData.wardenSelectionRole
        fallbackValue: "primary"
        onValueSelected: value => SettingsData.set("wardenSelectionRole", value)
    }

    SettingsToggleRow {
        tab: "theme"
        settingKey: "wardenStrongLabels"
        visible: !!Theme.warden
        text: I18n.tr("Bolder labels and icons")
        checked: SettingsData.wardenStrongLabels
        onToggled: checked => SettingsData.set("wardenStrongLabels", checked)
    }

    SettingsSliderRow {
        tab: "theme"
        settingKey: "wardenIslandOpacity"
        visible: Theme.wardenHasIslands
        text: I18n.tr("Bar island opacity")
        minimum: 60
        maximum: 100
        unit: "%"
        value: Math.round(Theme.wardenIslandAlpha * 100)
        onSliderValueChanged: value => SettingsData.set("wardenIslandOpacity", value)
    }
}
