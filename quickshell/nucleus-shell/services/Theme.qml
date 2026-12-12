import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
pragma Singleton

Singleton {
    id: root
    property var map: ({
    })

    function notifyMissingVariant(theme, variant) {
        Quickshell.execDetached(["notify-send", "Nucleus Shell", `Theme '${theme}' does not have a ${variant} variant.`, "--urgency=normal", "--expire-time=5000"]);
    }

    // Re-scan the colorschemes folder (done at startup and whenever the Appearance page opens).
    // There is no background polling: nothing changes this folder while the shell is idle.
    function reload() {
        if (!loadThemes.running)
            loadThemes.running = true
    }

    Process {
        id: loadThemes

        command: ["ls", Directories.shellConfig + "/colorschemes"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const map = {
                };
                text.split("\n").map((t) => {
                    return t.trim();
                }).filter((t) => {
                    return t.endsWith(".json");
                }).forEach((t) => {
                    const name = t.replace(/\.json$/, "");
                    const parts = name.split("-");
                    const variant = parts.pop();
                    const base = parts.join("-");
                    if (!map[base])
                        map[base] = {
                    };

                    map[base][variant] = name;
                });
                // only publish real changes, so bound models aren't rebuilt (and reset) for nothing
                if (JSON.stringify(map) !== JSON.stringify(root.map))
                    root.map = map;
            }
        }

    }

}
