pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

/*
    Remote plugin catalog + install / update / remove (backed by scripts/plugins/plugins.sh).
    Nothing is fetched until the Store page asks for it, so shell startup never touches the network.
*/

Singleton {
    id: root

    property alias model: storeModel   // rows: pid, name, version, author, description, requires
    property bool loading: false
    property bool loadedOnce: false
    property string error: ""

    property string busyId: ""        // plugin currently being installed / updated / removed
    property string busyAction: ""
    property string message: ""       // result of the last action
    property bool messageIsError: false

    readonly property string script: Directories.scriptsPath + "/plugins/plugins.sh"

    function ensureLoaded() {
        if (!root.loadedOnce && !root.loading)
            root.refresh();
    }

    function refresh() {
        if (root.loading)
            return;
        root.error = "";
        root._catalogStreamed = false;
        root._catalogExited = false;
        root._catalogText = "";
        root.loading = true;
        catalogProc.running = true;
    }

    function install(pid)   { root._run("install", pid); }
    function update(pid)    { root._run("update", pid); }
    function uninstall(pid) { root._run("uninstall", pid); }

    // ---- internals ---------------------------------------------------------------------------

    property string _catalogText: ""
    property bool _catalogStreamed: false
    property bool _catalogExited: false
    property int _catalogCode: 0

    property string _actionText: ""
    property bool _actionStreamed: false
    property bool _actionExited: false
    property int _actionCode: 0

    ListModel {
        id: storeModel
    }

    function _validId(pid) {
        return typeof pid === "string" && /^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(pid) && pid.indexOf("..") === -1;
    }

    function _run(action, pid) {
        if (root.busyId !== "" || !root._validId(pid))
            return;

        root.busyId = pid;
        root.busyAction = action;
        root.message = "";
        root.messageIsError = false;
        root._actionText = "";
        root._actionStreamed = false;
        root._actionExited = false;

        // A plugin must never start running just because it was (re)installed.
        if (action !== "update" && Config.runtime.plugins && Config.runtime.plugins[pid])
            Config.updateKey(["plugins", pid, "enabled"], false);

        // Passed as separate arguments (no shell), and validated above.
        actionProc.command = ["bash", root.script, action, pid];
        actionProc.running = true;
    }

    function _finishCatalog() {
        if (!root._catalogStreamed || !root._catalogExited)
            return;

        root.loading = false;

        if (root._catalogCode !== 0) {
            const msg = root._catalogText.trim();
            root.error = msg !== "" ? msg : "Could not load the plugin catalog.";
            return;
        }

        storeModel.clear();
        const lines = root._catalogText.split("\n");
        for (let i = 0; i < lines.length; ++i) {
            if (lines[i].trim() === "")
                continue;
            const f = lines[i].split("\t");
            if (f.length < 6 || f[0] === "")
                continue;
            storeModel.append({
                pid: f[0],
                name: f[1],
                version: f[2],
                author: f[3],
                description: f[4],
                requires: f[5].trim()
            });
        }
        root.loadedOnce = true;
    }

    function _finishAction() {
        if (!root._actionStreamed || !root._actionExited)
            return;

        const pid = root.busyId;
        const text = root._actionText.trim();
        root.messageIsError = root._actionCode !== 0;
        root.message = text !== "" ? text : (root.messageIsError ? "The action failed." : "Done.");

        root.busyId = "";
        root.busyAction = "";
        PluginManager.refresh();
    }

    Process {
        id: catalogProc
        command: ["bash", root.script, "catalog"]

        stdout: StdioCollector {
            onStreamFinished: {
                root._catalogText = text;
                root._catalogStreamed = true;
                root._finishCatalog();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._catalogCode = exitCode;
            root._catalogExited = true;
            root._finishCatalog();
        }
    }

    Process {
        id: actionProc

        stdout: StdioCollector {
            onStreamFinished: {
                root._actionText = text;
                root._actionStreamed = true;
                root._finishAction();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._actionCode = exitCode;
            root._actionExited = true;
            root._finishAction();
        }
    }

    // Safety net: never leave the UI stuck on "busy" if a process dies without reporting back.
    Timer {
        interval: 180000
        running: root.loading || root.busyId !== ""
        repeat: false
        onTriggered: {
            if (root.loading) {
                root.loading = false;
                root.error = "Timed out while loading the plugin catalog.";
            }
            if (root.busyId !== "") {
                root.busyId = "";
                root.busyAction = "";
                root.message = "The action timed out.";
                root.messageIsError = true;
            }
        }
    }
}
