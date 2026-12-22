import QtQuick
import qs.Common
import qs.Modals.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets

DModal {
    id: root
    readonly property var log: Log.scoped("BluetoothPairingModal")

    layerNamespace: "dms:bluetooth-pairing"

    property string deviceName: ""
    property string deviceAddress: ""
    property string requestType: ""
    property string token: ""
    property int passkey: 0
    property string pinInput: ""
    property string passkeyInput: ""

    function show(pairingData) {
        log.debug("BluetoothPairingModal.show() called:", JSON.stringify(pairingData));
        token = pairingData.token || "";
        deviceName = pairingData.deviceName || "";
        deviceAddress = pairingData.deviceAddr || "";
        requestType = pairingData.requestType || "";
        passkey = pairingData.passkey || 0;
        pinInput = "";
        passkeyInput = "";

        log.debug("Calling open()");
        open();
        Qt.callLater(() => {
            if (contentLoader.item) {
                if (requestType === "pin" && contentLoader.item.pinInputField) {
                    contentLoader.item.pinInputField.forceActiveFocus();
                } else if (requestType === "passkey" && contentLoader.item.passkeyInputField) {
                    contentLoader.item.passkeyInputField.forceActiveFocus();
                }
            }
        });
    }

    shouldBeVisible: false
    allowStacking: true
    keepPopoutsOpen: true
    modalWidth: 420
    modalHeight: contentLoader.item ? contentLoader.item.implicitHeight + Theme.spacingM * 2 : 240

    onShouldBeVisibleChanged: () => {
        if (!shouldBeVisible) {
            pinInput = "";
            passkeyInput = "";
        }
    }

    onOpened: {
        Qt.callLater(() => {
            if (contentLoader.item) {
                if (requestType === "pin" && contentLoader.item.pinInputField) {
                    contentLoader.item.pinInputField.forceActiveFocus();
                } else if (requestType === "passkey" && contentLoader.item.passkeyInputField) {
                    contentLoader.item.passkeyInputField.forceActiveFocus();
                }
            }
        });
    }

    onBackgroundClicked: () => {
        if (token) {
            DMSService.bluetoothCancelPairing(token);
        }
        close();
        token = "";
        pinInput = "";
        passkeyInput = "";
    }

    content: Component {
        FocusScope {
            id: pairingContent

            property alias pinInputField: pinInputField
            property alias passkeyInputField: passkeyInputField

            anchors.fill: parent
            focus: true
            implicitHeight: mainColumn.implicitHeight

            Keys.onEscapePressed: event => {
                if (token) {
                    DMSService.bluetoothCancelPairing(token);
                }
                close();
                token = "";
                pinInput = "";
                passkeyInput = "";
                event.accepted = true;
            }

            Column {
                id: mainColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Theme.spacingM
                anchors.rightMargin: Theme.spacingM
                anchors.topMargin: Theme.spacingM
                spacing: requestType === "pin" || requestType === "passkey" ? Theme.spacingM : Theme.spacingS

                Column {
                    width: parent.width
                    spacing: Theme.spacingXS

                    StyledText {
                        text: I18n.tr("Pair Bluetooth Device")
                        font.pixelSize: Theme.fontSizeLarge
                        color: DesignSystem.textColor
                        font.weight: DesignSystem.headerFontWeight
                    }

                    StyledText {
                        text: {
                            switch (requestType) {
                            case "confirm":
                                return I18n.tr("Confirm passkey for %1", "%1 is the device name").arg(deviceName);
                            case "display-passkey":
                                return I18n.tr("Enter this passkey on %1", "%1 is the device name").arg(deviceName);
                            case "authorize":
                                return I18n.tr("Authorize pairing with %1", "%1 is the device name").arg(deviceName);
                            case "pin":
                                return I18n.tr("Enter PIN for %1", "%1 is the device or network name").arg(deviceName);
                            case "passkey":
                                return I18n.tr("Enter passkey for %1", "%1 is the device name").arg(deviceName);
                            default:
                                if (requestType.startsWith("authorize-service"))
                                    return I18n.tr("Authorize service for %1", "%1 is the device name").arg(deviceName);
                                return deviceName;
                            }
                        }
                        font.pixelSize: Theme.fontSizeMedium
                        color: DesignSystem.material ? Theme.surfaceTextMedium : DesignSystem.textMuted
                        width: parent.width - 40
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 50
                    radius: DesignSystem.material ? Theme.cornerRadius : DesignSystem.fieldRadius
                    color: DesignSystem.material ? Theme.floatingWindowFieldColor : DesignSystem.fieldBg
                    border.color: pinInputField.activeFocus ? (DesignSystem.material ? Theme.primary : DesignSystem.focusedBorderColor) : (DesignSystem.material ? Theme.outlineStrong : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor))
                    border.width: pinInputField.activeFocus ? (DesignSystem.material ? 2 : DesignSystem.focusedBorderWidth) : (DesignSystem.material ? 1 : DesignSystem.borderWidth)
                    visible: requestType === "pin"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: () => {
                            pinInputField.forceActiveFocus();
                        }
                    }

                    DTextField {
                        id: pinInputField

                        anchors.fill: parent
                        font.pixelSize: Theme.fontSizeMedium
                        textColor: DesignSystem.textColor
                        text: pinInput
                        placeholderText: I18n.tr("Enter PIN")
                        backgroundColor: "transparent"
                        enabled: root.shouldBeVisible
                        onTextEdited: () => {
                            pinInput = text;
                        }
                        onAccepted: () => {
                            submitPairing();
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 50
                    radius: DesignSystem.material ? Theme.cornerRadius : DesignSystem.fieldRadius
                    color: DesignSystem.material ? Theme.floatingWindowFieldColor : DesignSystem.fieldBg
                    border.color: passkeyInputField.activeFocus ? (DesignSystem.material ? Theme.primary : DesignSystem.focusedBorderColor) : (DesignSystem.material ? Theme.outlineStrong : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor))
                    border.width: passkeyInputField.activeFocus ? (DesignSystem.material ? 2 : DesignSystem.focusedBorderWidth) : (DesignSystem.material ? 1 : DesignSystem.borderWidth)
                    visible: requestType === "passkey"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: () => {
                            passkeyInputField.forceActiveFocus();
                        }
                    }

                    DTextField {
                        id: passkeyInputField

                        anchors.fill: parent
                        font.pixelSize: Theme.fontSizeMedium
                        textColor: DesignSystem.textColor
                        text: passkeyInput
                        placeholderText: I18n.tr("Enter 6-digit passkey")
                        backgroundColor: "transparent"
                        enabled: root.shouldBeVisible
                        onTextEdited: () => {
                            passkeyInput = text;
                        }
                        onAccepted: () => {
                            submitPairing();
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 56
                    radius: DesignSystem.material ? Theme.cornerRadius : DesignSystem.cardRadius
                    color: DesignSystem.material ? Theme.foregroundColor(Theme.cardSurface, Theme.isFloatingWindow(root)) : DesignSystem.cardBg
                    border.width: DesignSystem.material ? Theme.layerOutlineWidth : DesignSystem.borderWidth
                    border.color: DesignSystem.material ? Theme.outlineMedium : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor)
                    visible: requestType === "confirm" || requestType === "display-passkey"

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.spacingXXS

                        StyledText {
                            text: I18n.tr("Passkey:", "bluetooth pairing dialog label before the passkey")
                            font.pixelSize: Theme.fontSizeSmall
                            color: DesignSystem.material ? Theme.surfaceTextMedium : DesignSystem.textMuted
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        StyledText {
                            text: String(passkey).padStart(6, "0")
                            font.pixelSize: Theme.fontSizeXLarge
                            color: DesignSystem.textColor
                            font.weight: DesignSystem.headerFontWeight
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 36

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingS

                        Rectangle {
                            width: Math.max(70, cancelText.contentWidth + Theme.spacingM * 2)
                            height: DesignSystem.material ? 36 : DesignSystem.buttonHeightS
                            radius: DesignSystem.material ? Theme.cornerRadius : DesignSystem.controlRadiusFor(height, false)
                            color: cancelArea.containsMouse ? (DesignSystem.material ? Theme.surfaceTextHover : DesignSystem.controlFillHover) : (DesignSystem.material ? Theme.withAlpha(Theme.surfaceTextHover, 0) : DesignSystem.controlFill)
                            border.color: DesignSystem.material ? Theme.surfaceVariantAlpha : (DesignSystem.paper ? DesignSystem.borderStrong : DesignSystem.borderColor)
                            border.width: DesignSystem.material ? 1 : DesignSystem.borderWidth

                            StyledText {
                                id: cancelText

                                anchors.centerIn: parent
                                text: I18n.tr("Cancel")
                                font.pixelSize: Theme.fontSizeMedium
                                color: DesignSystem.textColor
                                font.weight: DesignSystem.controlFontWeight
                            }

                            MouseArea {
                                id: cancelArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: () => {
                                    if (token) {
                                        DMSService.bluetoothCancelPairing(token);
                                    }
                                    close();
                                    token = "";
                                    pinInput = "";
                                    passkeyInput = "";
                                }
                            }
                        }

                        Rectangle {
                            width: Math.max(80, pairText.contentWidth + Theme.spacingM * 2)
                            height: DesignSystem.material ? 36 : DesignSystem.buttonHeightS
                            radius: DesignSystem.material ? Theme.cornerRadius : DesignSystem.controlRadiusFor(height, false)
                            color: pairArea.containsMouse ? Qt.darker(DesignSystem.accentColor, 1.1) : DesignSystem.accentColor
                            border.color: DesignSystem.paper ? DesignSystem.borderStrong : "transparent"
                            border.width: DesignSystem.paper ? DesignSystem.borderWidth : 0
                            enabled: {
                                if (requestType === "pin")
                                    return pinInput.length > 0;
                                if (requestType === "passkey")
                                    return passkeyInput.length === 6;
                                return true;
                            }
                            opacity: enabled ? 1 : 0.5

                            StyledText {
                                id: pairText

                                anchors.centerIn: parent
                                text: {
                                    switch (requestType) {
                                    case "confirm":
                                    case "display-passkey":
                                        return I18n.tr("Confirm");
                                    case "authorize":
                                        return I18n.tr("Authorize", "verb, bluetooth pairing dialog confirm button");
                                    default:
                                        if (requestType.startsWith("authorize-service"))
                                            return I18n.tr("Authorize");
                                        return I18n.tr("Pair", "verb, bluetooth device pairing button");
                                    }
                                }
                                font.pixelSize: Theme.fontSizeMedium
                                color: DesignSystem.material ? Theme.background : DesignSystem.onAccentColor
                                font.weight: DesignSystem.controlFontWeight
                            }

                            MouseArea {
                                id: pairArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: parent.enabled
                                onClicked: () => {
                                    submitPairing();
                                }
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: DesignSystem.material ? Theme.shortDuration : DesignSystem.animShort
                                    easing.type: DesignSystem.standardEasing
                                }
                            }
                        }
                    }
                }
            }

            DActionButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: Theme.spacingM
                anchors.rightMargin: Theme.spacingM
                iconName: "close"
                Accessible.name: I18n.tr("Cancel")
                iconSize: Theme.iconSize - 4
                iconColor: DesignSystem.textColor
                onClicked: () => {
                    if (token) {
                        DMSService.bluetoothCancelPairing(token);
                    }
                    close();
                    token = "";
                    pinInput = "";
                    passkeyInput = "";
                }
            }
        }
    }

    function submitPairing() {
        const secrets = {};

        switch (requestType) {
        case "pin":
            secrets["pin"] = pinInput;
            break;
        case "passkey":
            secrets["passkey"] = passkeyInput;
            break;
        case "confirm":
        case "display-passkey":
        case "authorize":
            secrets["decision"] = "yes";
            break;
        default:
            if (requestType.startsWith("authorize-service")) {
                secrets["decision"] = "yes";
            }
            break;
        }

        DMSService.bluetoothSubmitPairing(token, secrets, true, response => {
            if (response.error) {
                ToastService.showError(I18n.tr("Pairing failed"), response.error);
            }
        });

        close();
        token = "";
        pinInput = "";
        passkeyInput = "";
    }
}
