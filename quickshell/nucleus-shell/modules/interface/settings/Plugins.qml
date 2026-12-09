import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.modules.components
import qs.plugins

ContentMenu {
    title: "Plugins"
    description: "Enable, disable and configure installed plugins."

    ContentCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: Metrics.spacing(12)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Metrics.spacing(2)

                StyledText {
                    text: "Plugins run code on your machine. Only enable plugins you trust."
                    font.pixelSize: Metrics.fontSize(14)
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
                StyledText {
                    text: "Plugins that replace parts of the shell are fully removed after reloading the shell."
                    font.pixelSize: Metrics.fontSize(12)
                    opacity: 0.7
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }

            StyledButton {
                icon: "refresh"
                text: "Rescan"
                secondary: true
                onClicked: PluginManager.refresh()
            }

            StyledButton {
                icon: "restart_alt"
                text: "Reload shell"
                secondary: true
                onClicked: Quickshell.reload(true)
            }
        }
    }

    ContentCard {
        visible: PluginManager.model.count === 0

        StyledText {
            text: PluginManager.ready ? "No plugins installed" : "Looking for plugins..."
            font.pixelSize: Metrics.fontSize(20)
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }
        StyledText {
            visible: PluginManager.ready
            text: "Find some in the Store page."
            font.pixelSize: Metrics.fontSize(13)
            opacity: 0.7
            Layout.alignment: Qt.AlignHCenter
        }
    }

    Repeater {
        model: PluginManager.model

        delegate: ContentCard {
            id: card

            required property string pid
            required property string name
            required property string version
            required property string author
            required property string description
            required property bool hasMain
            required property bool hasSettings
            required property string settingsUrl

            readonly property bool isOn: PluginManager.isEnabled(card.pid)

            RowLayout {
                Layout.fillWidth: true
                spacing: Metrics.spacing(12)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Metrics.spacing(2)

                    StyledText {
                        text: card.name + (card.version !== "" ? "  v" + card.version : "")
                        font.pixelSize: Metrics.fontSize(18)
                        font.bold: true
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    StyledText {
                        visible: card.author !== ""
                        text: "by " + card.author
                        font.pixelSize: Metrics.fontSize(12)
                        opacity: 0.7
                    }
                    StyledText {
                        visible: card.description !== ""
                        text: card.description
                        font.pixelSize: Metrics.fontSize(13)
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    StyledText {
                        visible: !card.hasMain
                        text: "This plugin has no Main.qml, so it can't be enabled."
                        font.pixelSize: Metrics.fontSize(12)
                        color: Appearance.m3colors.m3error
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                StyledSwitch {
                    enabled: card.hasMain
                    opacity: card.hasMain ? 1 : 0.4
                    checked: card.isOn
                    onToggled: checked => PluginManager.setEnabled(card.pid, checked)
                }
            }

            Loader {
                Layout.fillWidth: true
                active: card.isOn && card.hasSettings
                visible: active
                source: card.settingsUrl
            }
        }
    }
}
