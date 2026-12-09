import QtQuick
import Quickshell
import qs.config

// Loads Main.qml of every installed plugin that is enabled in the config.
// A plugin's Main.qml can be any Quickshell object (Scope, PanelWindow, ...).
Item {
    Repeater {
        model: PluginManager.model

        delegate: Item {
            id: slot

            required property string pid
            required property bool hasMain
            required property string mainUrl

            readonly property bool wanted: Config.initialized && slot.hasMain && PluginManager.isEnabled(slot.pid)

            LazyLoader {
                active: slot.wanted
                source: slot.mainUrl
            }
        }
    }
}
