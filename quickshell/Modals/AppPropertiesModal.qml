import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets
import qs.Widgets

DFloatingWindow {
    id: root

    // Match DMS Settings window surface (Liquid Glass / translucent blur on Tahoe/Material, solid on Adwaita/Paper)
    surfaceColor: SettingsData.blurEnabled && !DesignSystem.adwaita && !DesignSystem.paper
        ? (Theme.clearGlassSurfaceActive ? Theme.floatingWindowSurface : Theme.withAlpha(DesignSystem.material ? Theme.floatingWindowSurface : DesignSystem.windowBg, SettingsData.glassWindowOpacity ?? 0.80))
        : (DesignSystem.material ? Theme.floatingWindowSurface : DesignSystem.windowBg)

    property string appId: ""
    property string appName: ""
    property string appIcon: ""
    property string appSource: ""
    property string targetId: ""

    // States: "idle" | "loading" | "ready" | "saving" | "error"
    property string state: "idle"
    property string errorMessage: ""
    property int activeTab: 0

    // Loaded metadata
    property string desktopId: ""
    property string desktopPath: ""
    property string systemDesktopPath: ""
    property bool isUserFile: false
    property bool isUserOverride: false
    property bool canReset: false
    property string packageName: ""
    property string version: ""
    property string targetPath: ""
    property string targetSizeText: ""
    property string rawText: ""

    // Original field values (for dirty tracking & Discard)
    property string origName: ""
    property string origComment: ""
    property string origIcon: ""
    property string origExec: ""
    property string origTryExec: ""
    property string origPath: ""
    property string origCategories: ""
    property string origStartupWMClass: ""
    property bool origTerminal: false
    property bool origStartupNotify: false
    property bool origNoDisplay: false

    // Editable toggle states
    property bool editTerminal: false
    property bool editStartupNotify: false
    property bool editNoDisplay: false

    readonly property bool isTahoe: DesignSystem.tahoe
    readonly property bool isBusy: state === "loading" || state === "saving"
    readonly property bool isDirty: state === "ready" && (
        nameRow.value.trim() !== origName
        || commentRow.value.trim() !== origComment
        || iconRow.value.trim() !== origIcon
        || execRow.value.trim() !== origExec
        || pathRow.value.trim() !== origPath
        || categoriesRow.value.trim() !== origCategories
        || wmClassRow.value.trim() !== origStartupWMClass
        || editTerminal !== origTerminal
        || editStartupNotify !== origStartupNotify
        || editNoDisplay !== origNoDisplay
    )
    readonly property bool isValid: nameRow.value.trim().length > 0 && execRow.value.trim().length > 0
    readonly property string effectiveIcon: iconRow.value.trim() !== "" ? iconRow.value.trim() : appIcon
    readonly property string effectiveName: nameRow.value.trim() !== "" ? nameRow.value.trim() : appName

    readonly property string sourceLabel: {
        switch (appSource) {
        case "pacman-repo":
            return I18n.tr("Pacman Repo");
        case "aur":
            return I18n.tr("AUR");
        case "pacman-local":
        case "rpm-local":
            return I18n.tr("Local Package");
        case "rpm-repo":
            return I18n.tr("RPM Repo");
        case "copr":
            return I18n.tr("COPR");
        case "flatpak":
            return I18n.tr("Flatpak");
        case "appimage":
            return I18n.tr("AppImage");
        case "waydroid":
            return I18n.tr("Waydroid");
        case "snap":
            return I18n.tr("Snap");
        case "nix":
            return I18n.tr("Nix");
        case "custom":
            return I18n.tr("Custom");
        default:
            return appSource !== "" ? appSource : I18n.tr("Application");
        }
    }

    function _helperBin() {
        return Quickshell.env("HOME") + "/.local/bin/aorus/aorus-app-properties";
    }

    function _parentDir(filePath) {
        if (!filePath)
            return "";
        const idx = filePath.lastIndexOf("/");
        return idx > 0 ? filePath.slice(0, idx) : "/";
    }

    function _applyLoadedData(data) {
        desktopId = data.desktopId || "";
        desktopPath = data.desktopPath || "";
        systemDesktopPath = data.systemDesktopPath || "";
        isUserFile = !!data.isUserFile;
        isUserOverride = !!data.isUserOverride;
        canReset = !!data.canReset;
        packageName = data.packageName || "";
        version = data.version || "";
        targetPath = data.targetPath || "";
        targetSizeText = data.targetSizeText || "";
        rawText = data.rawText || "";

        origName = data.name || appName || "";
        origComment = data.comment || "";
        origIcon = data.icon || appIcon || "";
        origExec = data.exec || "";
        origTryExec = data.tryExec || "";
        origPath = data.path || "";
        origCategories = data.categories || "";
        origStartupWMClass = data.startupWMClass || "";
        origTerminal = !!data.terminal;
        origStartupNotify = !!data.startupNotify;
        origNoDisplay = !!data.noDisplay;

        _resetFieldsToOriginal();
    }

    function _resetFieldsToOriginal() {
        nameRow.value = origName;
        commentRow.value = origComment;
        iconRow.value = origIcon;
        execRow.value = origExec;
        pathRow.value = origPath;
        categoriesRow.value = origCategories;
        wmClassRow.value = origStartupWMClass;
        editTerminal = origTerminal;
        editStartupNotify = origStartupNotify;
        editNoDisplay = origNoDisplay;
    }

    function showForApp(id, name, icon, source, target) {
        appId = id || "";
        appName = name || id || "";
        appIcon = icon || "";
        appSource = source || "";
        targetId = target || "";
        errorMessage = "";
        activeTab = 0;
        scrollArea.contentY = 0;
        state = "loading";

        minimized = false;
        visible = true;

        readProc.running = false;
        readProc.command = [_helperBin(), "read", appId, appSource, targetId];
        readProc.running = true;
    }

    function reloadCurrent() {
        if (!appId)
            return;
        state = "loading";
        readProc.running = false;
        readProc.command = [_helperBin(), "read", appId, appSource, targetId];
        readProc.running = true;
    }

    function saveChanges() {
        if (isBusy || !isValid)
            return;
        const payload = {
            name: nameRow.value.trim(),
            comment: commentRow.value.trim(),
            icon: iconRow.value.trim(),
            exec: execRow.value.trim(),
            path: pathRow.value.trim(),
            categories: categoriesRow.value.trim(),
            startupWMClass: wmClassRow.value.trim(),
            terminal: editTerminal,
            startupNotify: editStartupNotify,
            noDisplay: editNoDisplay
        };
        if (execRow.value.trim() !== origExec && origTryExec !== "") {
            payload.tryExec = "";
        }

        state = "saving";
        saveProc.running = false;
        saveProc.command = [_helperBin(), "save", appId, JSON.stringify(payload)];
        saveProc.running = true;
    }

    function resetOverride() {
        if (isBusy || !canReset)
            return;
        state = "saving";
        resetProc.running = false;
        resetProc.command = [_helperBin(), "reset", appId];
        resetProc.running = true;
    }

    function openExternally(pathToOpen) {
        if (!pathToOpen)
            return;
        openProc.running = false;
        openProc.command = ["xdg-open", pathToOpen];
        openProc.running = true;
    }

    function copyText(textToCopy, label) {
        if (!textToCopy)
            return;
        copyProc.running = false;
        copyProc.command = ["wl-copy", textToCopy];
        copyProc.running = true;
        ToastService.showInfo(I18n.tr("Copied %1").arg(label || textToCopy));
    }

    function requestClose() {
        if (isBusy)
            return;
        visible = false;
    }

    objectName: "appPropertiesModal"
    title: effectiveName !== ""
        ? I18n.tr("%1 Properties").arg(effectiveName)
        : I18n.tr("Application Properties")
    minimumSize: Qt.size(500, 540)
    maximumSize: Qt.size(760, 860)
    implicitWidth: 560
    implicitHeight: 620
    visible: false

    // Native SettingsRow with sleek right-aligned inline input (matches DMS Settings / Tahoe rows)
    component PropertyFieldRow: SettingsRow {
        id: fieldRow

        property alias value: input.text
        property alias placeholderText: input.placeholderText
        property alias showClearButton: input.showClearButton
        property bool isError: false
        property string errorText: ""
        property bool monospace: false

        subtitle: isError ? errorText : ""
        subtitleColor: Theme.error
        paddingV: Theme.spacingM

        DTextField {
            id: input
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(310, Math.max(200, Math.round(fieldRow.width * 0.56)))
            outlined: false
            expressive: false
            fieldHeight: Theme.buttonHeightS
            topPadding: 4
            bottomPadding: 4
            cornerRadius: DesignSystem.material ? Theme.cornerRadiusS : DesignSystem.fieldRadius
            backgroundColor: DesignSystem.material
                ? SettingsMetrics.controlColor
                : DesignSystem.fieldBg
            normalBorderColor: DesignSystem.material
                ? Theme.outlineVariant
                : (DesignSystem.paper ? DesignSystem.borderStrong : (root.isTahoe && DesignSystem.tahoeTinted ? Theme.macGlassBorderColor : DesignSystem.borderColor))
            focusedBorderColor: DesignSystem.focusedBorderColor
            borderWidth: DesignSystem.material ? 1 : DesignSystem.borderWidth
            focusedBorderWidth: DesignSystem.focusedBorderWidth
            isError: fieldRow.isError
            font.family: fieldRow.monospace ? "monospace" : Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            Accessible.name: fieldRow.title
        }
    }

    onClosed: {
        visible = false;
    }

    onActiveTabChanged: {
        scrollArea.contentY = 0;
    }

    Process {
        id: readProc
        running: false
        command: []

        property string _stdout: ""
        property string _stderr: ""

        stdout: StdioCollector {
            onStreamFinished: readProc._stdout = (text || "").trim()
        }

        stderr: StdioCollector {
            onStreamFinished: readProc._stderr = (text || "").trim()
        }

        onExited: exitCode => {
            const raw = readProc._stdout;
            readProc._stdout = "";
            const err = readProc._stderr;
            readProc._stderr = "";

            if (exitCode !== 0 || !raw) {
                root.errorMessage = err || I18n.tr("Could not read desktop entry.");
                root.state = "error";
                return;
            }
            try {
                const data = JSON.parse(raw);
                if (!data.found) {
                    root.errorMessage = data.error || I18n.tr("Desktop entry file not found.");
                    root.state = "error";
                    return;
                }
                root._applyLoadedData(data);
                root.state = "ready";
            } catch (e) {
                root.errorMessage = err || I18n.tr("Failed to parse desktop entry metadata.");
                root.state = "error";
            }
        }
    }

    Process {
        id: saveProc
        running: false
        command: []

        property string _stdout: ""
        property string _stderr: ""

        stdout: StdioCollector {
            onStreamFinished: saveProc._stdout = (text || "").trim()
        }

        stderr: StdioCollector {
            onStreamFinished: saveProc._stderr = (text || "").trim()
        }

        onExited: exitCode => {
            const err = saveProc._stderr;
            saveProc._stdout = "";
            saveProc._stderr = "";

            if (exitCode === 0) {
                ToastService.showInfo(I18n.tr("Saved properties for %1").arg(root.effectiveName));
                AppSearchService.refreshApplications();
                root.reloadCurrent();
            } else {
                root.state = "ready";
                ToastService.showError(I18n.tr("Failed to save properties"), err);
            }
        }
    }

    Process {
        id: resetProc
        running: false
        command: []

        property string _stderr: ""

        stderr: StdioCollector {
            onStreamFinished: resetProc._stderr = (text || "").trim()
        }

        onExited: exitCode => {
            const err = resetProc._stderr;
            resetProc._stderr = "";

            if (exitCode === 0) {
                ToastService.showInfo(I18n.tr("Reset %1 to system default").arg(root.appName));
                AppSearchService.refreshApplications();
                root.reloadCurrent();
            } else {
                root.state = "ready";
                ToastService.showError(I18n.tr("Failed to reset properties"), err);
            }
        }
    }

    Process {
        id: openProc
        running: false
        command: []
    }

    Process {
        id: copyProc
        running: false
        command: []
    }

    FocusScope {
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.requestClose();
                event.accepted = true;
            } else if (event.key === Qt.Key_S && (event.modifiers & Qt.ControlModifier)) {
                if (!root.isBusy && root.isDirty && root.isValid)
                    root.saveChanges();
                event.accepted = true;
            }
        }

        DWindowHeader {
            id: titleBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            controls: windowControls
            title: root.title
            titleFontSize: SettingsMetrics.headerTitleSize
            titleWeight: SettingsMetrics.headerTitleWeight
            titleAlignment: SettingsMetrics.headerTitleAlignment
            verticalPadding: SettingsMetrics.headerVerticalPadding
            closeEnabled: !root.isBusy
            onCloseRequested: root.requestClose()

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: DesignSystem.dividerWidth
                visible: DesignSystem.adwaita || DesignSystem.paper
                color: DesignSystem.dividerColor
            }
        }

        // Clean App Header (blends directly into the window surface — no double-bordered box)
        Item {
            id: heroHeader
            anchors.top: titleBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.spacingXL
            anchors.rightMargin: Theme.spacingXL
            anchors.topMargin: titleBar.collapsed ? Theme.spacingS : Theme.spacingXS
            height: heroRow.implicitHeight

            Row {
                id: heroRow
                width: parent.width
                spacing: Theme.spacingM

                IconImage {
                    id: appIconPreview
                    width: 48
                    height: 48
                    anchors.verticalCenter: parent.verticalCenter
                    source: {
                        const ic = root.effectiveIcon;
                        if (!ic)
                            return "";
                        if (ic.startsWith("file://") || ic.startsWith("image://"))
                            return ic;
                        if (ic.startsWith("/"))
                            return "file://" + ic;
                        return Quickshell.iconPath(ic, true);
                    }
                    implicitSize: 96
                    backer.sourceSize: Qt.size(96, 96)
                    smooth: true
                    mipmap: true
                    asynchronous: true
                }

                Column {
                    width: parent.width - appIconPreview.width - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingXS

                    StyledText {
                        width: parent.width
                        text: root.effectiveName || I18n.tr("Application")
                        textFormat: Text.PlainText
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: DesignSystem.headerFontWeight
                        color: DesignSystem.textColor
                        elide: Text.ElideRight
                    }

                    Flow {
                        width: parent.width
                        spacing: Theme.spacingXS

                        Rectangle {
                            width: sourceBadgeText.implicitWidth + 14
                            height: 22
                            radius: DesignSystem.material ? height / 2 : DesignSystem.badgeRadius
                            color: root.isTahoe
                                ? Theme.withAlpha(DesignSystem.accentColor, 0.15)
                                : (DesignSystem.material ? Style.secondaryContainer : DesignSystem.controlFill)
                            border.color: DesignSystem.paper ? DesignSystem.borderStrong : "transparent"
                            border.width: DesignSystem.paper ? 1 : 0

                            StyledText {
                                id: sourceBadgeText
                                anchors.centerIn: parent
                                text: root.sourceLabel
                                textFormat: Text.PlainText
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: DesignSystem.controlFontWeight
                                color: root.isTahoe ? DesignSystem.accentColor : (DesignSystem.material ? Style.onSecondaryContainer : DesignSystem.textColor)
                            }
                        }

                        Rectangle {
                            visible: root.state === "ready"
                            width: scopeBadgeText.implicitWidth + 14
                            height: 22
                            radius: DesignSystem.material ? height / 2 : DesignSystem.badgeRadius
                            color: root.isUserOverride
                                ? (DesignSystem.material ? Style.tertiaryContainer : Theme.withAlpha(Theme.tertiary, 0.16))
                                : (DesignSystem.material ? Theme.surfaceContainerHighest : DesignSystem.controlFill)
                            border.color: DesignSystem.paper ? DesignSystem.borderStrong : "transparent"
                            border.width: DesignSystem.paper ? 1 : 0

                            StyledText {
                                id: scopeBadgeText
                                anchors.centerIn: parent
                                text: root.isUserOverride
                                    ? I18n.tr("User Override")
                                    : (root.isUserFile ? I18n.tr("User Entry") : I18n.tr("System Entry"))
                                textFormat: Text.PlainText
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: DesignSystem.controlFontWeight
                                color: root.isUserOverride
                                    ? (DesignSystem.material ? Style.onTertiaryContainer : Theme.tertiary)
                                    : (DesignSystem.material ? Theme.surfaceVariantText : DesignSystem.textMuted)
                            }
                        }

                        StyledText {
                            visible: root.version !== ""
                            height: 22
                            verticalAlignment: Text.AlignVCenter
                            text: "v" + root.version
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }
        }

        // Single-row native segmented control (Tahoe Liquid Glass pill / Material 3 pill group)
        DButtonGroup {
            id: tabSegmented
            anchors.top: heroHeader.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.spacingXL
            anchors.rightMargin: Theme.spacingXL
            anchors.topMargin: Theme.spacingM
            fillWidth: true
            size: "small"
            buttonHeight: Theme.buttonHeightS
            checkEnabled: false
            arrowKeysSelect: true
            currentIndex: root.activeTab
            model: [
                { text: I18n.tr("General"), icon: "info" },
                { text: I18n.tr("Execution"), icon: "terminal" },
                { text: I18n.tr("Raw"), icon: "description" }
            ]
            onSelectionChanged: (index, selected) => {
                if (selected)
                    root.activeTab = index;
            }
        }

        // Main Scrollable Body
        Item {
            id: bodyContainer
            anchors.top: tabSegmented.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: footerBar.top
            anchors.topMargin: Theme.spacingM
            anchors.leftMargin: Theme.spacingXL
            anchors.rightMargin: Theme.spacingXL
            anchors.bottomMargin: Theme.spacingS

            // Loading state
            Column {
                anchors.centerIn: parent
                spacing: Theme.spacingM
                visible: root.state === "loading"

                DSpinner {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 34
                    strokeWidth: 3
                    color: Theme.primary
                    running: visible
                }

                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.tr("Loading desktop entry…")
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            // Error state
            Column {
                anchors.centerIn: parent
                width: parent.width - Theme.spacingL
                spacing: Theme.spacingS
                visible: root.state === "error"

                DIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "error"
                    size: 36
                    color: Theme.error
                }

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.errorMessage || I18n.tr("Could not load application properties.")
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    wrapMode: Text.Wrap
                }
            }

            // Ready content
            DFlickable {
                id: scrollArea
                anchors.fill: parent
                clip: true
                visible: root.state === "ready" || root.state === "saving"
                contentWidth: width
                contentHeight: tabStack.implicitHeight + Theme.spacingM
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: tabStack
                    width: scrollArea.width
                    spacing: SettingsMetrics.cardGap

                    // =====================================================
                    // TAB 0: General (Appearance Card + Details Card)
                    // =====================================================
                    Column {
                        width: parent.width
                        spacing: SettingsMetrics.cardGap
                        visible: root.activeTab === 0

                        SettingsCard {
                            title: I18n.tr("Appearance & Description")

                            PropertyFieldRow {
                                id: nameRow
                                title: I18n.tr("Name")
                                placeholderText: I18n.tr("Application name")
                                isError: root.state === "ready" && value.trim().length === 0
                                errorText: I18n.tr("Name is required")
                            }

                            PropertyFieldRow {
                                id: iconRow
                                title: I18n.tr("Icon")
                                placeholderText: "application-x-executable"
                                showClearButton: true
                            }

                            PropertyFieldRow {
                                id: commentRow
                                title: I18n.tr("Comment")
                                placeholderText: I18n.tr("Short description")
                                showClearButton: true
                            }
                        }

                        SettingsCard {
                            title: I18n.tr("Details")
                            visible: root.packageName !== "" || root.desktopPath !== "" || root.targetPath !== ""

                            SettingsRow {
                                visible: root.packageName !== ""
                                title: I18n.tr("Package / App ID")
                                subtitle: root.version !== "" ? (root.packageName + " (" + root.version + ")") : root.packageName
                                iconName: "inventory_2"
                            }

                            SettingsRow {
                                visible: root.desktopPath !== ""
                                title: I18n.tr("Desktop File")
                                subtitle: root.desktopPath
                                iconName: "description"

                                DIconButton {
                                    iconName: "folder_open"
                                    variant: "standard"
                                    size: "s"
                                    tooltipText: I18n.tr("Open Folder")
                                    Accessible.name: I18n.tr("Open Folder")
                                    onClicked: root.openExternally(root._parentDir(root.desktopPath))
                                }

                                DIconButton {
                                    iconName: "content_copy"
                                    variant: "standard"
                                    size: "s"
                                    tooltipText: I18n.tr("Copy Path")
                                    Accessible.name: I18n.tr("Copy Path")
                                    onClicked: root.copyText(root.desktopPath, I18n.tr("desktop path"))
                                }
                            }

                            SettingsRow {
                                visible: root.targetPath !== ""
                                title: root.targetSizeText !== ""
                                    ? I18n.tr("Target Executable (%1)").arg(root.targetSizeText)
                                    : I18n.tr("Target Executable")
                                subtitle: root.targetPath
                                iconName: "terminal"

                                DIconButton {
                                    iconName: "folder_open"
                                    variant: "standard"
                                    size: "s"
                                    tooltipText: I18n.tr("Open Folder")
                                    Accessible.name: I18n.tr("Open Folder")
                                    onClicked: root.openExternally(root._parentDir(root.targetPath))
                                }

                                DIconButton {
                                    iconName: "content_copy"
                                    variant: "standard"
                                    size: "s"
                                    tooltipText: I18n.tr("Copy Path")
                                    Accessible.name: I18n.tr("Copy Path")
                                    onClicked: root.copyText(root.targetPath, I18n.tr("executable path"))
                                }
                            }
                        }
                    }

                    // =====================================================
                    // TAB 1: Execution (Launch Card + Behavior Toggles Card)
                    // =====================================================
                    Column {
                        width: parent.width
                        spacing: SettingsMetrics.cardGap
                        visible: root.activeTab === 1

                        SettingsCard {
                            title: I18n.tr("Launch Configuration")

                            PropertyFieldRow {
                                id: execRow
                                title: I18n.tr("Command")
                                placeholderText: "/usr/bin/app %U"
                                monospace: true
                                isError: root.state === "ready" && value.trim().length === 0
                                errorText: I18n.tr("Command is required")
                            }

                            PropertyFieldRow {
                                id: pathRow
                                title: I18n.tr("Working directory")
                                placeholderText: Quickshell.env("HOME") || "/home"
                                showClearButton: true
                            }

                            PropertyFieldRow {
                                id: categoriesRow
                                title: I18n.tr("Categories")
                                placeholderText: "Utility;Development;"
                                showClearButton: true
                            }

                            PropertyFieldRow {
                                id: wmClassRow
                                title: I18n.tr("Window class")
                                placeholderText: I18n.tr("Optional StartupWMClass")
                                showClearButton: true
                            }
                        }

                        SettingsCard {
                            title: I18n.tr("Behavior")

                            SettingsToggleRow {
                                text: I18n.tr("Run in terminal")
                                description: I18n.tr("Launch command inside the default terminal emulator")
                                checked: root.editTerminal
                                onToggled: checked => root.editTerminal = checked
                            }

                            SettingsToggleRow {
                                text: I18n.tr("Startup notification")
                                description: I18n.tr("Notify compositor while the application is starting")
                                checked: root.editStartupNotify
                                onToggled: checked => root.editStartupNotify = checked
                            }

                            SettingsToggleRow {
                                text: I18n.tr("Hide from launcher")
                                description: I18n.tr("Keep desktop entry installed but hidden from app menus (NoDisplay)")
                                checked: root.editNoDisplay
                                onToggled: checked => root.editNoDisplay = checked
                            }
                        }
                    }

                    // =====================================================
                    // TAB 2: Raw .desktop
                    // =====================================================
                    Column {
                        width: parent.width
                        spacing: SettingsMetrics.cardGap
                        visible: root.activeTab === 2

                        SettingsCard {
                            title: I18n.tr("Desktop Entry File")
                            headerActions: [
                                DButton {
                                    text: I18n.tr("Open in Editor")
                                    iconName: "open_in_new"
                                    variant: "tonal"
                                    buttonHeight: Theme.buttonHeightXS
                                    enabled: root.desktopPath !== ""
                                    onClicked: root.openExternally(root.desktopPath)
                                },
                                DButton {
                                    text: I18n.tr("Copy Raw")
                                    iconName: "content_copy"
                                    variant: "tonal"
                                    buttonHeight: Theme.buttonHeightXS
                                    enabled: root.rawText !== ""
                                    onClicked: root.copyText(root.rawText, I18n.tr(".desktop content"))
                                }
                            ]

                            Item {
                                width: parent.width
                                height: Math.max(240, rawTextView.implicitHeight)

                                TextEdit {
                                    id: rawTextView
                                    width: parent.width
                                    readOnly: true
                                    selectByMouse: true
                                    text: root.rawText
                                    textFormat: TextEdit.PlainText
                                    wrapMode: TextEdit.WrapAnywhere
                                    color: Theme.surfaceText
                                    font.family: "monospace"
                                    font.pixelSize: Theme.fontSizeSmall - 1
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom Footer Bar
        Rectangle {
            id: footerBar
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 60
            color: "transparent"

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Theme.dividerWidth
                color: SettingsMetrics.groupDividerColor
            }

            Row {
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingXL
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS

                DButton {
                    visible: root.canReset
                    text: I18n.tr("Reset")
                    iconName: "restart_alt"
                    variant: "tonal"
                    danger: true
                    buttonHeight: Theme.buttonHeightS
                    enabled: !root.isBusy
                    onClicked: root.resetOverride()
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingXL
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS

                DButton {
                    text: root.isDirty ? I18n.tr("Discard") : I18n.tr("Close")
                    variant: "tonal"
                    buttonHeight: Theme.buttonHeightS
                    enabled: !root.isBusy
                    onClicked: {
                        if (root.isDirty)
                            root._resetFieldsToOriginal();
                        else
                            root.requestClose();
                    }
                }

                DButton {
                    text: root.state === "saving" ? I18n.tr("Saving…") : I18n.tr("Save")
                    iconName: "check"
                    variant: "filled"
                    buttonHeight: Theme.buttonHeightS
                    enabled: !root.isBusy && root.isDirty && root.isValid
                    onClicked: root.saveChanges()
                }
            }
        }
    }

    FloatingWindowControls {
        id: windowControls
        targetWindow: root
    }
}
