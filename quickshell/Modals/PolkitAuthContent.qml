import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import "../Common/PamStack.js" as PamStack

FocusScope {
    id: root

    property var currentFlow: PolkitService.agent?.flow
    property var windowControls: null
    property string passwordInput: ""
    property bool isLoading: false
    property bool awaitingFprintForPassword: false

    readonly property bool isTahoe: DesignSystem.tahoe
    readonly property string titleText: I18n.tr("Authentication Required")
    readonly property string messageText: root.currentFlow?.message ?? ""
    readonly property string supplementaryText: root.currentFlow?.supplementaryMessage ?? ""
    readonly property bool supplementaryIsError: root.currentFlow?.supplementaryIsError ?? false
    readonly property string inputPromptLabel: (root.currentFlow?.inputPrompt ?? "").replace(/[\s:]+$/, "")
    readonly property string identityLabel: {
        const raw = root.currentFlow?.selectedIdentity?.string ?? "";
        const cleaned = raw.replace(/^unix-(user|group):/, "").trim();
        return cleaned || UserInfoService.username || "";
    }

    property string polkitEtcPamText: ""
    property string polkitLibPamText: ""
    property string systemAuthPamText: ""
    property string commonAuthPamText: ""
    property string passwordAuthPamText: ""
    readonly property bool polkitPamHasFprint: {
        const polkitText = polkitEtcPamText !== "" ? polkitEtcPamText : polkitLibPamText;
        if (!polkitText)
            return false;
        return PamStack.moduleEnabled(polkitText, "pam_fprintd") || (polkitText.includes("system-auth") && PamStack.moduleEnabled(systemAuthPamText, "pam_fprintd")) || (polkitText.includes("common-auth") && PamStack.moduleEnabled(commonAuthPamText, "pam_fprintd")) || (polkitText.includes("password-auth") && PamStack.moduleEnabled(passwordAuthPamText, "pam_fprintd"));
    }

    signal cancelRequested
    signal closeRequested
    signal authenticationSucceeded

    focus: true
    implicitWidth: isTahoe ? 336 : (standardLoader.item?.implicitWidth ?? Theme.dialogMaxWidth)
    implicitHeight: isTahoe ? (tahoeLoader.item?.implicitHeight ?? 0) : (standardLoader.item?.implicitHeight ?? 0)

    function focusPasswordField() {
        const active = isTahoe ? tahoeLoader.item : standardLoader.item;
        active?.focusPasswordField?.();
    }

    function reset() {
        passwordInput = "";
        isLoading = false;
        awaitingFprintForPassword = false;
    }

    function _commitSubmit() {
        isLoading = true;
        awaitingFprintForPassword = false;
        currentFlow.submit(passwordInput);
        passwordInput = "";
    }

    function submitAuth() {
        if (!currentFlow || isLoading)
            return;
        if (!currentFlow.isResponseRequired) {
            awaitingFprintForPassword = true;
            return;
        }
        _commitSubmit();
    }

    function cancelAuth() {
        awaitingFprintForPassword = false;
        cancelRequested();
    }

    Connections {
        target: root.currentFlow
        enabled: root.currentFlow !== null

        function onIsResponseRequiredChanged() {
            if (!root.currentFlow.isResponseRequired)
                return;
            if (root.awaitingFprintForPassword && root.passwordInput !== "") {
                root._commitSubmit();
                return;
            }
            root.awaitingFprintForPassword = false;
            root.isLoading = false;
            root.focusPasswordField();
        }

        function onAuthenticationSucceeded() {
            root.authenticationSucceeded();
            root.closeRequested();
        }

        function onAuthenticationFailed() {
            root.isLoading = false;
            if (root.isTahoe)
                tahoeLoader.item?.playErrorShake?.();
        }

        function onAuthenticationRequestCancelled() {
            root.closeRequested();
        }
    }

    FileView {
        path: "/etc/pam.d/polkit-1"
        printErrors: false
        onLoaded: root.polkitEtcPamText = text()
        onLoadFailed: root.polkitEtcPamText = ""
    }

    FileView {
        path: "/usr/lib/pam.d/polkit-1"
        printErrors: false
        onLoaded: root.polkitLibPamText = text()
        onLoadFailed: root.polkitLibPamText = ""
    }

    FileView {
        path: "/etc/pam.d/system-auth"
        printErrors: false
        onLoaded: root.systemAuthPamText = text()
        onLoadFailed: root.systemAuthPamText = ""
    }

    FileView {
        path: "/etc/pam.d/common-auth"
        printErrors: false
        onLoaded: root.commonAuthPamText = text()
        onLoadFailed: root.commonAuthPamText = ""
    }

    FileView {
        path: "/etc/pam.d/password-auth"
        printErrors: false
        onLoaded: root.passwordAuthPamText = text()
        onLoadFailed: root.passwordAuthPamText = ""
    }

    // macOS Tahoe centered Liquid Glass authentication sheet
    Loader {
        id: tahoeLoader
        anchors.fill: parent
        active: root.isTahoe
        visible: active

        sourceComponent: Item {
            id: tahoeRoot

            readonly property color accentTint: PolkitService.authFailed ? Theme.error : Theme.primary
            implicitHeight: tahoeColumn.implicitHeight

            function focusPasswordField() {
                tahoePasswordField.forceActiveFocus();
            }

            function playErrorShake() {
                if (!DesignSystem.motionEnabled)
                    return;
                shakeAnim.restart();
            }

            Keys.onPressed: event => {
                if (event.isAutoRepeat)
                    return;
                switch (event.key) {
                case Qt.Key_Escape:
                    root.cancelAuth();
                    event.accepted = true;
                    return;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    if (!root.isLoading)
                        root.submitAuth();
                    event.accepted = true;
                    return;
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.windowControls !== null
                onPressed: root.windowControls.tryStartMove()
            }

            Column {
                id: tahoeColumn
                width: parent.width
                leftPadding: 24
                rightPadding: 24
                topPadding: 26
                bottomPadding: 20
                spacing: 0

                // Hero squircle badge (macOS Tahoe security icon)
                Item {
                    width: 56
                    height: 56
                    anchors.horizontalCenter: parent.horizontalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: Theme.withAlpha(tahoeRoot.accentTint, DesignSystem.dark ? 0.28 : 0.18)
                            }
                            GradientStop {
                                position: 1.0
                                color: Theme.withAlpha(tahoeRoot.accentTint, DesignSystem.dark ? 0.12 : 0.08)
                            }
                        }
                        border.width: 1
                        border.color: Theme.withAlpha(tahoeRoot.accentTint, DesignSystem.dark ? 0.42 : 0.26)

                        Behavior on border.color {
                            ColorAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    // Top specular sheen inside the squircle badge
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.topMargin: 1
                        height: 1
                        radius: 0.5
                        color: Qt.rgba(1, 1, 1, DesignSystem.dark ? 0.24 : 0.55)
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: root.polkitPamHasFprint ? "fingerprint" : "lock"
                        filled: !root.polkitPamHasFprint
                        size: 26
                        color: tahoeRoot.accentTint

                        Behavior on color {
                            ColorAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Item {
                    width: 1
                    height: 14
                }

                StyledText {
                    width: parent.width - tahoeColumn.leftPadding - tahoeColumn.rightPadding
                    text: root.titleText
                    font.pixelSize: DesignSystem.fontSizeSubtitle
                    font.weight: Font.Bold
                    color: DesignSystem.textColor
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }

                Item {
                    width: 1
                    height: 6
                    visible: root.messageText !== ""
                }

                StyledText {
                    width: parent.width - tahoeColumn.leftPadding - tahoeColumn.rightPadding
                    text: root.messageText
                    font.pixelSize: DesignSystem.fontSizeBody
                    color: DesignSystem.textMuted
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    lineHeight: 1.25
                    visible: text !== ""
                }

                Item {
                    width: 1
                    height: 12
                    visible: root.identityLabel !== ""
                }

                // Compact identity pill
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.identityLabel !== ""
                    height: 24
                    width: Math.min(parent.width - tahoeColumn.leftPadding - tahoeColumn.rightPadding, identityRow.implicitWidth + 18)
                    radius: height / 2
                    color: DesignSystem.controlFill
                    border.width: 1
                    border.color: DesignSystem.borderColor

                    Row {
                        id: identityRow
                        anchors.centerIn: parent
                        spacing: 5

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "person"
                            size: 13
                            color: DesignSystem.textMuted
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.identityLabel
                            font.pixelSize: DesignSystem.fontSizeSmall
                            font.weight: Font.Medium
                            color: DesignSystem.textColor
                            elide: Text.ElideRight
                        }
                    }
                }

                Item {
                    width: 1
                    height: 10
                    visible: root.supplementaryText !== ""
                }

                StyledText {
                    width: parent.width - tahoeColumn.leftPadding - tahoeColumn.rightPadding
                    text: root.supplementaryText
                    font.pixelSize: DesignSystem.fontSizeSmall
                    color: root.supplementaryIsError ? Theme.error : DesignSystem.textMuted
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: text !== ""
                }

                Item {
                    width: 1
                    height: 14
                }

                // Capsule glass password field (no Material floating-label notch)
                Item {
                    id: fieldShakeWrapper
                    width: parent.width - tahoeColumn.leftPadding - tahoeColumn.rightPadding
                    height: tahoePasswordField.implicitHeight

                    transform: Translate {
                        id: fieldShakeOffset
                        x: 0
                    }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation {
                            target: fieldShakeOffset
                            property: "x"
                            to: -8
                            duration: 50
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: fieldShakeOffset
                            property: "x"
                            to: 8
                            duration: 60
                            easing.type: Easing.InOutCubic
                        }
                        NumberAnimation {
                            target: fieldShakeOffset
                            property: "x"
                            to: -5
                            duration: 55
                            easing.type: Easing.InOutCubic
                        }
                        NumberAnimation {
                            target: fieldShakeOffset
                            property: "x"
                            to: 5
                            duration: 55
                            easing.type: Easing.InOutCubic
                        }
                        NumberAnimation {
                            target: fieldShakeOffset
                            property: "x"
                            to: 0
                            duration: 60
                            easing.type: Easing.OutCubic
                        }
                    }

                    DTextField {
                        id: tahoePasswordField

                        width: parent.width
                        outlined: false
                        labelText: ""
                        hidePlaceholderOnFocus: false
                        fieldHeight: 36
                        controlHeight: 36
                        cornerRadius: 18
                        backgroundColor: DesignSystem.fieldBg
                        normalBorderColor: DesignSystem.borderColor
                        focusedBorderColor: DesignSystem.focusedBorderColor
                        borderWidth: 1
                        focusedBorderWidth: 1.5
                        placeholderText: root.inputPromptLabel || I18n.tr("Password")
                        placeholderColor: DesignSystem.textMuted
                        isError: PolkitService.authFailed
                        leftIconName: root.polkitPamHasFprint ? "fingerprint" : "lock"
                        leftIconSize: 16
                        leftIconColor: DesignSystem.textMuted
                        leftIconFocusedColor: Theme.primary
                        font.pixelSize: DesignSystem.fontSizeBody
                        textColor: DesignSystem.textColor
                        text: root.passwordInput
                        showPasswordToggle: !(root.currentFlow?.responseVisible ?? false)
                        echoMode: (root.currentFlow?.responseVisible ?? false) || passwordVisible ? TextInput.Normal : TextInput.Password
                        enabled: !root.isLoading
                        onTextEdited: root.passwordInput = text
                        onAccepted: root.submitAuth()
                    }
                }

                Item {
                    width: 1
                    height: 6
                    visible: PolkitService.authFailed
                }

                StyledText {
                    width: parent.width - tahoeColumn.leftPadding - tahoeColumn.rightPadding
                    visible: PolkitService.authFailed
                    text: I18n.tr("Authentication failed - try again")
                    font.pixelSize: DesignSystem.fontSizeSmall
                    color: Theme.error
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }

                Item {
                    width: 1
                    height: 18
                }

                // Equal-width Tahoe capsule action pills
                Row {
                    width: parent.width - tahoeColumn.leftPadding - tahoeColumn.rightPadding
                    spacing: 10

                    DButton {
                        width: (parent.width - parent.spacing) / 2
                        minimumWidth: 0
                        maximumWidth: width
                        buttonHeight: DesignSystem.buttonHeightS
                        text: I18n.tr("Cancel")
                        variant: "tonal"
                        onClicked: root.cancelAuth()
                    }

                    DButton {
                        width: (parent.width - parent.spacing) / 2
                        minimumWidth: 0
                        maximumWidth: width
                        buttonHeight: DesignSystem.buttonHeightS
                        text: I18n.tr("Authenticate", "verb, polkit password dialog submit button")
                        variant: "filled"
                        enabled: !root.isLoading
                        busy: root.isLoading
                        onClicked: root.submitAuth()
                    }
                }
            }
        }
    }

    // Standard DDialog layout for Material, Adwaita, and Paper styles
    Loader {
        id: standardLoader
        anchors.fill: parent
        active: !root.isTahoe
        visible: active

        sourceComponent: DDialog {
            id: standardDialog

            windowControls: root.windowControls
            title: root.titleText
            supportingText: root.messageText
            iconName: "lock"
            acceptEnabled: !root.isLoading
            onRejected: root.cancelAuth()
            onAccepted: root.submitAuth()

            function focusPasswordField() {
                passwordField.forceActiveFocus();
            }

            StyledText {
                text: root.supplementaryText
                font.pixelSize: Theme.fontSizeSmall
                color: root.supplementaryIsError ? Theme.error : Theme.onSurfaceVariant
                width: parent.width
                wrapMode: Text.Wrap
                visible: text !== ""
            }

            DTextField {
                id: passwordField

                width: parent.width
                outlined: true
                controlHeight: Theme.fieldHeightLarge
                labelText: root.inputPromptLabel || I18n.tr("Password")
                isError: PolkitService.authFailed
                supportingText: isError ? I18n.tr("Authentication failed - try again") : ""
                leftIconName: root.polkitPamHasFprint ? "fingerprint" : "lock"
                font.pixelSize: Theme.fontSizeMedium
                textColor: Theme.surfaceText
                text: root.passwordInput
                showPasswordToggle: !(root.currentFlow?.responseVisible ?? false)
                echoMode: (root.currentFlow?.responseVisible ?? false) || passwordVisible ? TextInput.Normal : TextInput.Password
                placeholderText: ""
                enabled: !root.isLoading
                onTextEdited: root.passwordInput = text
                onAccepted: root.submitAuth()
            }

            actions: [
                DButton {
                    maximumWidth: standardDialog.actionWidth
                    wrapText: true
                    text: I18n.tr("Cancel")
                    variant: "text"
                    onClicked: root.cancelAuth()
                },
                DButton {
                    maximumWidth: standardDialog.actionWidth
                    wrapText: true
                    text: I18n.tr("Authenticate", "verb, polkit password dialog submit button")
                    enabled: !root.isLoading
                    busy: root.isLoading
                    onClicked: root.submitAuth()
                }
            ]
        }
    }
}
