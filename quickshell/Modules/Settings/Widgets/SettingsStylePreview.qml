import QtQuick
import QtQuick.Templates as T
import qs.Common
import qs.DCommon.Widgets

// Selectable miniature window mockup for Adwaita, Material, Tahoe, or Paper (inspired by package-installer StylePreview).
T.AbstractButton {
    id: preview

    property string styleId: "material"
    property string description: ""
    property bool current: false

    readonly property bool isAdwaita: styleId === "adwaita"
    readonly property bool isMaterial: styleId === "material"
    readonly property bool isTahoe: styleId === "tahoe"
    readonly property bool isPaper: styleId === "paper"

    readonly property color miniSurface: isPaper ? (Theme.isLightMode ? "#F3ECDC" : "#232830") : (isAdwaita ? Theme.surfaceContainerLow : Theme.surface)
    readonly property color miniSidebar: isPaper ? (Theme.isLightMode ? "#EAE0CC" : "#1D2229") : (isTahoe ? Theme.withAlpha(Theme.surfaceText, Theme.isLightMode ? 0.05 : 0.09) : Theme.surfaceContainerHigh)
    readonly property color miniCard: isPaper ? (Theme.isLightMode ? "#FAF5E8" : "#2A3039") : Theme.withAlpha(Theme.surfaceText, Theme.isLightMode ? 0.06 : 0.09)
    readonly property color miniFill: isPaper ? (Theme.isLightMode ? Qt.rgba(0.35, 0.28, 0.18, 0.12) : Qt.rgba(0.92, 0.89, 0.82, 0.14)) : Theme.withAlpha(Theme.surfaceText, 0.11)
    readonly property color miniFillStrong: isPaper ? (Theme.isLightMode ? Qt.rgba(0.35, 0.28, 0.18, 0.22) : Qt.rgba(0.92, 0.89, 0.82, 0.24)) : Theme.withAlpha(Theme.surfaceText, 0.22)
    readonly property color miniLine: isPaper ? (Theme.isLightMode ? Qt.rgba(0.35, 0.28, 0.18, 0.26) : Qt.rgba(0.88, 0.84, 0.74, 0.22)) : Theme.withAlpha(Theme.surfaceText, 0.12)

    implicitWidth: 164
    implicitHeight: 132
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.RadioButton
    Accessible.checked: current
    Accessible.name: text
    Accessible.description: description

    contentItem: Item {
        // Offset drop shadow for Paper miniature
        Rectangle {
            visible: preview.isPaper
            x: 6
            y: 6
            width: win.width
            height: win.height
            radius: 3
            color: Theme.isLightMode ? Qt.rgba(0.18, 0.14, 0.09, 0.16) : Qt.rgba(0, 0, 0, 0.35)
        }

        Rectangle {
            id: win
            x: 4
            y: 4
            width: parent.width - 8
            height: 88
            radius: preview.isTahoe ? 14 : (preview.isMaterial ? 12 : (preview.isAdwaita ? 9 : 3))
            color: preview.miniSurface
            border.width: 1
            border.color: preview.miniLine

            // Sidebar mockup
            Rectangle {
                x: preview.isTahoe ? 5 : 1
                y: preview.isTahoe ? 5 : 1
                width: preview.isMaterial ? 48 : 44
                height: parent.height - y * 2
                topLeftRadius: preview.isTahoe ? 10 : (preview.isMaterial ? 11 : (preview.isAdwaita ? 8 : 2))
                bottomLeftRadius: topLeftRadius
                topRightRadius: preview.isTahoe ? 10 : 0
                bottomRightRadius: topRightRadius
                color: preview.miniSidebar
                border.width: preview.isTahoe ? 1 : 0
                border.color: preview.miniLine

                // Material/Adwaita/Paper right divider
                Rectangle {
                    visible: !preview.isTahoe && !preview.isMaterial
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: preview.miniLine
                }

                // Nav items
                Repeater {
                    model: 3
                    Item {
                        required property int index
                        x: preview.isMaterial ? 6 : 7
                        y: (preview.isTahoe ? 22 : 20) + index * 14
                        width: parent.width - x * 2
                        height: preview.isMaterial ? 10 : (preview.isTahoe ? 8 : 7)

                        Rectangle {
                            anchors.fill: parent
                            radius: preview.isTahoe ? 4 : (preview.isMaterial ? 5 : (preview.isAdwaita ? 3 : 1))
                            color: {
                                if (index !== 0)
                                    return preview.miniFill;
                                if (preview.isTahoe)
                                    return Theme.primary;
                                if (preview.isMaterial)
                                    return Theme.withAlpha(Theme.primary, 0.28);
                                if (preview.isPaper)
                                    return Theme.withAlpha(Theme.primary, 0.22);
                                return preview.miniFillStrong;
                            }
                        }

                        // Circular tonal dot for Material nav items
                        Rectangle {
                            visible: preview.isMaterial
                            x: 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: index === 0 ? Theme.primary : preview.miniFillStrong
                        }
                    }
                }
            }

            // Tahoe traffic lights (top-left) vs Adwaita/Material/Paper window dots (top-right)
            Row {
                x: preview.isTahoe ? 11 : parent.width - width - 7
                y: preview.isTahoe ? 11 : 7
                spacing: 3
                Repeater {
                    model: ["#ff5f57", "#febc2e", "#28c840"]
                    Rectangle {
                        required property string modelData
                        width: 6
                        height: 6
                        radius: preview.isPaper ? 1 : 3
                        color: preview.isTahoe ? modelData : preview.miniFillStrong
                    }
                }
            }

            // Tahoe floating toolbar capsule
            Rectangle {
                visible: preview.isTahoe
                x: parent.width - width - 9
                y: 9
                width: 34
                height: 11
                radius: 6
                color: preview.miniFill
                border.width: 1
                border.color: preview.miniLine
            }

            // Content card: Adwaita (flat boxed), Tahoe (inset dividers), Paper (deckled + tape)
            Rectangle {
                visible: !preview.isMaterial
                x: 54
                y: 26
                width: parent.width - x - 9
                height: 52
                radius: preview.isTahoe ? 9 : (preview.isAdwaita ? 6 : 2)
                color: preview.miniCard
                border.width: 1
                border.color: preview.miniLine

                Repeater {
                    model: 2
                    Rectangle {
                        required property int index
                        x: preview.isTahoe ? 8 : (preview.isPaper ? 6 : 0)
                        width: parent.width - x * 2
                        y: 17 * (index + 1)
                        height: 1
                        color: preview.miniLine
                    }
                }

                // Miniature toggle pill inside row 1
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    y: 5
                    width: preview.isTahoe ? 16 : 14
                    height: 8
                    radius: preview.isPaper ? 2 : 4
                    color: Theme.primary
                    Rectangle {
                        x: preview.isTahoe ? 6 : 7
                        y: 1.5
                        width: preview.isTahoe ? 8 : 5
                        height: 5
                        radius: preview.isPaper ? 1 : 2.5
                        color: Theme.onPrimary
                    }
                }

                // Miniature washi tape on Paper style card
                Rectangle {
                    visible: preview.isPaper
                    x: parent.width - 18
                    y: -4
                    width: 20
                    height: 6
                    rotation: 16
                    color: Theme.withAlpha(Theme.secondaryContainer, Theme.isLightMode ? 0.85 : 0.78)
                    border.width: 0.5
                    border.color: preview.miniLine
                }
            }

            // Content card: Material (segmented expressive pills with gaps + mini FAB dot)
            Column {
                visible: preview.isMaterial
                x: 56
                y: 25
                width: parent.width - x - 9
                spacing: 3
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: parent.width
                        height: 15
                        topLeftRadius: index === 0 ? 7 : 3
                        topRightRadius: topLeftRadius
                        bottomLeftRadius: index === 2 ? 7 : 3
                        bottomRightRadius: bottomLeftRadius
                        color: preview.miniCard

                        Rectangle {
                            visible: index === 0
                            anchors.right: parent.right
                            anchors.rightMargin: 5
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 8
                            radius: 4
                            color: Theme.primary
                        }
                    }
                }
            }
            Rectangle {
                visible: preview.isMaterial
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 6
                width: 10
                height: 10
                radius: 4
                color: Theme.primary
            }
        }

        // Active / focus / hover outline around the miniature window
        Rectangle {
            anchors.fill: win
            anchors.margins: -3
            radius: win.radius + 3
            color: "transparent"
            border.width: preview.current || preview.visualFocus ? 2 : (preview.hovered ? 1 : 0)
            border.color: preview.current || preview.visualFocus ? Theme.primary : Theme.withAlpha(Theme.surfaceText, 0.25)

            Behavior on border.color {
                enabled: Theme.currentAnimationSpeed !== SettingsData.AnimationSpeed.None
                ColorAnimation {
                    duration: SettingsMetrics.fadeDuration
                }
            }
        }

        Column {
            anchors.top: win.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 1

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: preview.text
                font.pixelSize: Theme.fontSizeSmall
                font.weight: preview.current ? Font.Bold : Theme.fontWeightMedium
                color: preview.current ? Theme.primary : SettingsMetrics.contentTextColor
                elide: Text.ElideRight
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: preview.description !== ""
                text: preview.description
                font.pixelSize: Theme.fontSizeSmall - 1
                color: SettingsMetrics.mutedTextColor
                elide: Text.ElideRight
            }
        }
    }
}
