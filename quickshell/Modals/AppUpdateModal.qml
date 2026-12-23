import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Widgets

DFloatingWindow {
    id: root

    property string appId: ""
    property string appName: ""
    property string appIcon: ""
    property string appSource: ""
    property string targetId: ""

    // States: "idle" | "checking" | "up_to_date" | "available" | "updating" | "done" | "error"
    property string state: "idle"
    // Sub-phases while updating: "downloading" | "building" | "installing"
    property string phase: "downloading"
    property string currentVersion: ""
    property string newVersion: ""
    property string sizeText: ""
    property int percent: -1
    property string downloadedText: ""
    property string totalText: ""
    property string speedText: ""
    property string detailText: ""
    property string errorMessage: ""
    property bool _userCancelled: false

    readonly property bool isTahoe: DesignSystem.tahoe
    readonly property bool isAdwaita: DesignSystem.adwaita
    readonly property bool useCornerBadge: isTahoe || isAdwaita
    readonly property bool isWorking: state === "checking" || state === "updating"
    readonly property bool isInstalling: state === "updating" && phase === "installing"
    readonly property bool canCancelNow: !isInstalling
    readonly property string effectiveTotalText: totalText !== "" ? totalText : sizeText
    readonly property int modalWidth: 420
    readonly property int modalHeight: Math.max(120, Math.ceil(rootColumn.implicitHeight))

    function _updaterBin() {
        return Quickshell.env("HOME") + "/.local/bin/aorus/aorus-app-updater";
    }

    function _resetProgress() {
        phase = "downloading";
        percent = -1;
        downloadedText = "";
        totalText = "";
        speedText = "";
        detailText = "";
        errorMessage = "";
        _userCancelled = false;
    }

    function showForApp(id, name, icon, source, target) {
        if (isWorking) {
            if (isInstalling) {
                visible = true;
                minimized = false;
                ToastService.showWarning(I18n.tr("An update is currently being installed"));
                return;
            }
            cancelActiveProcess();
        }

        appId = id || "";
        appName = name || target || "";
        appIcon = icon || "";
        appSource = source || "";
        targetId = target || "";
        currentVersion = "";
        newVersion = "";
        sizeText = "";
        _resetProgress();
        state = "checking";

        minimized = false;
        visible = true;

        checkProc.command = [_updaterBin(), "check", appSource, targetId];
        checkProc.running = true;
    }

    function startUpdate() {
        if (state !== "available" && state !== "error")
            return;
        _resetProgress();
        totalText = sizeText;
        state = "updating";
        phase = "downloading";
        detailText = I18n.tr("Preparing update…");

        updateProc.command = [_updaterBin(), "update", appSource, targetId];
        updateProc.running = true;
    }

    function cancelActiveProcess() {
        _userCancelled = true;
        if (checkProc.running)
            checkProc.running = false;
        if (updateProc.running)
            updateProc.running = false;
    }

    function requestClose() {
        if (isInstalling) {
            ToastService.showWarning(I18n.tr("Installing package — please wait until finished"));
            return;
        }
        cancelActiveProcess();
        state = "idle";
        visible = false;
    }

    objectName: "appUpdateModal"
    surfaceColor: SettingsData.blurEnabled && !DesignSystem.adwaita && !DesignSystem.paper
        ? (Theme.clearGlassSurfaceActive ? Theme.floatingWindowSurface : Theme.withAlpha(DesignSystem.material ? Theme.floatingWindowSurface : DesignSystem.windowBg, SettingsData.glassWindowOpacity ?? 0.80))
        : (DesignSystem.material ? Theme.floatingWindowSurface : DesignSystem.windowBg)
    title: appName !== ""
        ? (state === "updating"
            ? I18n.tr("Updating %1").arg(appName)
            : I18n.tr("Update %1").arg(appName))
        : I18n.tr("Check for Updates")
    minimumSize: Qt.size(modalWidth, modalHeight)
    maximumSize: Qt.size(modalWidth, modalHeight)
    implicitWidth: modalWidth
    implicitHeight: modalHeight
    visible: false

    onClosed: {
        if (!isInstalling) {
            cancelActiveProcess();
            state = "idle";
        }
        visible = false;
    }

    Process {
        id: checkProc
        running: false
        command: []

        property string _stdout: ""
        property string _stderr: ""

        stdout: StdioCollector {
            onStreamFinished: checkProc._stdout = (text || "").trim()
        }

        stderr: StdioCollector {
            onStreamFinished: checkProc._stderr = (text || "").trim()
        }

        onExited: exitCode => {
            if (root._userCancelled) {
                root._userCancelled = false;
                return;
            }
            const raw = checkProc._stdout;
            checkProc._stdout = "";
            const err = checkProc._stderr;
            checkProc._stderr = "";

            if (!raw) {
                root.errorMessage = err || I18n.tr("Could not check for updates.");
                root.state = "error";
                return;
            }
            try {
                const lines = raw.split("\n").filter(l => l.trim().length > 0);
                const data = JSON.parse(lines[lines.length - 1]);
                root.currentVersion = data.currentVersion || "";
                root.newVersion = data.newVersion || "";
                root.sizeText = data.sizeText || "";
                if (data.status === "available") {
                    root.state = "available";
                } else if (data.status === "up_to_date") {
                    root.state = "up_to_date";
                } else {
                    root.errorMessage = data.message || err || I18n.tr("Could not check for updates.");
                    root.state = "error";
                }
            } catch (e) {
                root.errorMessage = err || I18n.tr("Invalid response from updater.");
                root.state = "error";
            }
        }
    }

    Process {
        id: updateProc
        running: false
        command: []

        property bool _receivedDone: false

        stdout: SplitParser {
            onRead: line => {
                const trimmed = (line || "").trim();
                if (!trimmed)
                    return;
                try {
                    const msg = JSON.parse(trimmed);
                    if (msg.event === "progress") {
                        if (msg.phase)
                            root.phase = msg.phase;
                        if (typeof msg.percent === "number")
                            root.percent = msg.percent;
                        if (msg.downloadedText !== undefined && msg.downloadedText !== "")
                            root.downloadedText = msg.downloadedText;
                        if (msg.totalText !== undefined && msg.totalText !== "")
                            root.totalText = msg.totalText;
                        if (msg.speed !== undefined && msg.speed !== "")
                            root.speedText = msg.speed;
                        if (msg.detail !== undefined && msg.detail !== "")
                            root.detailText = msg.detail;
                    } else if (msg.event === "done") {
                        updateProc._receivedDone = true;
                        if (msg.success) {
                            root.percent = 100;
                            root.state = "done";
                            ToastService.showInfo(I18n.tr("Updated: %1").arg(root.appName));
                            AppSearchService.refreshApplications();
                        } else if (msg.cancelled) {
                            if (!root._userCancelled) {
                                root.errorMessage = msg.message || I18n.tr("Update cancelled");
                                root.state = "error";
                            }
                        } else {
                            root.errorMessage = msg.message || I18n.tr("Update failed");
                            root.state = "error";
                        }
                    }
                } catch (e) {
                    // ignore non-JSON lines
                }
            }
        }

        onRunningChanged: {
            if (running)
                _receivedDone = false;
        }

        onExited: exitCode => {
            if (root._userCancelled) {
                root._userCancelled = false;
                return;
            }
            if (!updateProc._receivedDone) {
                if (exitCode === 0) {
                    root.percent = 100;
                    root.state = "done";
                    ToastService.showInfo(I18n.tr("Updated: %1").arg(root.appName));
                    AppSearchService.refreshApplications();
                } else {
                    root.errorMessage = exitCode === 126
                        ? I18n.tr("Authentication cancelled")
                        : I18n.tr("Update failed (exit code %1)").arg(exitCode);
                    root.state = "error";
                }
            }
        }
    }

    Column {
        id: rootColumn
        width: parent.width
        spacing: 0

        DWindowHeader {
            id: titleBar
            width: parent.width
            controls: windowControls
            title: root.title
            closeEnabled: root.canCancelNow
            closeTooltipText: root.isInstalling ? I18n.tr("Installing package…") : ""
            onCloseRequested: root.requestClose()
        }

        Column {
            id: contentColumn
            width: parent.width
            leftPadding: Style.spacingL
            rightPadding: Style.spacingL
            topPadding: titleBar.collapsed ? Style.spacingS : Style.spacingXS
            bottomPadding: Style.spacingL
            spacing: Style.spacingM

            Row {
                width: parent.width - Style.spacingL * 2
                spacing: Style.spacingL

                Item {
                    id: iconWrapper
                    width: 56
                    height: 56
                    anchors.verticalCenter: parent.verticalCenter

                    IconImage {
                        anchors.fill: parent
                        source: {
                            const ic = root.appIcon;
                            if (!ic)
                                return "";
                            if (ic.startsWith("file://") || ic.startsWith("image://"))
                                return ic;
                            if (ic.startsWith("/"))
                                return "file://" + ic;
                            return Quickshell.iconPath(ic, true);
                        }
                        implicitSize: 128
                        backer.sourceSize: Qt.size(128, 128)
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        scale: root.isWorking ? 0.72 : (!root.useCornerBadge && (root.state === "done" || root.state === "up_to_date" || root.state === "error") ? 0.42 : 1.0)
                        opacity: root.isWorking ? 0.68 : (!root.useCornerBadge && (root.state === "done" || root.state === "up_to_date" || root.state === "error") ? 0.0 : 1.0)

                        Behavior on scale {
                            NumberAnimation {
                                duration: 220
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    DSpinner {
                        anchors.centerIn: parent
                        size: 56
                        strokeWidth: 3
                        color: Style.primary
                        visible: root.isWorking
                        running: visible
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: DesignSystem.pillControls ? 22 : DesignSystem.cardRadius
                        color: root.state === "error" ? Style.errorContainer : (DesignSystem.material ? Style.primaryContainer : DesignSystem.accentColor)
                        border.color: DesignSystem.paper ? DesignSystem.borderStrong : "transparent"
                        border.width: DesignSystem.paper ? DesignSystem.borderWidth : 0
                        visible: !root.useCornerBadge && opacity > 0.01
                        opacity: (!root.useCornerBadge && (root.state === "done" || root.state === "up_to_date" || root.state === "error")) ? 1.0 : 0.0
                        scale: (root.state === "done" || root.state === "up_to_date" || root.state === "error") ? 1.0 : 0.5

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutBack
                            }
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: root.state === "error" ? "error" : "check"
                            size: 24
                            color: root.state === "error" ? Style.onErrorContainer : (DesignSystem.material ? Style.onPrimaryContainer : DesignSystem.onAccentColor)
                        }
                    }

                    // Tahoe & Adwaita: keep the app icon visible and attach a crisp corner status badge
                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: -3
                        anchors.bottomMargin: -3
                        width: 22
                        height: 22
                        radius: 11
                        color: root.state === "error" ? Style.error : Theme.success
                        border.color: DesignSystem.windowBg
                        border.width: 2
                        visible: root.useCornerBadge && opacity > 0.01
                        opacity: (root.useCornerBadge && (root.state === "done" || root.state === "up_to_date" || root.state === "error")) ? 1.0 : 0.0
                        scale: (root.state === "done" || root.state === "up_to_date" || root.state === "error") ? 1.0 : 0.5

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutBack
                            }
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: root.state === "error" ? "close" : "check"
                            size: 13
                            color: "#ffffff"
                        }
                    }
                }

                Column {
                    width: parent.width - iconWrapper.width - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.spacingXS

                    StyledText {
                        width: parent.width
                        text: {
                            if (root.state === "checking")
                                return I18n.tr("Checking %1…").arg(root.appName);
                            if (root.state === "up_to_date")
                                return I18n.tr("%1 is up to date").arg(root.appName);
                            if (root.state === "available")
                                return I18n.tr("Update available for %1").arg(root.appName);
                            if (root.state === "updating") {
                                if (root.phase === "installing")
                                    return I18n.tr("Installing %1…").arg(root.appName);
                                if (root.phase === "building")
                                    return I18n.tr("Building %1…").arg(root.appName);
                                return I18n.tr("Downloading %1…").arg(root.appName);
                            }
                            if (root.state === "done")
                                return I18n.tr("Updated %1").arg(root.appName);
                            if (root.state === "error")
                                return I18n.tr("Update failed");
                            return root.appName;
                        }
                        textFormat: Text.PlainText
                        font.pixelSize: (root.isTahoe || root.isAdwaita) ? DesignSystem.fontSizeHeader : Style.fontSizeLarge
                        font.weight: root.isTahoe ? Font.DemiBold : DesignSystem.headerFontWeight
                        color: DesignSystem.textColor
                        wrapMode: Text.Wrap
                    }

                    StyledText {
                        width: parent.width
                        text: {
                            if (root.state === "checking")
                                return I18n.tr("Looking for a newer version…");
                            if (root.state === "up_to_date") {
                                return root.currentVersion !== ""
                                    ? I18n.tr("Version %1 is the latest version.").arg(root.currentVersion)
                                    : I18n.tr("No newer version was found.");
                            }
                            if (root.state === "available") {
                                const ver = (root.currentVersion && root.newVersion)
                                    ? (root.currentVersion + " → " + root.newVersion)
                                    : (root.newVersion || I18n.tr("New version available"));
                                return root.sizeText !== "" ? (ver + " • " + root.sizeText) : ver;
                            }
                            if (root.state === "updating") {
                                if (root.phase === "installing")
                                    return I18n.tr("Applying package changes. Please wait…");
                                if (root.phase === "building")
                                    return root.detailText || I18n.tr("Compiling package…");
                                if (root.currentVersion && root.newVersion)
                                    return root.currentVersion + " → " + root.newVersion;
                                if (root.newVersion)
                                    return I18n.tr("Version %1").arg(root.newVersion);
                                return root.detailText || I18n.tr("Downloading update…");
                            }
                            if (root.state === "done") {
                                return root.newVersion !== ""
                                    ? I18n.tr("Updated to version %1.").arg(root.newVersion)
                                    : I18n.tr("The update has been installed.");
                            }
                            if (root.state === "error")
                                return root.errorMessage || I18n.tr("An error occurred.");
                            return "";
                        }
                        textFormat: Text.PlainText
                        font.pixelSize: (root.isTahoe || root.isAdwaita) ? DesignSystem.fontSizeBody : Style.fontSizeMedium
                        color: (root.isTahoe || root.isAdwaita) ? DesignSystem.textMuted : Style.onSurfaceVariant
                        wrapMode: Text.Wrap
                    }
                }
            }

            // Progress section (visible while checking / updating / done)
            Column {
                id: progressSection
                width: parent.width - Style.spacingL * 2
                spacing: Style.spacingXS
                visible: root.isWorking || root.state === "done"

                Rectangle {
                    id: progressTrack
                    width: parent.width
                    height: (root.isTahoe || root.isAdwaita) ? 5 : (DesignSystem.material ? 6 : Math.max(6, DesignSystem.sliderTrackHeight))
                    radius: (DesignSystem.pillControls || root.isAdwaita) ? height / 2 : DesignSystem.badgeRadius
                    color: DesignSystem.material ? Style.onSurface_12 : DesignSystem.controlFill
                    border.color: DesignSystem.paper ? DesignSystem.borderStrong : "transparent"
                    border.width: DesignSystem.paper ? 1 : 0
                    clip: true

                    readonly property bool determinate: root.state === "done" || (root.state === "updating" && root.phase === "downloading" && root.percent >= 0)

                    onDeterminateChanged: {
                        if (determinate)
                            progressBar.x = 0;
                    }

                    Rectangle {
                        id: progressBar
                        height: parent.height
                        radius: parent.radius
                        width: progressTrack.determinate
                            ? (root.state === "done" ? parent.width : parent.width * Math.max(0.02, Math.min(1.0, root.percent / 100.0)))
                            : parent.width * 0.36
                        color: DesignSystem.accentColor

                        Behavior on width {
                            NumberAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }

                        SequentialAnimation on x {
                            loops: Animation.Infinite
                            running: progressSection.visible && !progressTrack.determinate && progressTrack.width > 0

                            NumberAnimation {
                                from: -progressTrack.width * 0.36
                                to: progressTrack.width
                                duration: 1100
                                easing.type: Easing.InOutQuad
                            }
                        }
                    }
                }

                Item {
                    id: progressMetaRow
                    width: parent.width
                    height: Math.max(progressLeftText.implicitHeight, progressRightText.implicitHeight)
                    visible: root.state === "updating" && root.phase === "downloading"

                    StyledText {
                        id: progressLeftText
                        anchors.left: parent.left
                        anchors.right: progressRightText.left
                        anchors.rightMargin: Style.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            if (root.downloadedText && root.effectiveTotalText)
                                return root.downloadedText + " / " + root.effectiveTotalText;
                            if (root.downloadedText)
                                return root.downloadedText;
                            if (root.effectiveTotalText)
                                return I18n.tr("Download size: %1").arg(root.effectiveTotalText);
                            return root.detailText || I18n.tr("Connecting…");
                        }
                        textFormat: Text.PlainText
                        font.pixelSize: Style.fontSizeSmall
                        font.features: ({ "tnum": 1 })
                        color: Style.onSurfaceVariant
                        elide: Text.ElideRight
                    }

                    StyledText {
                        id: progressRightText
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            const parts = [];
                            if (root.speedText)
                                parts.push(root.speedText);
                            if (root.percent >= 0)
                                parts.push(root.percent + "%");
                            return parts.join(" • ");
                        }
                        textFormat: Text.PlainText
                        font.pixelSize: Style.fontSizeSmall
                        font.weight: Font.Medium
                        font.features: ({ "tnum": 1 })
                        color: Style.onSurface
                    }
                }
            }

            // Action buttons
            Item {
                width: parent.width - Style.spacingL * 2
                height: buttonRow.implicitHeight

                Row {
                    id: buttonRow
                    width: root.isTahoe ? implicitWidth : parent.width
                    anchors.right: root.isTahoe ? parent.right : undefined
                    spacing: Style.spacingS

                    DButton {
                        visible: root.state === "updating" && windowControls.canMinimize
                        width: root.isTahoe ? implicitWidth : (parent.width - parent.spacing) / 2
                        minimumWidth: root.isTahoe ? 88 : Style.buttonMinWidth
                        text: I18n.tr("Minimize")
                        variant: "tonal"
                        onClicked: windowControls.tryMinimize()
                    }

                    DButton {
                        visible: root.state === "available" || root.state === "error"
                        width: root.isTahoe ? implicitWidth : (parent.width - parent.spacing) / 2
                        minimumWidth: root.isTahoe ? 88 : Style.buttonMinWidth
                        text: I18n.tr("Close")
                        variant: "tonal"
                        onClicked: root.requestClose()
                    }

                    DButton {
                        visible: root.state === "available"
                        width: root.isTahoe ? implicitWidth : (parent.width - parent.spacing) / 2
                        minimumWidth: root.isTahoe ? 88 : Style.buttonMinWidth
                        text: I18n.tr("Update")
                        variant: "filled"
                        onClicked: root.startUpdate()
                    }

                    DButton {
                        visible: root.state === "error"
                        width: root.isTahoe ? implicitWidth : (parent.width - parent.spacing) / 2
                        minimumWidth: root.isTahoe ? 88 : Style.buttonMinWidth
                        text: I18n.tr("Retry")
                        variant: "filled"
                        onClicked: root.showForApp(root.appId, root.appName, root.appIcon, root.appSource, root.targetId)
                    }

                    DButton {
                        visible: root.state === "checking" || root.state === "updating"
                        width: root.isTahoe
                            ? implicitWidth
                            : ((root.state === "updating" && windowControls.canMinimize)
                                ? (parent.width - parent.spacing) / 2
                                : parent.width)
                        minimumWidth: root.isTahoe ? 88 : Style.buttonMinWidth
                        text: root.isInstalling ? I18n.tr("Installing…") : I18n.tr("Cancel")
                        variant: "tonal"
                        danger: !root.isInstalling
                        enabled: !root.isInstalling
                        onClicked: root.requestClose()
                    }

                    DButton {
                        visible: root.state === "up_to_date" || root.state === "done"
                        width: root.isTahoe ? implicitWidth : parent.width
                        minimumWidth: root.isTahoe ? 88 : Style.buttonMinWidth
                        text: I18n.tr("Close")
                        variant: (root.isTahoe || root.isAdwaita) ? "tonal" : "filled"
                        onClicked: root.requestClose()
                    }
                }
            }
        }
    }

    FloatingWindowControls {
        id: windowControls
        targetWindow: root
    }
}
