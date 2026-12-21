import QtQuick
import qs.Common
import qs.Services
import qs.Modals.Common

DModal {
    id: root

    layerNamespace: "dms:confirm-modal"
    keepPopoutsOpen: true

    // [patch lokal] uninstall multi-source + polkit handoff
    property string confirmIcon: ""
    property bool stayOpenOnConfirm: false
    property bool waitForPolkit: false
    property bool _suspendedForPolkit: false
    property bool busy: false
    property string busyStatus: ""
    property string busyTitle: ""
    property string busyMessage: ""
    property string confirmTitle: ""
    property string confirmMessage: ""
    property string confirmButtonText: I18n.tr("Confirm", "verb, default confirm button in dialogs")
    property string cancelButtonText: I18n.tr("Cancel")
    property bool danger: false
    property var onConfirm: function () {}
    property var onCancel: function () {}

    function show(title, message, onConfirmCallback, onCancelCallback) {
        showWithOptions({
            "title": title,
            "message": message,
            "onConfirm": onConfirmCallback,
            "onCancel": onCancelCallback
        });
    }

    function showWithOptions(options) {
        autoCloseTimer.stop();
        polkitResumeTimer.stop();
        polkitFallbackTimer.stop();
        confirmIcon = options.icon || "";
        stayOpenOnConfirm = options.stayOpenOnConfirm === true;
        waitForPolkit = options.waitForPolkit === true;
        _suspendedForPolkit = false;
        busy = false;
        busyStatus = "";
        busyTitle = options.busyTitle || "";
        busyMessage = options.busyMessage || "";
        confirmTitle = options.title || "";
        confirmMessage = options.message || "";
        confirmButtonText = options.confirmText || I18n.tr("Confirm");
        cancelButtonText = options.cancelText || I18n.tr("Cancel");
        danger = options.danger === true;
        onConfirm = options.onConfirm || (() => {});
        onCancel = options.onCancel || (() => {});
        open();
    }

    function _activate(button) {
        if (busyStatus === "loading")
            return;
        if (button === 1 && stayOpenOnConfirm) {
            autoCloseTimer.stop();
            polkitResumeTimer.stop();
            polkitFallbackTimer.stop();
            busy = true;
            busyStatus = "loading";
            if (waitForPolkit) {
                _suspendedForPolkit = true;
                instantClose();
                polkitFallbackTimer.restart();
            }
            onConfirm && onConfirm();
            return;
        }
        autoCloseTimer.stop();
        polkitResumeTimer.stop();
        polkitFallbackTimer.stop();
        _suspendedForPolkit = false;
        busy = false;
        busyStatus = "";
        close();
        if (button === 0) {
            onCancel && onCancel();
            return;
        }
        onConfirm && onConfirm();
    }

    function finishBusy(success, title, message) {
        if (!busy)
            return;
        polkitResumeTimer.stop();
        polkitFallbackTimer.stop();
        if (_suspendedForPolkit) {
            _suspendedForPolkit = false;
            busy = false;
            busyStatus = "";
            return;
        }
        busyStatus = success ? "success" : "error";
        if (title)
            busyTitle = title;
        if (message !== undefined && message !== null)
            busyMessage = message;
        autoCloseTimer.interval = success ? 750 : 1800;
        autoCloseTimer.restart();
    }

    Timer {
        id: autoCloseTimer
        interval: 750
        repeat: false
        onTriggered: {
            root._suspendedForPolkit = false;
            root.busy = false;
            root.busyStatus = "";
            root.close();
        }
    }

    Timer {
        id: polkitResumeTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (!root.busy || !root._suspendedForPolkit || root.busyStatus !== "loading")
                return;
            if (PolkitService.agent?.isActive ?? false)
                return;
            root._suspendedForPolkit = false;
            root.open();
        }
    }

    Timer {
        id: polkitFallbackTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (!root.busy || !root._suspendedForPolkit || root.busyStatus !== "loading")
                return;
            if (PolkitService.agent?.isActive ?? false)
                return;
            root._suspendedForPolkit = false;
            root.open();
        }
    }

    Connections {
        target: PolkitService.agent
        enabled: PolkitService.polkitAvailable && PolkitService.agent !== null

        function onAuthenticationRequestStarted() {
            if (!root.busy || root.busyStatus !== "loading")
                return;
            polkitResumeTimer.stop();
            polkitFallbackTimer.stop();
            if (!root._suspendedForPolkit) {
                root._suspendedForPolkit = true;
                root.instantClose();
            }
        }

        function onIsActiveChanged() {
            if (!root.busy || root.busyStatus !== "loading")
                return;
            if (PolkitService.agent?.isActive ?? false) {
                polkitResumeTimer.stop();
                polkitFallbackTimer.stop();
                if (!root._suspendedForPolkit) {
                    root._suspendedForPolkit = true;
                    root.instantClose();
                }
            } else if (root._suspendedForPolkit) {
                polkitFallbackTimer.stop();
                polkitResumeTimer.restart();
            }
        }
    }

    shouldBeVisible: false
    allowStacking: true
    modalWidth: confirmIcon !== "" ? 380 : 350
    closeOnEscapeKey: busyStatus !== "loading"
    closeOnBackgroundClick: busyStatus !== "loading"
    modalHeight: contentLoader.item ? contentLoader.item.implicitHeight + Theme.spacingM * 2 : 160
    enableShadow: true
    shouldHaveFocus: true
    onBackgroundClicked: _activate(0)
    onOpened: {
        contentLoader?.item?.dialog?.reset();
        Qt.callLater(function () {
            modalFocusScope.forceActiveFocus();
            modalFocusScope.focus = true;
            shouldHaveFocus = true;
        });
    }
    modalFocusScope.Keys.onPressed: function (event) {
        contentLoader?.item?.dialog?.handleKey(event);
    }

    content: Component {
        Item {
            anchors.fill: parent
            implicitHeight: dialogContent.implicitHeight

            property alias dialog: dialogContent

            ConfirmDialogContent {
                id: dialogContent

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Theme.spacingL
                anchors.rightMargin: Theme.spacingL
                anchors.topMargin: Theme.spacingL
                confirmIcon: root.confirmIcon
                busy: root.busy
                busyStatus: root.busyStatus
                busyTitle: root.busyTitle
                busyMessage: root.busyMessage
                confirmTitle: root.confirmTitle
                confirmMessage: root.confirmMessage
                confirmButtonText: root.confirmButtonText
                cancelButtonText: root.cancelButtonText
                danger: root.danger
                onButtonActivated: button => root._activate(button)
                onCancelled: root._activate(0)
            }
        }
    }
}
