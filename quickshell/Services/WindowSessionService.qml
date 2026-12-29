pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services

// Hands the "reopen windows after login" settings to the compositor, which does the work.
Singleton {
    id: root

    readonly property var backend: CompositorService.backend
    readonly property bool available: backend.supportsSessionRestore
    readonly property var options: [SettingsData.sessionRestoreEnabled, SettingsData.sessionRestoreWaitForShell, SettingsData.sessionRestoreDelay]

    onAvailableChanged: settle.restart()
    onOptionsChanged: settle.restart()
    Component.onCompleted: settle.restart()

    Timer {
        id: settle
        interval: 500
        onTriggered: root.backend.applySessionRestore(...root.options)
    }
}
