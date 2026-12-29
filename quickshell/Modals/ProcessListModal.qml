import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import qs.Common
import qs.Modules.ProcessList
import qs.Services
import qs.DCommon.Widgets
import qs.DCommon.Common as DCommon
import qs.Widgets
import "../Modules/ProcessList/ProcessColumns.js" as ProcessColumns

DFloatingWindow {
    id: processListModal
    surfaceColor: SystemMonitorStyle.windowBg
    readonly property var log: Log.scoped("ProcessListModal")

    property int currentTab: 0
    property string searchText: ""
    property string expandedPid: ""
    property string performanceKey: "cpu"
    property var processColumns: ProcessColumns.DEFAULT_COLUMNS
    property bool shouldHaveFocus: visible
    readonly property alias modalFocusScope: contentFocusScope
    property alias shouldBeVisible: processListModal.visible

    readonly property var tabModel: [
        { text: I18n.tr("Processes"), icon: "list_alt" },
        { text: I18n.tr("Performance"), icon: "monitoring" },
        { text: I18n.tr("Disks", "process list window tab name"), icon: "storage" },
        { text: I18n.tr("System", "noun, tab name, process filter and app category"), icon: "computer" }
    ]
    readonly property string activeTabTitle: tabModel[currentTab]?.text ?? I18n.tr("System Monitor")
    readonly property bool compositorDecorated: !windowControls.ownDecorations

    signal closingModal

    function show() {
        if (!DgopService.dgopAvailable) {
            log.warn("dgop is not available");
            return;
        }
        visible = true;
    }

    // target: "processes", "disk" (Disks tab) or a device key, which opens the Performance tab on it.
    function showPage(target) {
        const t = typeof target === "string" ? target : "";
        const key = t === "net" ? (SysmonService.devices().find(e => e.type === "net")?.key ?? "cpu") : t;
        if (t === "disk") {
            currentTab = 2;
        } else if (!SysmonService.device(key)) {
            currentTab = 0;
        } else {
            performanceKey = key;
            if (performanceTabLoader.item)
                performanceTabLoader.item.currentKey = key;
            currentTab = 1;
        }
        show();
    }

    function hide() {
        visible = false;
        processContextMenu.dismiss();
    }

    function toggle() {
        if (!DgopService.dgopAvailable) {
            log.warn("dgop is not available");
            return;
        }
        visible = !visible;
    }

    function focusOrToggle() {
        if (!DgopService.dgopAvailable) {
            log.warn("dgop is not available");
            return;
        }
        if (!visible) {
            show();
            return;
        }
        const modalTitle = I18n.tr("System Monitor", "sysmon window title");
        for (const toplevel of ToplevelManager.toplevels.values) {
            if (toplevel.title !== "System Monitor" && toplevel.title !== modalTitle)
                continue;
            if (toplevel.activated) {
                hide();
                return;
            }
            toplevel.activate();
            return;
        }
        hide();
        show();
    }

    function nextTab() {
        currentTab = (currentTab + 1) % 4;
    }

    function previousTab() {
        currentTab = (currentTab - 1 + 4) % 4;
    }

    objectName: "processListModal"
    title: I18n.tr("System Monitor", "sysmon window title")
    minimumSize: fittedMinimumSize(Math.round(Theme.fontSizeMedium * 48), Math.round(Theme.fontSizeMedium * 34))
    implicitWidth: fittedWidth(ProcessListMetrics.windowWidth)
    implicitHeight: heightWithin(ProcessListMetrics.windowHeight, SystemMonitorStyle.outerPad * 2 + Theme.spacingL)
    visible: false

    Ref {
        service: DgopService
        // Device histories keep filling while the window is open, whichever page is shown.
        modules: ["cpu", "memory", "network", "disk", "system", "gpu", "disk-rate", "net-rate"]
        active: processListModal.visible
    }

    // Held for the whole window, so drive cards survive tab switches and the SMART report is not read again.
    Ref {
        service: DriveService
        active: processListModal.visible
    }

    onClosed: hide()

    onCurrentTabChanged: {
        [processesTabLoader, performanceTabLoader, disksTabLoader, systemTabLoader][currentTab].item?.scrollToTop();
        if (visible && currentTab === 0 && searchField.visible && !viewNavigation.activeFocus)
            searchField.forceActiveFocus();
    }

    onVisibleChanged: {
        if (!visible) {
            DgopService.lock();
            processContextMenu.dismiss();
            closingModal();
            searchText = "";
            expandedPid = "";
            performanceKey = "cpu";
            if (processesTabLoader.item)
                processesTabLoader.item.reset();
        } else {
            Qt.callLater(() => {
                if (currentTab === 0 && searchField.visible)
                    searchField.forceActiveFocus();
                else if (contentFocusScope)
                    contentFocusScope.forceActiveFocus();
            });
        }
    }

    component ToolAction: DIconButton {
        buttonSize: SystemMonitorStyle.tahoe ? SystemMonitorStyle.filterHeight - Theme.spacingXS : Theme.buttonHeightS
        iconSize: SystemMonitorStyle.tahoe ? Theme.iconSizeSmall : Theme.iconSize
    }

    ProcessContextMenu {
        id: processContextMenu
        parentFocusItem: contentFocusScope
    }

    FocusScope {
        id: contentFocusScope

        LayoutMirroring.enabled: I18n.isRtl
        LayoutMirroring.childrenInherit: true

        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (processContextMenu.menuOpen || processContextMenu.confirmationOpen || columnPicker.shown)
                return;

            switch (event.key) {
            case Qt.Key_1:
            case Qt.Key_2:
            case Qt.Key_3:
            case Qt.Key_4:
                if (searchField.getActiveFocus())
                    return;
                currentTab = event.key - Qt.Key_1;
                event.accepted = true;
                return;
            case Qt.Key_Escape:
                hide();
                event.accepted = true;
                return;
            case Qt.Key_F:
                if (event.modifiers & Qt.ControlModifier) {
                    searchField.forceActiveFocus();
                    event.accepted = true;
                    return;
                }
                break;
            }

            if (currentTab === 0 && processesTabLoader.item)
                processesTabLoader.item.handleKey(event);
        }

        DWindowHeader {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            visible: !DgopService.dgopAvailable
            controls: windowControls
            title: processListModal.title
            onCloseRequested: processListModal.hide()
        }

        Rectangle {
            anchors.centerIn: parent
            width: 400
            height: 200
            radius: SystemMonitorStyle.dialogRadius
            color: Theme.errorHover
            border.color: SystemMonitorStyle.danger
            border.width: SystemMonitorStyle.paper ? 1 : Theme.outlineWidthFocused
            visible: !DgopService.dgopAvailable

            Column {
                anchors.centerIn: parent
                spacing: Theme.spacingL

                DIcon {
                    name: "error"
                    size: 48
                    color: SystemMonitorStyle.danger
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    text: I18n.tr("System Monitor Unavailable")
                    font.family: SystemMonitorStyle.dataFontFamily
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Theme.fontWeightMedium
                    color: SystemMonitorStyle.danger
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    text: I18n.tr("%1 not available", "%1 is a tool or environment variable name").arg("DMS_SOCKET")
                    font.family: SystemMonitorStyle.dataFontFamily
                    font.pixelSize: Theme.fontSizeMedium
                    color: SystemMonitorStyle.textPrimary
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }
            }
        }

        ColumnLayout {
            id: mainColumn
            anchors.fill: parent
            spacing: 0
            visible: DgopService.dgopAvailable

            // Material: standard DMS window header.
            DWindowHeader {
                Layout.fillWidth: true
                controls: windowControls
                title: I18n.tr("System Monitor")
                titleAlignment: Text.AlignHCenter
                onCloseRequested: processListModal.hide()
                visible: SystemMonitorStyle.material
            }

            // Tahoe: Activity Monitor glass segmented toolbar.
            Rectangle {
                id: tahoeToolbar
                Layout.fillWidth: true
                Layout.preferredHeight: SystemMonitorStyle.headerBarHeight
                visible: SystemMonitorStyle.tahoe
                color: "transparent"

                readonly property bool inlineSearch: false
                // Always centered across every tab.
                readonly property real tabsX: Math.round((width - segmentedControl.implicitWidth) / 2)
                readonly property real searchSpace: 0

                Item {
                    id: toolbarSearch
                    visible: tahoeToolbar.inlineSearch
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM + trafficLights.width + Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    width: 0
                    height: SystemMonitorStyle.toolbarControlHeight
                    z: 1
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !processListModal.compositorDecorated
                    onPressed: windowControls.tryStartMove()
                    onDoubleClicked: windowControls.tryToggleMaximize()
                }

                DTrafficLights {
                    id: trafficLights
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !processListModal.compositorDecorated
                    controls: windowControls
                    onCloseRequested: processListModal.hide()
                }

                Rectangle {
                    id: segmentedControl
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: tahoeToolbar.tabsX
                    height: SystemMonitorStyle.toolbarControlHeight
                    radius: height / 2
                    color: Theme.macGlassTrackFill
                    border.width: 1
                    border.color: SystemMonitorStyle.borderColor
                    implicitWidth: segmentedRow.implicitWidth + 4

                    Row {
                        id: segmentedRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: processListModal.tabModel

                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool selected: processListModal.currentTab === index

                                height: segmentedControl.height - Theme.spacingXS
                                // Sized for the bold label, so selecting a tab does not shift the others.
                                width: Math.max(88, 13 + segLabel.spacing + boldLabel.advanceWidth + Theme.spacingXL)
                                radius: height / 2
                                color: selected ? Theme.macGlassControlFillStrong : (segHover.containsMouse ? Theme.macGlassControlFill : "transparent")
                                border.width: selected ? 1 : 0
                                border.color: selected ? SystemMonitorStyle.borderColor : "transparent"

                                Behavior on color {
                                    ColorAnimation { duration: 120 }
                                }

                                TextMetrics {
                                    id: boldLabel
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    text: modelData.text
                                }

                                Row {
                                    id: segLabel
                                    anchors.centerIn: parent
                                    spacing: 5

                                    DIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: modelData.icon
                                        size: 13
                                        color: selected ? SystemMonitorStyle.accent : SystemMonitorStyle.textSecondary
                                    }

                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.text
                                        font.pixelSize: 12
                                        font.weight: selected ? Font.DemiBold : Font.Medium
                                        color: selected ? SystemMonitorStyle.textPrimary : SystemMonitorStyle.textSecondary
                                    }
                                }

                                MouseArea {
                                    id: segHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: processListModal.currentTab = index
                                }
                            }
                        }
                    }
                }
            }

            // Paper: notebook desk bar with protruding manila index folder tabs.
            Item {
                id: paperTabBar
                Layout.fillWidth: true
                Layout.preferredHeight: SystemMonitorStyle.headerBarHeight
                visible: SystemMonitorStyle.paper
                z: 2

                Rectangle {
                    anchors.fill: parent
                    color: SystemMonitorStyle.paperDesk
                }

                // Continuous bottom ink rule under inactive tabs.
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: SystemMonitorStyle.paperInkLine
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !processListModal.compositorDecorated
                    onPressed: windowControls.tryStartMove()
                    onDoubleClicked: windowControls.tryToggleMaximize()
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    visible: !processListModal.compositorDecorated

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "menu_book"
                        size: 16
                        color: SystemMonitorStyle.paperInk
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("System Monitor")
                        font.family: SystemMonitorStyle.dataFontFamily
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: SystemMonitorStyle.paperInk
                    }
                }

                Row {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Repeater {
                        model: processListModal.tabModel

                        Item {
                            id: folderTab
                            required property var modelData
                            required property int index
                            readonly property bool selected: processListModal.currentTab === index

                            width: Math.max(84, tabLabelRow.implicitWidth + 20)
                            height: selected ? 38 : 31

                            Rectangle {
                                anchors.fill: parent
                                topLeftRadius: 4
                                topRightRadius: 4
                                bottomLeftRadius: 0
                                bottomRightRadius: 0
                                color: folderTab.selected ? SystemMonitorStyle.paperSheet : (tabMouse.containsMouse ? SystemMonitorStyle.paperCard : SystemMonitorStyle.paperTabIdle)
                                border.width: 1
                                border.color: SystemMonitorStyle.paperInkLine
                            }

                            // Mask the bottom border on the active tab so it merges into the notebook page.
                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 1
                                anchors.right: parent.right
                                anchors.rightMargin: 1
                                anchors.bottom: parent.bottom
                                height: 2
                                visible: folderTab.selected
                                color: SystemMonitorStyle.paperSheet
                            }

                            // Ink color stripe at top edge of active folder tab.
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 3
                                topLeftRadius: 3
                                topRightRadius: 3
                                visible: folderTab.selected
                                color: SystemMonitorStyle.paperChartInk
                            }

                            Row {
                                id: tabLabelRow
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: folderTab.selected ? 1 : 0
                                spacing: 6

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: folderTab.modelData.icon
                                    size: 13
                                    color: folderTab.selected ? SystemMonitorStyle.paperChartInk : SystemMonitorStyle.paperInkDim
                                }

                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: folderTab.modelData.text
                                    font.family: SystemMonitorStyle.dataFontFamily
                                    font.pixelSize: 12
                                    font.weight: folderTab.selected ? Font.Bold : Font.Normal
                                    color: folderTab.selected ? SystemMonitorStyle.paperInk : SystemMonitorStyle.paperInkDim
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: processListModal.currentTab = folderTab.index
                            }
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    visible: !processListModal.compositorDecorated

                    DActionButton {
                        buttonSize: 24
                        iconSize: 14
                        iconName: "minimize"
                        iconColor: SystemMonitorStyle.paperInk
                        visible: windowControls.canMinimize
                        Accessible.name: I18n.tr("Minimize")
                        onClicked: windowControls.tryMinimize()
                    }

                    DActionButton {
                        buttonSize: 24
                        iconSize: 14
                        iconName: windowControls.targetWindow?.maximized ? "fullscreen_exit" : "fullscreen"
                        iconColor: SystemMonitorStyle.paperInk
                        visible: windowControls.canMaximize
                        Accessible.name: windowControls.targetWindow?.maximized ? I18n.tr("Restore") : I18n.tr("Maximize")
                        onClicked: windowControls.tryToggleMaximize()
                    }

                    DActionButton {
                        buttonSize: 24
                        iconSize: 14
                        iconName: "close"
                        iconColor: SystemMonitorStyle.paperInk
                        Accessible.name: I18n.tr("Close")
                        onClicked: processListModal.hide()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Adwaita (GNOME Resources): full-height shaded sidebar with its own top header bar.
                Rectangle {
                    id: adwaitaSidebar
                    visible: SystemMonitorStyle.adwaita
                    Layout.preferredWidth: 224
                    Layout.fillHeight: true
                    color: SystemMonitorStyle.sidebarBg

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: 1
                        color: SystemMonitorStyle.borderColor
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: SystemMonitorStyle.headerBarHeight

                            MouseArea {
                                anchors.fill: parent
                                enabled: !processListModal.compositorDecorated
                                onPressed: windowControls.tryStartMove()
                                onDoubleClicked: windowControls.tryToggleMaximize()
                            }

                            StyledText {
                                anchors.centerIn: parent
                                text: I18n.tr("System Monitor")
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                color: SystemMonitorStyle.textPrimary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 8
                            Layout.rightMargin: 8
                            Layout.topMargin: 4
                            spacing: 2

                            Repeater {
                                model: processListModal.tabModel

                                Rectangle {
                                    id: navRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool selected: processListModal.currentTab === index

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    radius: SystemMonitorStyle.controlRadius
                                    color: selected
                                        ? (navMouse.containsMouse ? SystemMonitorStyle.controlFillStrong : SystemMonitorStyle.selectedBg)
                                        : (navMouse.containsMouse ? SystemMonitorStyle.controlHoverFill : "transparent")

                                    Behavior on color {
                                        ColorAnimation { duration: 100 }
                                    }

                                    Row {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 12
                                        anchors.right: parent.right
                                        anchors.rightMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 12

                                        DIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: navRow.modelData.icon
                                            size: 16
                                            color: SystemMonitorStyle.textPrimary
                                        }

                                        StyledText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: navRow.modelData.text
                                            font.pixelSize: 14
                                            font.weight: navRow.selected ? Font.DemiBold : Font.Normal
                                            color: SystemMonitorStyle.textPrimary
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: navMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: processListModal.currentTab = navRow.index
                                    }
                                }
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                        }
                    }
                }

                // Material: standard left navigation rail.
                DNavigationBar {
                    id: viewNavigation
                    visible: SystemMonitorStyle.material
                    Layout.preferredWidth: Theme.navigationRailWidth
                    Layout.preferredHeight: implicitHeight
                    Layout.alignment: Qt.AlignTop
                    orientation: Qt.Vertical
                    evenlySpaced: false
                    spacing: Theme.spacingM
                    nextFocusTarget: currentTab === 0 ? searchField : null
                    model: processListModal.tabModel
                    currentIndex: processListModal.currentTab
                    onActivated: index => processListModal.currentTab = index
                }

                // Content pane (hosts unified header bar in Adwaita, plus view toolbar and active tab Loader).
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: SystemMonitorStyle.paper ? SystemMonitorStyle.paperSheet : (SystemMonitorStyle.adwaita ? SystemMonitorStyle.contentBg : "transparent")
                    border.width: 0

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: SystemMonitorStyle.tahoe ? (currentTab >= 1 ? 0 : 14) : (SystemMonitorStyle.material ? Theme.spacingS : 0)
                        anchors.rightMargin: SystemMonitorStyle.tahoe ? (currentTab >= 1 ? 0 : 14) : (SystemMonitorStyle.material ? Theme.windowInset : 0)
                        anchors.topMargin: SystemMonitorStyle.tahoe && currentTab === 0 ? Theme.spacingXS : 0
                        anchors.bottomMargin: SystemMonitorStyle.tahoe ? (currentTab >= 1 ? 0 : 14) : (SystemMonitorStyle.material ? Theme.windowInset : 0)
                        spacing: SystemMonitorStyle.tahoe ? 10 : (SystemMonitorStyle.material ? Theme.spacingM : 0)

                        // Adwaita unified right-pane header bar.
                        Rectangle {
                            id: adwaitaHeader
                            Layout.fillWidth: true
                            Layout.preferredHeight: SystemMonitorStyle.headerBarHeight
                            visible: SystemMonitorStyle.adwaita
                            color: SystemMonitorStyle.headerBg

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: SystemMonitorStyle.borderColor
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: !processListModal.compositorDecorated
                                onPressed: windowControls.tryStartMove()
                                onDoubleClicked: windowControls.tryToggleMaximize()
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 16
                                anchors.rightMargin: 12
                                spacing: 10

                                StyledText {
                                    text: processListModal.activeTabTitle
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                    color: SystemMonitorStyle.textPrimary
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Row {
                                    spacing: 4
                                    visible: !processListModal.compositorDecorated

                                    DActionButton {
                                        buttonSize: 28
                                        iconSize: 16
                                        iconName: "minimize"
                                        iconColor: SystemMonitorStyle.textPrimary
                                        visible: windowControls.canMinimize
                                        Accessible.name: I18n.tr("Minimize")
                                        onClicked: windowControls.tryMinimize()
                                    }

                                    DActionButton {
                                        buttonSize: 28
                                        iconSize: 16
                                        iconName: windowControls.targetWindow?.maximized ? "fullscreen_exit" : "fullscreen"
                                        iconColor: SystemMonitorStyle.textPrimary
                                        visible: windowControls.canMaximize
                                        Accessible.name: windowControls.targetWindow?.maximized ? I18n.tr("Restore") : I18n.tr("Maximize")
                                        onClicked: windowControls.tryToggleMaximize()
                                    }

                                    DActionButton {
                                        buttonSize: 28
                                        iconSize: 16
                                        iconName: "close"
                                        iconColor: SystemMonitorStyle.textPrimary
                                        Accessible.name: I18n.tr("Close")
                                        onClicked: processListModal.hide()
                                    }
                                }
                            }
                        }

                        // Processes tab toolbar (search, filter chips, count, lock, columns).
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: toolbarRow.implicitHeight + (SystemMonitorStyle.adwaita || SystemMonitorStyle.paper ? 16 : 0)
                            visible: currentTab === 0
                            color: SystemMonitorStyle.paper ? SystemMonitorStyle.paperCard : "transparent"

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                visible: SystemMonitorStyle.adwaita || SystemMonitorStyle.paper
                                color: SystemMonitorStyle.dividerColor
                            }

                            RowLayout {
                                id: toolbarRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: (SystemMonitorStyle.adwaita || SystemMonitorStyle.paper) ? 16 : 0
                                anchors.rightMargin: (SystemMonitorStyle.adwaita || SystemMonitorStyle.paper) ? 16 : 0
                                spacing: Theme.spacingM

                                Item {
                                    id: searchSlot
                                    visible: !tahoeToolbar.inlineSearch
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: Theme.fontSizeMedium * 17
                                    Layout.maximumWidth: Theme.fontSizeMedium * 24
                                    implicitHeight: searchField.fieldHeight
                                }

                                DSearchField {
                                    id: searchField
                                    parent: tahoeToolbar.inlineSearch ? toolbarSearch : searchSlot
                                    anchors.fill: parent
                                    fieldHeight: SystemMonitorStyle.tahoe ? SystemMonitorStyle.filterHeight : (SystemMonitorStyle.adwaita || SystemMonitorStyle.paper ? 34 : Theme.fieldHeightLarge)
                                    cornerRadius: SystemMonitorStyle.controlRadius
                                    backgroundColor: SystemMonitorStyle.paper ? "transparent" : (SystemMonitorStyle.material ? Theme.chipSurface : SystemMonitorStyle.controlFill)
                                    normalBorderColor: SystemMonitorStyle.paper ? SystemMonitorStyle.paperInkLine : SystemMonitorStyle.borderColor
                                    focusedBorderColor: SystemMonitorStyle.tahoe ? SystemMonitorStyle.borderStrong : SystemMonitorStyle.accent
                                    focusedBorderWidth: SystemMonitorStyle.tahoe ? Theme.outlineWidth : Math.max(borderWidth, Theme.focusRingWidth)
                                    borderWidth: SystemMonitorStyle.paper ? 1 : (SystemMonitorStyle.adwaita ? 1 : Theme.outlineWidth)
                                    textColor: SystemMonitorStyle.textPrimary
                                    placeholderColor: SystemMonitorStyle.textSecondary
                                    leftIconColor: SystemMonitorStyle.textSecondary
                                    leftIconFocusedColor: SystemMonitorStyle.tahoe ? SystemMonitorStyle.textSecondary : SystemMonitorStyle.accent
                                    font.family: SystemMonitorStyle.dataFontFamily
                                    placeholderText: I18n.tr("Search processes...", "process search placeholder")
                                    text: processListModal.searchText
                                    onTextChanged: processListModal.searchText = text
                                    ignoreUpDownKeys: true
                                    keyForwardTargets: [contentFocusScope]
                                    KeyNavigation.backtab: viewNavigation
                                    onInputFocusedChanged: {
                                        if (inputFocused)
                                            processesTabLoader.item?.clearSelection();
                                    }
                                }

                                ProcessFilterChips {
                                    id: processFilterGroup
                                    Layout.preferredWidth: singleRowWidth
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    elide: Text.ElideRight
                                    horizontalAlignment: tahoeToolbar.inlineSearch ? Text.AlignLeft : Text.AlignRight
                                    text: processesTabLoader.item?.processCountText ?? ""
                                    font.family: SystemMonitorStyle.dataFontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: SystemMonitorStyle.textSecondary
                                }

                                Rectangle {
                                    implicitWidth: toolActions.implicitWidth + (SystemMonitorStyle.tahoe ? Theme.spacingXS : 0)
                                    implicitHeight: SystemMonitorStyle.tahoe ? SystemMonitorStyle.filterHeight : toolActions.implicitHeight
                                    radius: height / 2
                                    color: SystemMonitorStyle.tahoe ? Theme.macGlassTrackFill : "transparent"
                                    border.width: SystemMonitorStyle.tahoe ? 1 : 0
                                    border.color: SystemMonitorStyle.borderColor

                                    Row {
                                        id: toolActions
                                        anchors.centerIn: parent
                                        spacing: SystemMonitorStyle.tahoe ? 0 : Theme.spacingM

                                        ToolAction {
                                            id: lockButton
                                            readonly property bool busy: DgopService.unlocking || DgopService.unlockLoading
                                            iconName: busy ? "" : DgopService.unlocked ? "lock_open" : "lock"
                                            variant: DgopService.unlocked ? "tonal" : "standard"
                                            enabled: !DgopService.unlocking
                                            tooltipText: DgopService.unlocked ? I18n.tr("Lock") : I18n.tr("Unlock")
                                            onClicked: DgopService.unlocked ? DgopService.lock() : DgopService.unlock()

                                            DSpinner {
                                                anchors.centerIn: parent
                                                size: Theme.iconSizeSmall
                                                visible: lockButton.busy
                                            }
                                        }

                                        ToolAction {
                                            iconName: "view_column"
                                            tooltipText: I18n.tr("Columns")
                                            onClicked: columnPicker.present()
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.leftMargin: (SystemMonitorStyle.adwaita && currentTab === 0) ? 16 : 0
                            Layout.rightMargin: (SystemMonitorStyle.adwaita && currentTab === 0) ? 16 : 0
                            Layout.topMargin: (SystemMonitorStyle.adwaita && currentTab === 0) ? 14 : 0
                            Layout.bottomMargin: (SystemMonitorStyle.adwaita && currentTab === 0) ? 16 : 0
                            clip: true
                            readonly property bool isFloatingWindowSurface: true

                            Loader {
                                id: processesTabLoader
                                anchors.fill: parent
                                // Built when first shown, then kept while the window is open.
                                active: processListModal.visible && (currentTab === 0 || item !== null)
                                visible: currentTab === 0
                                sourceComponent: ProcessesView {
                                    searchText: processListModal.searchText
                                    expandedPid: processListModal.expandedPid
                                    contextMenu: processContextMenu
                                    columns: processListModal.processColumns
                                    onExpandedPidChanged: processListModal.expandedPid = expandedPid
                                }
                            }

                            Loader {
                                id: performanceTabLoader
                                anchors.fill: parent
                                active: processListModal.visible && (currentTab === 1 || item !== null)
                                visible: currentTab === 1
                                sourceComponent: PerformanceView {
                                    currentKey: processListModal.performanceKey
                                }
                            }

                            Loader {
                                id: disksTabLoader
                                anchors.fill: parent
                                active: processListModal.visible && (currentTab === 2 || item !== null)
                                visible: currentTab === 2
                                sourceComponent: DisksView {}
                            }

                            Loader {
                                id: systemTabLoader
                                anchors.fill: parent
                                active: processListModal.visible && (currentTab === 3 || item !== null)
                                visible: currentTab === 3
                                sourceComponent: SystemView {}
                            }
                        }
                    }
                }
            }
        }

        ColumnPickerSheet {
            id: columnPicker
            backdrop: mainColumn
            columns: processListModal.processColumns
            onColumnsEdited: cols => processListModal.processColumns = cols
            onDismissed: searchField.forceActiveFocus()
        }
    }

    FloatingWindowControls {
        id: windowControls
        targetWindow: processListModal
        forceClientDecorations: true
    }
}
