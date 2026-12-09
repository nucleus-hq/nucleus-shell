import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import QtQuick.Controls
import Quickshell.Widgets
import qs.config
import qs.modules.components
import qs.services

ContentMenu {
    id: page
    title: "Bar"
    description: "Adjust the bar's look."

    // ---- which monitor / which config key are we editing? --------------------------------------
    property string selectedMonitor: ""
    readonly property var monitorNames: Xrandr.monitors.map(m => m.name)
    readonly property string monitor: (selectedMonitor !== "" && monitorNames.indexOf(selectedMonitor) !== -1)
        ? selectedMonitor
        : (monitorNames.length > 0 ? monitorNames[0] : "")
    readonly property bool perMonitorEnabled: Config.runtime.experimental.perMonitorBar
    readonly property bool hasOverride: ConfigResolver.hasBarOverride(page.monitor)
    // "bar" (global) or "monitors.<name>.bar" (only when the experimental feature is on and this monitor has an override)
    readonly property string barKey: ConfigResolver.barKey(page.monitor)
    // Effective values for the monitor being edited (override merged over global)
    readonly property var cfg: ConfigResolver.bar(page.monitor)

    ContentCard {
        id: monitorSelectorCard

        RowLayout {
            Layout.fillWidth: true
            spacing: Metrics.spacing(12)

            StyledText {
                text: "Per-Monitor Bars"
                font.pixelSize: Metrics.fontSize(20)
                font.bold: true
            }

            Rectangle {
                implicitWidth: expLabel.implicitWidth + 16
                implicitHeight: expLabel.implicitHeight + 6
                radius: height / 2
                color: Appearance.m3colors.m3errorContainer

                StyledText {
                    id: expLabel
                    anchors.centerIn: parent
                    text: "EXPERIMENTAL"
                    font.pixelSize: Metrics.fontSize(11)
                    font.bold: true
                    color: Appearance.m3colors.m3onErrorContainer
                }
            }
        }

        InfoCard {
            Layout.fillWidth: true
            icon: "science"
            title: "Experimental feature"
            description: "Giving each monitor its own bar is still being worked on and may be buggy: bars can flicker, "
                + "popouts can be misplaced and some settings may not apply. Leave this off if you want the "
                + "stable behaviour (one bar config for every monitor)."
        }

        StyledSwitchOption {
            Layout.fillWidth: true
            title: "Enable per-monitor bars"
            description: "Allow a monitor to override the global bar settings. Turning this off keeps your overrides but ignores them."
            prefField: "experimental.perMonitorBar"
        }

        StyledText {
            visible: page.perMonitorEnabled
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: page.hasOverride
                ? ("Editing the bar of " + page.monitor + " (it has its own configuration).")
                : ("Editing the global bar. " + page.monitor + " currently uses it.")
        }

        RowLayout {
            visible: page.perMonitorEnabled
            Layout.fillWidth: true
            spacing: Metrics.spacing(12)

            StyledDropDown {
                id: monitorSelector
                Layout.preferredWidth: 220
                label: "Monitor"
                model: page.monitorNames
                currentIndex: Math.max(0, page.monitorNames.indexOf(page.monitor))
                onSelectedIndexChanged: index => page.selectedMonitor = page.monitorNames[index]
            }

            Item { Layout.fillWidth: true }

            StyledButton {
                icon: "add"
                text: "Override Bar (" + page.monitor + ")"
                Layout.preferredWidth: 280
                enabled: page.monitor !== "" && !page.hasOverride
                onClicked: {
                    // Start from a full copy of the global bar so every setting has a value.
                    Config.updateKey(["monitors", page.monitor, "bar"], ConfigResolver.bar(""))
                }
            }

            StyledButton {
                icon: "delete"
                text: "Use Global Bar (" + page.monitor + ")"
                secondary: true
                Layout.preferredWidth: 280
                enabled: page.hasOverride
                onClicked: Config.updateKey(["monitors", page.monitor, "bar"], undefined)
            }
        }
    }

    ContentCard {
        StyledText { 
            text: "Bar"
            font.pixelSize: Metrics.fontSize(20)
            font.bold: true
        }

        ColumnLayout {
            StyledText { 
                text: "Position"
                font.pixelSize: Metrics.fontSize(16)
            }
            
            RowLayout {
                spacing: Metrics.spacing(8)
                Repeater {
                    model: ["Top", "Bottom", "Left", "Right"]
                    delegate: StyledButton {
                        property string pos: modelData.toLowerCase()
                        text: modelData
                        Layout.fillWidth: true
                        checked: page.cfg.position === pos
                        topLeftRadius: Metrics.radius("normal")
                        topRightRadius: Metrics.radius("normal")
                        bottomLeftRadius: Metrics.radius("normal")
                        bottomRightRadius: Metrics.radius("normal")
                        onClicked: Config.updateKey(page.barKey + ".position", pos)
                    }
                }
            }
        }

        StyledSwitchOption { 
            title: "Enabled"
            description: "Toggle the bar visibility on/off"
            prefField: page.barKey + ".enabled" 
        }
        StyledSwitchOption { 
            title: "Floating Bar"
            description: "Make the bar float above other windows instead of being part of the desktop"
            prefField: page.barKey + ".floating" 
        }
        StyledSwitchOption { 
            title: "Goth Corners"
            description: "Apply gothic-style corner cutouts to the bar"
            prefField: page.barKey + ".gothCorners" 
        }
        StyledSwitchOption { 
            title: "Merged Layout"
            description: "Merge all modules into a single continuous layout"
            prefField: page.barKey + ".merged" 
        }
    }

    ContentCard {
        StyledText { 
            text: "Bar Rounding & Size"
            font.pixelSize: Metrics.fontSize(20)
            font.bold: true
        }

        NumberStepper { 
            label: "Bar Density"
            prefField: page.barKey + ".density"
            description: "Modify the bar's density"
            minimum: 40
            maximum: 128
        }
        NumberStepper { 
            label: "Bar Radius"
            prefField: page.barKey + ".radius"
            description: "Modify the bar's radius"
            minimum: 10
            maximum: 128
        }
        NumberStepper { 
            label: "Module Container Radius"
            prefField: page.barKey + ".modules.radius"
            description: "Modify the bar's module.radius"
            minimum: 10
            maximum: 128
        }
        NumberStepper { 
            label: "Module Height"
            prefField: page.barKey + ".modules.height"
            description: "Modify the bar's module.height"
            minimum: 10
            maximum: 128
        }
        NumberStepper { 
            label: "Workspace Indicators"
            prefField: page.barKey + ".modules.workspaces.workspaceIndicators"
            description: "Adjust how many workspace indicators to show."
            minimum: 1
            maximum: 10
        }
    }

    ContentCard {
        StyledText { 
            text: "Bar Modules"
            font.pixelSize: Metrics.fontSize(20)
            font.bold: true
        }

        StyledText { 
            text: "Workspaces"
            font.pixelSize: Metrics.fontSize(18)
            font.bold: true
        }
        StyledSwitchOption { 
            title: "Enabled"
            description: "Show workspace indicator module"
            prefField: page.barKey + ".modules.workspaces.enabled" 
        }
        StyledSwitchOption { 
            title: "Show App Icons"
            description: "Display application icons in workspace indicators"
            prefField: page.barKey + ".modules.workspaces.showAppIcons"
            enabled: !page.cfg.modules.workspaces.showJapaneseNumbers && Compositor.require("hyprland")
            opacity: !page.cfg.modules.workspaces.showJapaneseNumbers && Compositor.require("hyprland") ? 1 : 0.8
        }
        StyledSwitchOption { 
            title: "Show Japanese Numbers"
            description: "Use Japanese-style numbers instead of standard numerals"
            prefField: page.barKey + ".modules.workspaces.showJapaneseNumbers"
            enabled: !page.cfg.modules.workspaces.showAppIcons
            opacity: !page.cfg.modules.workspaces.showAppIcons ? 1 : 0.8
        }

        StyledText { 
            text: "Status Icons"
            font.pixelSize: Metrics.fontSize(18)
            font.bold: true
        }
        StyledSwitchOption { 
            title: "Enabled"
            description: "Show status icons module (wifi, bluetooth)"
            prefField: page.barKey + ".modules.statusIcons.enabled" 
        }
        StyledSwitchOption { 
            title: "Show Wifi Status"
            description: "Display wifi connection status and signal strength"
            prefField: page.barKey + ".modules.statusIcons.networkStatusEnabled" 
        }
        StyledSwitchOption { 
            title: "Show Bluetooth Status"
            description: "Display bluetooth connection status"
            prefField: page.barKey + ".modules.statusIcons.bluetoothStatusEnabled" 
        }

        StyledText { 
            text: "System Stats"
            font.pixelSize: Metrics.fontSize(18)
            font.bold: true
        }
        StyledSwitchOption { 
            title: "Enabled"
            description: "Show system resource monitoring module"
            prefField: page.barKey + ".modules.systemUsage.enabled" 
        }
        StyledSwitchOption { 
            title: "Show Cpu Usage Stats"
            description: "Display CPU usage percentage and load"
            prefField: page.barKey + ".modules.systemUsage.cpuStatsEnabled" 
        }
        StyledSwitchOption { 
            title: "Show Memory Usage Stats"
            description: "Display RAM usage and available memory"
            prefField: page.barKey + ".modules.systemUsage.memoryStatsEnabled" 
        }
        StyledSwitchOption { 
            title: "Show Cpu Temperature Stats"
            description: "Display CPU temperature readings"
            prefField: page.barKey + ".modules.systemUsage.tempStatsEnabled" 
        }
    }
}
