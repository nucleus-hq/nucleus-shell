import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.modules.components
import qs.plugins

ContentMenu {
    title: "Store"
    description: "Install, update and remove plugins."

    // The catalog needs the network, so it is only fetched once this page is actually shown.
    // (pages are created lazily, already visible, so check once on creation too)
    onVisibleChanged: if (visible) PluginStore.ensureLoaded()
    Component.onCompleted: if (visible) PluginStore.ensureLoaded()

    ContentCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: Metrics.spacing(12)

            StyledText {
                Layout.fillWidth: true
                text: PluginStore.loading ? "Loading plugins..." : (PluginStore.model.count + " plugins available")
                font.pixelSize: Metrics.fontSize(14)
            }

            StyledButton {
                icon: "refresh"
                text: "Refresh"
                secondary: true
                enabled: !PluginStore.loading && PluginStore.busyId === ""
                onClicked: PluginStore.refresh()
            }
        }

        StyledText {
            visible: PluginStore.message !== ""
            Layout.fillWidth: true
            text: PluginStore.message
            wrapMode: Text.WordWrap
            font.pixelSize: Metrics.fontSize(13)
            color: PluginStore.messageIsError ? Appearance.m3colors.m3error : Appearance.m3colors.m3primary
        }

        StyledText {
            visible: PluginStore.error !== ""
            Layout.fillWidth: true
            text: PluginStore.error
            wrapMode: Text.WordWrap
            font.pixelSize: Metrics.fontSize(13)
            color: Appearance.m3colors.m3error
        }
    }

    Repeater {
        model: PluginStore.model

        delegate: ContentCard {
            id: card

            required property string pid
            required property string name
            required property string version
            required property string author
            required property string description
            required property string requires

            readonly property bool installed: PluginManager.installedIds.indexOf(card.pid) !== -1
            readonly property string installedVersion: PluginManager.versions[card.pid] ?? ""
            readonly property bool updateAvailable: card.installed && card.version !== "" && card.installedVersion !== card.version
            readonly property bool busy: PluginStore.busyId === card.pid
            readonly property bool anyBusy: PluginStore.busyId !== ""

            RowLayout {
                Layout.fillWidth: true
                spacing: Metrics.spacing(12)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Metrics.spacing(2)

                    StyledText {
                        text: card.name + "  v" + card.version
                        font.pixelSize: Metrics.fontSize(18)
                        font.bold: true
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    StyledText {
                        text: card.author + (card.requires !== "" && card.requires !== "none" ? "  |  Requires Nucleus " + card.requires : "")
                        font.pixelSize: Metrics.fontSize(12)
                        opacity: 0.7
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    StyledText {
                        visible: card.description !== ""
                        text: card.description
                        font.pixelSize: Metrics.fontSize(13)
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    StyledText {
                        visible: card.installed && !card.updateAvailable
                        text: "Installed" + (card.installedVersion !== "" ? " (v" + card.installedVersion + ")" : "")
                        font.pixelSize: Metrics.fontSize(12)
                        color: Appearance.m3colors.m3primary
                    }
                    StyledText {
                        visible: card.updateAvailable
                        text: "Update available: v" + card.installedVersion + " -> v" + card.version
                        font.pixelSize: Metrics.fontSize(12)
                        color: Appearance.m3colors.m3tertiary
                    }
                }

                StyledButton {
                    visible: !card.installed
                    icon: "download"
                    text: card.busy ? "Installing..." : "Install"
                    enabled: !card.anyBusy
                    Layout.preferredWidth: 150
                    onClicked: PluginStore.install(card.pid)
                }

                StyledButton {
                    visible: card.updateAvailable
                    icon: "update"
                    text: card.busy && PluginStore.busyAction === "update" ? "Updating..." : "Update"
                    secondary: true
                    enabled: !card.anyBusy
                    Layout.preferredWidth: 150
                    onClicked: PluginStore.update(card.pid)
                }

                StyledButton {
                    visible: card.installed
                    icon: "delete"
                    text: card.busy && PluginStore.busyAction === "uninstall" ? "Removing..." : "Remove"
                    secondary: true
                    enabled: !card.anyBusy
                    Layout.preferredWidth: 150
                    onClicked: PluginStore.uninstall(card.pid)
                }
            }
        }
    }
}
