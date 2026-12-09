pragma Singleton
import QtQuick
import Quickshell

/*
    List of connected monitors: [{ name, width, height, x, y }]

    Despite the (historic) name this no longer shells out to xrandr. It reads Quickshell.screens,
    which works on any Wayland compositor, needs no XWayland, includes the primary monitor
    and - most importantly - uses the exact same names the bar and wallpaper windows are keyed on.
*/
Singleton {
    id: root

    property var monitors: root._build()

    function _build() {
        const out = [];
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; ++i) {
            const s = screens[i];
            out.push({
                name: s.name,
                width: s.width,
                height: s.height,
                x: s.x,
                y: s.y
            });
        }
        return out;
    }

    function names() {
        return root.monitors.map(m => m.name);
    }

    function getMonitor(name) {
        return root.monitors.find(m => m.name === name) || null;
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.monitors = root._build();
        }
    }
}
