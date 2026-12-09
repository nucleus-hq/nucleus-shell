import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.modules.components

Scope {
    id: root

    Variants {
        model: Quickshell.screens

        PanelWindow {
            // some exclusiveSpacing so it won't look like its sticking into the window when floating

            id: bar

            required property var modelData
            property string displayName: modelData.name
            // Fully resolved config for THIS monitor (global bar + per-monitor override if enabled)
            readonly property var cfg: ConfigResolver.bar(displayName)
            property int rd: cfg.radius * Config.runtime.appearance.rounding.factor // So it won't be modified when factor is 0
            property int margin: cfg.margins
            property bool floating: cfg.floating
            property bool merged: cfg.merged
            property string pos: cfg.position
            property bool vertical: pos === "left" || pos === "right"
            // Simple position properties
            property bool attachedTop: pos === "top"
            property bool attachedBottom: pos === "bottom"
            property bool attachedLeft: pos === "left"
            property bool attachedRight: pos === "right"

            screen: modelData // Show bar on all screens
            visible: cfg.enabled && Config.initialized
            WlrLayershell.namespace: "nucleus:bar"
            exclusiveZone: cfg.floating ? cfg.density + Metrics.margin("tiny") : cfg.density
            implicitHeight: cfg.density // density === height. (horizontal orientation)
            implicitWidth: cfg.density // density === width. (vertical orientation)
            color: "transparent" // Keep panel window's color transparent, so that it can be modified by background rect

            // This is probably a little weird way to set anchors but I think it's the best way. (and it works)
            anchors {
                top: cfg.position === "top" || cfg.position === "left" || cfg.position === "right"
                bottom: cfg.position === "bottom" || cfg.position === "left" || cfg.position === "right"
                left: cfg.position === "left" || cfg.position === "top" || cfg.position === "bottom"
                right: cfg.position === "right" || cfg.position === "top" || cfg.position === "bottom"
            }

            margins {
                top: {
                    if (floating)
                        return margin;

                    if (merged && vertical)
                        return margin;

                    return 0;
                }
                bottom: {
                    if (floating)
                        return margin;

                    if (merged && vertical)
                        return margin;

                    return 0;
                }
                left: {
                    if (floating)
                        return margin;

                    if (merged && !vertical)
                        return margin;

                    return 0;
                }
                right: {
                    if (floating)
                        return margin;

                    if (merged && !vertical)
                        return margin;

                    return 0;
                }
            }

            // Hugging Corners also work as screen borders.
            HuggingCorners {
                screen: bar.screen // without this the corner windows land on the default screen
                opacity: bar.cfg.gothCorners && !bar.cfg.floating && bar.cfg.enabled && !bar.cfg.merged ? 1 : 0
            }

            GothCorners {
                screen: bar.screen
                opacity: bar.cfg.gothCorners && !bar.cfg.floating && bar.cfg.enabled && !bar.cfg.merged ? 1 : 0
            }

            StyledRect {
                id: background
                color: Appearance.m3colors.m3background
                anchors.fill: parent
                topLeftRadius: {
                    if (floating)
                        return rd;

                    if (!merged)
                        return 0;

                    return attachedBottom || attachedRight ? rd : 0;
                }
                topRightRadius: {
                    if (floating)
                        return rd;

                    if (!merged)
                        return 0;

                    return attachedBottom || attachedLeft ? rd : 0;
                }
                bottomLeftRadius: {
                    if (floating)
                        return rd;

                    if (!merged)
                        return 0;

                    return attachedTop || attachedRight ? rd : 0;
                }
                bottomRightRadius: {
                    if (floating)
                        return rd;

                    if (!merged)
                        return 0;

                    return attachedTop || attachedLeft ? rd : 0;
                }

                BarContent {
                    anchors.fill: parent
                }

                Behavior on bottomLeftRadius {
                    enabled: Config.runtime.appearance.animations.enabled
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }

                Behavior on topLeftRadius {
                    enabled: Config.runtime.appearance.animations.enabled
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }

                Behavior on bottomRightRadius {
                    enabled: Config.runtime.appearance.animations.enabled
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }

                Behavior on topRightRadius {
                    enabled: Config.runtime.appearance.animations.enabled
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }

            }

        }

    }

}
