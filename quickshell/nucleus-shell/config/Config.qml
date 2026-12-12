pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import "../modules/functions/ConfigUtils.js" as ConfigUtils

Singleton {
    id: root
    property string filePath: Directories.shellConfigPath
    property alias runtime: configOptionsJsonAdapter
    property bool initialized: false
    property int readWriteDelay: 50
    property bool blockWrites: false

    // Top level keys that hold plain JS data (not typed JsonObjects). Qt only emits change
    // signals for these when the whole value is reassigned, so updateKey() copies + reassigns them.
    readonly property var dynamicRoots: ["plugins", "monitors", "dockPinnedApps"]

    // Set whenever we write the file ourselves, so the file watcher doesn't reload our own write
    // over a change that landed in between (which silently dropped updates).
    property double _ignoreReloadUntil: 0

    /*
        Update a config value.
          nestedKey: "bar.position" or ["monitors", "DP-1", "wallpaper"] (array form is needed when a
                     key may itself contain a dot).
          value:     new value. `undefined` removes the key (only meaningful for plugins / monitors).
    */
    function updateKey(nestedKey, value) {
        const keys = ConfigUtils.splitPath(nestedKey);
        const adapter = root.runtime;

        if (keys.length === 0 || !adapter) {
            console.warn("Config.updateKey: invalid key or adapter not available:", nestedKey);
            return;
        }

        const top = keys[0];

        if (root.dynamicRoots.indexOf(top) !== -1) {
            if (keys.length === 1) {
                const whole = ConfigUtils.clone(value);
                adapter[top] = whole !== undefined ? whole : (top === "dockPinnedApps" ? [] : ({}));
            } else {
                const next = ConfigUtils.clone(adapter[top]);
                const copy = (next !== undefined && next !== null && typeof next === "object") ? next : ({});
                const rest = keys.slice(1);
                const incoming = ConfigUtils.clone(value);
                ConfigUtils.setPath(copy, rest, ConfigUtils.coerceLike(ConfigUtils.getPath(copy, rest), incoming));
                adapter[top] = copy;
            }
        } else {
            let obj = adapter;
            for (let i = 0; i < keys.length - 1; ++i) {
                obj = obj[keys[i]];
                if (obj === undefined || obj === null || typeof obj !== "object") {
                    console.warn("Config.updateKey: unknown config path:", keys.join("."));
                    return;
                }
            }
            const last = keys[keys.length - 1];
            try {
                obj[last] = ConfigUtils.coerceLike(obj[last], value);
            } catch (e) {
                console.warn("Config.updateKey: failed to set", keys.join("."), e);
                return;
            }
        }

        configFileView.adapterUpdated();
    }

    Timer {
        id: fileReloadTimer
        interval: root.readWriteDelay
        repeat: false
        onTriggered: configFileView.reload()
    }
    Timer {
        id: fileWriteTimer
        interval: root.readWriteDelay
        repeat: false
        onTriggered: {
            root._ignoreReloadUntil = Date.now() + 400;
            configFileView.writeAdapter();
        }
    }

    // First run: the config dir may not exist yet, so create it before writing the defaults.
    Process {
        id: ensureConfigDir
        command: ["mkdir", "-p", Directories.shellConfig + "/config"]
        onExited: {
            root._ignoreReloadUntil = Date.now() + 400;
            configFileView.writeAdapter();
        }
    }

    FileView {
        id: configFileView
        path: root.filePath
        watchChanges: true
        blockWrites: root.blockWrites
        onFileChanged: {
            if (Date.now() < root._ignoreReloadUntil)
                return;
            fileReloadTimer.restart();
        }
        onAdapterUpdated: fileWriteTimer.restart()
        onLoaded: {
            root.initialized = true;
        }
        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound) {
                // Defaults are already in the adapter, so the shell can start right away.
                root.initialized = true;
                ensureConfigDir.running = true;
            } else {
                console.warn("Config: failed to read", root.filePath, error);
            }
        }

        JsonAdapter {
            id: configOptionsJsonAdapter

            property var plugins: ({}) // plugin id -> { enabled, ...plugin settings }
            property var monitors: ({}) // monitor name -> { wallpaper?, bar? }  (bar only used when experimental.perMonitorBar is on)
            property var dockPinnedApps: [] // persisted list of pinned app IDs for the dock

            property JsonObject hacks: JsonObject {
                property bool luafied_hyprland: false
            }

            // Features that are still being worked on. Off by default.
            property JsonObject experimental: JsonObject {
                property bool perMonitorBar: false // allow a different bar config per monitor
            }

            property JsonObject appearance: JsonObject {
                property string theme: "dark"
                property bool tintIcons: false
                property JsonObject animations: JsonObject {
                    property bool enabled: true
                    property bool spinMediaArt: true // album art in the bar spins while playing (redraws the bar every frame)
                    property double durationScale: 1
                }
                property JsonObject transparency: JsonObject {
                    property bool enabled: false
                    property double alpha: 0.2
                }
                property JsonObject rounding: JsonObject {
                    property double factor: 1
                }
                property JsonObject font: JsonObject {
                    property double scale: 1
                    property JsonObject families: JsonObject {
                        property string main: "JetBrains Mono"
                        property string title: "Gabarito"
                        property string materialIcons: "Material Symbols Rounded"
                        property string nerdFonts: "JetBrains Mono NF"
                        property string monospace: "JetBrains Mono NF"
                        property string reading: "Readex Pro"
                        property string expressive: "Space Grotesk"
                    }
                }
                property JsonObject colors: JsonObject {
                    property string scheme: "catppuccin-lavender"
                    property string matugenScheme: "scheme-neutral"
                    property bool autogenerated: true
                    property bool runMatugenUserWide: false
                }
                property JsonObject background: JsonObject {
                    property bool enabled: true
                    property url defaultPath: Directories.defaultsPath + "/default.jpg"
                    property string path: "" // global wallpaper (file:// url). Empty -> defaultPath. A per-monitor wallpaper wins over this.
                    property JsonObject parallax: JsonObject {
                        property bool enabled: true
                        property bool enableSidebarLeft: true
                        property bool enableSidebarRight: true
                        property real zoom: 1.10
                    }
                    property JsonObject clock: JsonObject {
                        property bool enabled: true
                        property bool isAnalog: true
                        property bool rotatePolygonBg: false
                        property int rotationDuration: 18 // lower the faster
                        property int edgeSpacing: 50
                        property int shape: 1
                        property int xPos: 0
                        property int yPos: 0
                        property bool animateHands: false
                        property bool secondHand: true // the second hand forces a redraw every second; turn off to save power
                    }
                    property JsonObject slideshow: JsonObject {
                        property bool enabled: false
                        property bool includeSubfolders: true
                        property int interval: 5
                        property string folder: ""
                    }
                }
            }

            property JsonObject misc: JsonObject {
                property url pfp: Quickshell.env("HOME") + "/.face.icon"
                property bool useMergedSidebarLayout: false // use merged sidebar layout when bar is merged
                property JsonObject intelligence: JsonObject {
                    property bool enabled: true
                    property string apiKey: ""
                }
                property bool enableScreenBorders: true
            }

            property JsonObject notifications: JsonObject {
                property bool enabled: true
                property bool doNotDisturb: false
                property string position: "center"
            }
            property JsonObject shell: JsonObject {
                property string version: "1.0.1"
                property string releaseChannel: "stable"
                property string qsVersion: "0.0.0"
            }
            property JsonObject overlays: JsonObject {
                property bool enabled: true
                property bool volumeOverlayEnabled: true
                property bool brightnessOverlayEnabled: true
                property string volumeOverlayPosition: "top"
                property string brightnessOverlayPosition: "top"
            }
            property JsonObject launcher: JsonObject {
                property bool fuzzySearchEnabled: true
                property string webSearchEngine: "google"
                property string layout: "grid"
            }
            property JsonObject dock: JsonObject {
                property bool enabled: true
                property string position: "bottom"
                property string theme: "default"
                property bool pinnedOnStartup: true
                property bool keepHidden: false
                property bool hoverToReveal: false
                property bool availableOnFullscreen: false
                property int height: 44
                property int iconSize: 32
                property int spacing: 6
                property int margin: 6
                property int hoverRegionHeight: 4
                property bool showOverviewButton: false
            }

            property JsonObject bar: JsonObject {
                property string position: "top"
                property bool enabled: true
                property bool merged: false
                property bool floating: false
                property bool gothCorners: true
                property int radius: Appearance.rounding.large
                property int margins: Appearance.margin.normal
                property int density: 50
                property JsonObject modules: JsonObject {
                    property color paddingColor: Appearance.m3colors.m3surfaceContainer
                    property int radius: Appearance.rounding.normal
                    property int height: 34
                    property JsonObject workspaces: JsonObject {
                        property bool enabled: true
                        property int workspaceIndicators: 8
                        property bool showAppIcons: true
                        property bool showJapaneseNumbers: false
                    }
                    property JsonObject statusIcons: JsonObject {
                        property bool enabled: true
                        property bool networkStatusEnabled: true
                        property bool bluetoothStatusEnabled: true
                    }
                    property JsonObject systemUsage: JsonObject {
                        property bool enabled: true
                        property bool cpuStatsEnabled: true
                        property bool memoryStatsEnabled: true
                        property bool tempStatsEnabled: true
                    }
                }
            }
        }
    }
}
