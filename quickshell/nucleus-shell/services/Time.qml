pragma Singleton
import Quickshell
import QtQuick

Singleton {
    id: root

    property alias date: clock.date  // expose raw date/time
    readonly property SystemClock clock: clock

    // The clock only ticks every second while something on screen really shows seconds (analog
    // clock hand, a bar format with seconds). Otherwise it ticks once a minute, which avoids
    // waking up and re-rendering every clock binding 60x more often than needed.
    property int _secondsUsers: 0

    function acquire() {
        root._secondsUsers++;
    }

    function release() {
        root._secondsUsers = Math.max(0, root._secondsUsers - 1);
    }

    SystemClock {
        id: clock
        precision: root._secondsUsers > 0 ? SystemClock.Seconds : SystemClock.Minutes
    }

    // Helper function if you still want formatting ability:
    function format(fmt) {
        return Qt.formatDateTime(clock.date, fmt)
    }
}
