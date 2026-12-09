pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "../modules/functions/ConfigUtils.js" as ConfigUtils

/*
    Knows which plugins are installed (~/.config/nucleus-shell/plugins/<id>/) and which are enabled.

    A plugin folder looks like:
        manifest.json          name / version / author / description   (optional but recommended)
        Main.qml               loaded by PluginHost while the plugin is enabled   (required to run)
        Settings.qml           shown on the Plugins page while the plugin is enabled (optional)
        PluginConfigData.qml   `property var defaults: ({ ... })` merged into config.plugins.<id> (optional)

    Enabled state lives in the config at `plugins.<id>.enabled`. Plugins are never enabled implicitly:
    installing one does not run its code until the user turns it on.
*/

Singleton {
    id: root

    // One row per installed plugin. Rows are updated in place (not rebuilt) so that enabling or
    // installing one plugin doesn't restart the ones that are already running.
    property alias model: pluginModel
    property var installedIds: []   // ["id", ...]   (reassigned on every change -> safe to bind to)
    property var versions: ({})     // { id: "1.2.3" }
    property bool ready: false

    readonly property string pluginsDir: Directories.shellConfig + "/plugins"
    readonly property string script: Directories.scriptsPath + "/plugins/plugins.sh"

    function isInstalled(pid) {
        return root.installedIds.indexOf(pid) !== -1;
    }

    function isEnabled(pid) {
        const plugins = Config.runtime.plugins;
        return !!plugins && !!plugins[pid] && plugins[pid].enabled === true;
    }

    function setEnabled(pid, enabled) {
        if (!root.isInstalled(pid))
            return;
        Config.updateKey(["plugins", pid, "enabled"], enabled === true);
    }

    // Re-scan the plugins directory.
    function refresh() {
        if (listProc.running) {
            root._rescan = true;
            return;
        }
        listProc.running = true;
    }

    property bool _rescan: false
    property var _defaultsDone: ({})

    ListModel {
        id: pluginModel
    }

    function _parse(text) {
        const out = [];
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; ++i) {
            if (lines[i].trim() === "")
                continue;
            const f = lines[i].split("\t");
            if (f.length < 5)
                continue;

            const pid = f[0];
            let manifest = {};
            if (f[1] !== "") {
                try {
                    const parsed = JSON.parse(f[1]);
                    if (parsed && typeof parsed === "object")
                        manifest = parsed;
                } catch (e) {
                    console.warn("PluginManager: bad manifest.json for", pid);
                }
            }

            const dir = root.pluginsDir + "/" + pid;
            out.push({
                pid: pid,
                name: String(manifest.name !== undefined ? manifest.name : pid),
                version: String(manifest.version !== undefined ? manifest.version : ""),
                author: String(manifest.author !== undefined ? manifest.author : ""),
                description: String(manifest.description !== undefined ? manifest.description : ""),
                hasMain: f[2] === "1",
                hasSettings: f[3] === "1",
                hasConfig: f[4].trim() === "1",
                dir: dir,
                mainUrl: ConfigUtils.fileUrl(dir + "/Main.qml"),
                settingsUrl: ConfigUtils.fileUrl(dir + "/Settings.qml")
            });
        }
        return out;
    }

    function _indexOf(pid) {
        for (let i = 0; i < pluginModel.count; ++i) {
            if (pluginModel.get(i).pid === pid)
                return i;
        }
        return -1;
    }

    function _sync(entries) {
        const keep = {};
        for (let i = 0; i < entries.length; ++i)
            keep[entries[i].pid] = true;

        for (let i = pluginModel.count - 1; i >= 0; --i) {
            const pid = pluginModel.get(i).pid;
            if (!keep[pid]) {
                pluginModel.remove(i);
                delete root._defaultsDone[pid];
            }
        }

        const ids = [];
        const versions = {};
        for (let i = 0; i < entries.length; ++i) {
            const e = entries[i];
            ids.push(e.pid);
            versions[e.pid] = e.version;

            const idx = root._indexOf(e.pid);
            if (idx === -1) {
                pluginModel.append(e);
            } else {
                const row = pluginModel.get(idx);
                for (const k in e) {
                    if (row[k] !== e[k])
                        pluginModel.setProperty(idx, k, e[k]);
                }
            }
        }

        if (JSON.stringify(ids) !== JSON.stringify(root.installedIds))
            root.installedIds = ids;
        if (JSON.stringify(versions) !== JSON.stringify(root.versions))
            root.versions = versions;

        root.ready = true;
        root._applyDefaults();
    }

    // Make sure config.plugins.<id> exists and contains the plugin's declared defaults.
    function _applyDefaults() {
        if (!Config.initialized)
            return;

        for (let i = 0; i < pluginModel.count; ++i) {
            const e = pluginModel.get(i);
            if (root._defaultsDone[e.pid])
                continue;
            root._defaultsDone[e.pid] = true;
            root._loadDefaults(e.pid, e.dir, e.hasConfig);
        }
    }

    function _mergeDefaults(pid, defaults) {
        // `enabled` is forced to false here: it is only used when the key is missing, and a plugin
        // must never switch itself on.
        const wanted = Object.assign({}, defaults, { enabled: false });
        const stored = Config.runtime.plugins ? ConfigUtils.clone(Config.runtime.plugins[pid]) : undefined;
        const current = (stored && typeof stored === "object") ? stored : ({});

        if (ConfigUtils.fillDefaults(current, wanted))
            Config.updateKey(["plugins", pid], current);
    }

    function _loadDefaults(pid, dir, hasConfig) {
        if (!hasConfig) {
            root._mergeDefaults(pid, {});
            return;
        }

        const comp = Qt.createComponent(ConfigUtils.fileUrl(dir + "/PluginConfigData.qml"));

        const finish = function () {
            let defaults = {};
            if (comp.status === Component.Ready) {
                const obj = comp.createObject(root);
                if (obj) {
                    try {
                        const d = ConfigUtils.clone(obj.defaults);
                        if (d && typeof d === "object")
                            defaults = d;
                    } catch (e) {
                        console.warn("PluginManager: could not read defaults of", pid, e);
                    }
                    obj.destroy();
                }
            } else {
                console.warn("PluginManager: PluginConfigData.qml of", pid, "failed to load:", comp.errorString());
            }
            root._mergeDefaults(pid, defaults);
            comp.destroy();
        };

        if (comp.status === Component.Loading) {
            comp.statusChanged.connect(function () {
                if (comp.status !== Component.Loading)
                    finish();
            });
        } else {
            finish();
        }
    }

    Process {
        id: listProc
        command: ["bash", root.script, "list"]

        stdout: StdioCollector {
            onStreamFinished: root._sync(root._parse(text))
        }

        onExited: {
            if (root._rescan) {
                root._rescan = false;
                listProc.running = true;
            }
        }
    }

    Connections {
        target: Config
        function onInitializedChanged() {
            root._applyDefaults();
        }
    }

    Component.onCompleted: root.refresh()
}
