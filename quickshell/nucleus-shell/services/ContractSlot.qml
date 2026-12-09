import QtQuick

/*
    One replaceable shell module (bar, launcher, ...).

    shell.qml loads `source` while `active` is true. A plugin can swap the implementation:

        Contracts.bar.override(Qt.resolvedUrl("MyBar.qml"))   // use my bar instead
        Contracts.bar.disable()                               // don't load a bar at all
        Contracts.bar.reset()                                 // back to the built-in one
*/
QtObject {
    id: slot

    property url defaultSource
    property url overrideSource
    property bool overridden: false
    property bool disabled: false

    readonly property url source: overridden ? overrideSource : defaultSource
    readonly property bool active: !disabled

    function override(newSource) {
        if (newSource === undefined || newSource === null || String(newSource) === "") {
            console.warn("Contracts: override() called without a source, ignoring");
            return;
        }
        overrideSource = newSource;
        overridden = true;
    }

    function disable() {
        disabled = true;
    }

    function enable() {
        disabled = false;
    }

    // Restore the built-in module and re-enable the slot.
    function reset() {
        overridden = false;
        disabled = false;
    }
}
