pragma Singleton
import QtQuick

/*
    Registry of replaceable shell modules. See ContractSlot.qml for the API of each slot.
    Add a new module by adding a slot here and a LazyLoader for it in shell.qml.
*/
QtObject {
    id: root

    readonly property ContractSlot powerMenu:     ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/powermenu/Powermenu.qml") }
    readonly property ContractSlot bar:           ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/bar/Bar.qml") }
    readonly property ContractSlot launcher:      ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/launcher/Launcher.qml") }
    readonly property ContractSlot lockScreen:    ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/lockscreen/LockScreen.qml") }
    readonly property ContractSlot background:    ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/background/Background.qml") }
    readonly property ContractSlot notifications: ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/notifications/Notifications.qml") }
    readonly property ContractSlot overlays:      ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/overlays/Overlays.qml") }
    readonly property ContractSlot sidebarRight:  ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/sidebarRight/SidebarRight.qml") }
    readonly property ContractSlot sidebarLeft:   ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/sidebarLeft/SidebarLeft.qml") }
    readonly property ContractSlot dock:          ContractSlot { defaultSource: Qt.resolvedUrl("../modules/interface/dock/Dock.qml") }

    // Put every module back to its built-in implementation.
    function resetAll() {
        const slots = [powerMenu, bar, launcher, lockScreen, background, notifications,
                       overlays, sidebarRight, sidebarLeft, dock];
        for (let i = 0; i < slots.length; ++i)
            slots[i].reset();
    }
}
