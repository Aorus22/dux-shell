import QtQuick
import qs.Common
import qs.Modules.ControlCenter
import qs.Modules.Settings.Widgets
import qs.DCommon.Design
import qs.DCommon.Widgets
import "../utils/widgets.js" as WidgetUtils

Rectangle {
    id: root

    property var widgets: []
    readonly property var matches: WidgetUtils.filterWidgets(widgets, searchField.text)

    signal chosen(string widgetId)
    signal dismissed

    function reset() {
        searchField.text = "";
        widgetList.positionViewAtBeginning();
        searchField.forceActiveFocus();
    }

    implicitWidth: CcMetrics.libraryPanelWidth
    implicitHeight: CcMetrics.libraryPanelHeight
    radius: CcMetrics.isMaterial ? Theme.windowRadius : DesignSystem.dialogRadius
    color: CcMetrics.dialogColor
    border.width: CcMetrics.surfaceBorderWidth
    border.color: CcMetrics.surfaceBorderColor

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => mouse.accepted = true
    }

    Item {
        anchors.fill: parent
        anchors.margins: Theme.spacingL

        Row {
            id: headerRow
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Theme.spacingM

            DIcon {
                name: "add_circle"
                size: Theme.iconSize
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: I18n.tr("Add widget")
                font.pixelSize: Theme.fontSizeLarge
                font.weight: CcMetrics.headerFontWeight
                color: CcMetrics.tileInactiveContent
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        DSearchField {
            id: searchField
            anchors.top: headerRow.bottom
            anchors.topMargin: Theme.spacingM
            anchors.left: parent.left
            anchors.right: parent.right
            textColor: Theme.surfaceText
            font.pixelSize: Theme.fontSizeMedium
            placeholderText: I18n.tr("Search widgets...")
            onAccepted: {
                const first = root.matches.find(widget => !widget.added);
                if (first)
                    root.chosen(first.id);
            }
            Keys.onPressed: event => {
                if (event.key !== Qt.Key_Escape)
                    return;
                root.dismissed();
                event.accepted = true;
            }
        }

        DListView {
            id: widgetList

            anchors.top: searchField.bottom
            anchors.topMargin: Theme.spacingM
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: SettingsMetrics.groupGap
            clip: true
            model: root.matches

            delegate: CcListRow {
                required property var modelData
                required property int index

                width: widgetList.width
                dividerBefore: CcMetrics.isTahoe && index > 0
                iconName: modelData.icon
                title: modelData.text
                subtitle: modelData.description ?? ""
                clickable: true
                topRadius: CcMetrics.isTahoe ? 0 : (index === 0 ? SettingsMetrics.cardOuterRadius : SettingsMetrics.groupInnerRadius)
                bottomRadius: CcMetrics.isTahoe ? 0 : (index === widgetList.count - 1 ? SettingsMetrics.cardOuterRadius : SettingsMetrics.groupInnerRadius)
                onClicked: root.chosen(modelData.id)

                DIcon {
                    name: "add"
                    size: Theme.iconSize
                    color: Theme.primary
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
