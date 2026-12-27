import QtQuick
import qs.Common
import qs.DCommon.Widgets

SettingsRow {
    id: root

    property string text: ""
    property string description: ""
    property alias value: field.text
    property alias labelText: field.labelText
    property alias leftIconName: field.leftIconName
    property alias isError: field.isError
    property alias supportingText: field.supportingText
    property alias placeholderText: field.placeholderText
    property alias validator: field.validator
    property alias maximumLength: field.maximumLength
    property alias actions: actionRow.data

    readonly property bool inline: SettingsMetrics.isTahoe && text !== ""

    signal valueEdited(string value)
    signal editingFinished(string value)
    signal accepted(string value)

    title: ""
    subtitle: ""
    resetInHeader: false
    resetByKeys: false
    onResetRequested: {
        resetStore.resetToDefault(resetKeys);
        if (resetStore !== SettingsData || resetKeys.length !== 1)
            return;
        field.text = String(SettingsData[resetKeys[0]] ?? "");
    }

    body: Item {
        width: parent.width
        height: root.inline ? Math.max(labels.implicitHeight, fieldLine.height, SettingsMetrics.rowMinHeight - root.paddingV * 2) : fieldLine.height

        Column {
            id: labels
            visible: root.inline
            anchors.left: parent.left
            anchors.right: fieldLine.left
            anchors.rightMargin: SettingsMetrics.rowContentSpacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXXS
            opacity: root.enabled ? 1 : SettingsMetrics.disabledOpacity

            StyledText {
                width: parent.width
                text: root.text
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: root.titleColor
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignLeft
            }

            StyledText {
                width: parent.width
                visible: text !== ""
                text: root.description
                font.pixelSize: Theme.fontSizeSmall
                color: root.subtitleColor
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignLeft
            }
        }

        Row {
            id: fieldLine
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: root.inline ? Math.min(SettingsMetrics.inlineFieldMaxWidth, parent.width * SettingsMetrics.inlineFieldRatio) : parent.width
            spacing: Theme.spacingS

            DTextField {
                id: field
                outlined: true
                labelText: root.inline ? "" : root.text
                supportingText: root.inline ? "" : root.description
                width: parent.width - (actionRow.visible ? actionRow.width + parent.spacing : 0)
                rightAccessoryWidth: resetButton.visible ? resetButton.width + Theme.spacingXS : 0
                Accessible.name: root.text || root.placeholderText
                Accessible.description: root.description
                onTextEdited: root.valueEdited(text)
                onEditingFinished: root.editingFinished(text)
                onAccepted: root.accepted(text)

                DActionButton {
                    id: resetButton
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingXS
                    y: field.containerTop + (field.containerHeight - height) / 2
                    buttonSize: field.accessorySize
                    iconName: "restart_alt"
                    iconSize: Theme.iconSize
                    iconColor: Theme.surfaceVariantText
                    tooltipText: I18n.tr("Reset to default")
                    Accessible.name: I18n.tr("Reset to default")
                    visible: root.modified
                    enabled: root.enabled
                    onClicked: root.resetRequested()
                }
            }

            Row {
                id: actionRow
                y: field.containerTop + (field.containerHeight - height) / 2
                spacing: Theme.spacingS
                visible: children.length > 0
            }
        }
    }
}
