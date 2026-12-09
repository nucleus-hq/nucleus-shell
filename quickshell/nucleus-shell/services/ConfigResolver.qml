pragma Singleton
import QtQuick
import Quickshell
import qs.config
import "../modules/functions/ConfigUtils.js" as ConfigUtils

/*
    Resolves configs for widgets that can be customised per monitor.

    Bar:
      * With `experimental.perMonitorBar` OFF (default) every monitor uses the global `bar` config.
        Any overrides stored in `monitors.<name>.bar` are ignored (but kept on disk).
      * With it ON, a monitor that has `monitors.<name>.bar` gets the global bar config with the
        override merged on top. A partial override is fine: whatever it doesn't set falls back to
        the global value, so consumers can always read e.g. `.modules.statusIcons.enabled`.

    Wallpaper:
      monitors.<name>.wallpaper  ->  appearance.background.path  ->  appearance.background.defaultPath

    bar() / wallpaper() are cheap (cached, recomputed only when the config changes) and are safe
    to call from bindings: they re-evaluate when the underlying config changes.
*/

Singleton {
    id: root

    readonly property bool perMonitorBar: Config.runtime.experimental.perMonitorBar

    // Snapshot of the global bar config as plain data (so it can be merged with overrides).
    // If you add a field to `bar` in Config.qml, add it here too.
    function _globalBar() {
        const b = Config.runtime.bar;
        const m = b.modules;
        return {
            position: b.position,
            enabled: b.enabled,
            merged: b.merged,
            floating: b.floating,
            gothCorners: b.gothCorners,
            radius: b.radius,
            margins: b.margins,
            density: b.density,
            modules: {
                paddingColor: String(m.paddingColor),
                radius: m.radius,
                height: m.height,
                workspaces: {
                    enabled: m.workspaces.enabled,
                    workspaceIndicators: m.workspaces.workspaceIndicators,
                    showAppIcons: m.workspaces.showAppIcons,
                    showJapaneseNumbers: m.workspaces.showJapaneseNumbers
                },
                statusIcons: {
                    enabled: m.statusIcons.enabled,
                    networkStatusEnabled: m.statusIcons.networkStatusEnabled,
                    bluetoothStatusEnabled: m.statusIcons.bluetoothStatusEnabled
                },
                systemUsage: {
                    enabled: m.systemUsage.enabled,
                    cpuStatsEnabled: m.systemUsage.cpuStatsEnabled,
                    memoryStatsEnabled: m.systemUsage.memoryStatsEnabled,
                    tempStatsEnabled: m.systemUsage.tempStatsEnabled
                }
            }
        };
    }

    // { "": globalBar, "<monitor>": mergedBar, ... }
    readonly property var _bars: {
        const global = root._globalBar();
        const out = { "": global };

        if (root.perMonitorBar) {
            const monitors = Config.runtime.monitors;
            if (monitors && typeof monitors === "object") {
                for (const name in monitors) {
                    const override = monitors[name] ? monitors[name].bar : undefined;
                    if (override && typeof override === "object")
                        out[name] = ConfigUtils.deepMerge(global, override);
                }
            }
        }
        return out;
    }

    // Fully resolved bar config for a monitor. Never returns undefined.
    function bar(displayName) {
        const bars = root._bars;
        return (displayName && bars[displayName]) ? bars[displayName] : bars[""];
    }

    // True if this monitor currently has its own bar config in effect.
    function hasBarOverride(displayName) {
        return !!displayName && root._bars[displayName] !== undefined;
    }

    // True if at least one monitor wants a bar (used to decide whether to load the bar module at all).
    readonly property bool anyBarEnabled: {
        const bars = root._bars;
        for (const k in bars) {
            if (bars[k].enabled)
                return true;
        }
        return false;
    }

    // Config key prefix the bar settings page should edit for a monitor.
    function barKey(displayName) {
        if (root.perMonitorBar && displayName) {
            const o = Config.runtime.monitors ? Config.runtime.monitors[displayName] : undefined;
            if (o && o.bar)
                return "monitors." + displayName + ".bar";
        }
        return "bar";
    }

    // ---- wallpaper ---------------------------------------------------------------------------

    readonly property string defaultWallpaper: ConfigUtils.fileUrl(String(Config.runtime.appearance.background.defaultPath))

    readonly property string globalWallpaper: {
        const p = Config.runtime.appearance.background.path;
        return (typeof p === "string" && p !== "") ? ConfigUtils.fileUrl(p) : root.defaultWallpaper;
    }

    readonly property var _wallpapers: {
        const out = {};
        const monitors = Config.runtime.monitors;
        if (monitors && typeof monitors === "object") {
            for (const name in monitors) {
                const w = monitors[name] ? monitors[name].wallpaper : undefined;
                if (typeof w === "string" && w !== "")
                    out[name] = ConfigUtils.fileUrl(w);
            }
        }
        return out;
    }

    // Wallpaper url (string, always percent-encoded) for a monitor.
    function wallpaper(displayName) {
        const w = displayName ? root._wallpapers[displayName] : undefined;
        return w !== undefined ? w : root.globalWallpaper;
    }

    function hasWallpaperOverride(displayName) {
        return !!displayName && root._wallpapers[displayName] !== undefined;
    }

    // Name of a monitor to use when a caller has no specific one (first screen).
    function fallbackMonitor() {
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "";
    }
}
