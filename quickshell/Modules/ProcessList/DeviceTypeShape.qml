import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Backdrop of a device icon: the type's Material shape, or the icon tile other design styles use.
Item {
    id: root

    property string type: ""
    property real strength: 1

    DMaterialShape {
        anchors.fill: parent
        visible: SystemMonitorStyle.material
        shape: ProcessListMetrics.typeShapes[root.type] ?? "circle"
        color: Theme.withAlpha(Theme.primaryContainer, root.strength)
    }

    Rectangle {
        anchors.fill: parent
        visible: !SystemMonitorStyle.material
        opacity: root.strength
        radius: SystemMonitorStyle.paper ? 0 : 8
        color: SystemMonitorStyle.controlFill
        border.width: SystemMonitorStyle.tahoe || SystemMonitorStyle.paper ? 1 : 0
        border.color: SystemMonitorStyle.borderColor
    }
}
