import QtQuick
import QtQuick.Layouts

// A settings page that is only built the first time it is shown (and kept afterwards).
//
//   LazyPage { stack: settingsStack; page: 3; sourceComponent: AppearanceConfig {} }
Loader {
    id: lp

    property var stack: null   // the StackLayout this page lives in
    property int page: 0       // its index in that stack

    Layout.fillWidth: true
    Layout.fillHeight: true
    active: false

    Connections {
        target: lp.stack
        function onCurrentIndexChanged() {
            if (lp.stack && lp.stack.currentIndex === lp.page)
                lp.active = true
        }
    }

    Component.onCompleted: {
        if (lp.stack && lp.stack.currentIndex === lp.page)
            lp.active = true
    }
}
