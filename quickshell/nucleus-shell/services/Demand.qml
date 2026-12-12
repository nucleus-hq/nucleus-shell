import QtQuick

/*
    Declares "I need live data from <target> while `active` is true".

        Demand { target: SystemDetails; active: Globals.visiblility.sidebarLeft }

    `target` must offer acquire() and release() (reference counted), so several users can share one
    service and it can stop polling when nobody needs it. A Demand releases automatically when it is
    destroyed, so a closed window can never leave a service polling forever.
*/
QtObject {
    id: root

    property var target: null
    property bool active: false

    property bool _held: false
    property var _heldTarget: null

    function _sync() {
        const want = root.active && root.target !== null && root.target !== undefined;

        // target swapped while held -> give the old one back first
        if (root._held && root._heldTarget !== root.target) {
            root._heldTarget.release();
            root._held = false;
            root._heldTarget = null;
        }

        if (want === root._held)
            return;

        if (want) {
            root._heldTarget = root.target;
            root._held = true;
            root.target.acquire();
        } else {
            root._held = false;
            const t = root._heldTarget;
            root._heldTarget = null;
            t.release();
        }
    }

    onActiveChanged: root._sync()
    onTargetChanged: root._sync()
    Component.onCompleted: root._sync()
    Component.onDestruction: {
        if (root._held && root._heldTarget)
            root._heldTarget.release();
    }
}
