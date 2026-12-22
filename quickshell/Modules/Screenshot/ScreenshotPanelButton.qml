import QtQuick
import qs.DCommon.Design
import qs.Common
import qs.DCommon.Widgets as DCommon

// Tombol ikon bulat untuk panel screenshot. Warna sengaja netral (bukan
// palet DMS) supaya panel terlihat seperti GNOME Shell, bukan popout tema.
Item {
    id: root

    property string icon: "photo_camera"
    property bool active: false
    // Gaya segmented control GNOME: tombol yang sedang jadi mode aktif
    // digambar sebagai pill putih dengan ikon gelap.
    property bool pill: false
    property bool highlighted: false
    property color iconColor: Theme.surfaceText
    signal clicked()

    implicitWidth: pill ? 48 : 40
    implicitHeight: 40

    Rectangle {
        anchors.fill: parent
        radius: DesignSystem.material ? (root.pill ? 12 : width / 2) : DesignSystem.controlRadiusFor(height, !root.pill)
        color: root.highlighted ? Theme.primary
            : root.active ? Theme.withAlpha(Theme.primary, 0.22)
            : mouse.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.08)
            : "transparent"
        Behavior on color {
            ColorAnimation { duration: 110 }
        }
    }

    DCommon.DIcon {
        anchors.centerIn: parent
        name: root.icon
        size: 20
        color: root.highlighted ? Theme.onPrimary : root.iconColor
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
