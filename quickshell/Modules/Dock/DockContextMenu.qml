import QtQuick
import qs.DCommon.Design
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Widgets

DockContextMenuBase {
    id: root

    property var appData: null
    property bool hidePin: false
    property var desktopEntry: null
    property var dockApps: null
    readonly property bool isDmsWindow: Paths.isDmsAppId(appData?.appId)
    readonly property var settingsJumpGroups: visible && appData?.appId === "dms_settings" ? buildSettingsJumpGroups() : []

    layerNamespace: "dms:dock-context-menu"

    // [patch lokal] dock: force close
    function forceCloseApp() {
        if (!root.appData) {
            root.close();
            return;
        }
        const toplevels = [];
        if (root.appData.type === "window" && root.appData.toplevel) {
            toplevels.push(root.appData.toplevel);
        } else if (root.appData.type === "grouped" && root.appData.allWindows) {
            for (const w of root.appData.allWindows) {
                if (w?.toplevel)
                    toplevels.push(w.toplevel);
            }
        }
        const pids = [];
        for (const t of toplevels) {
            const p = CompositorService.windowPid(t);
            if (p > 0 && pids.indexOf(p) === -1)
                pids.push(p);
        }
        if (pids.length > 0 && !CompositorService.isLabwc) {
            Quickshell.execDetached(["kill", "-9", ...pids.map(String)]);
            root.close();
            return;
        }
        const helper = (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-labwc-force-close";
        const args = [helper];
        if (root.appData.appId)
            args.push("--app-id", root.appData.appId);
        if (root.appData.type === "grouped")
            args.push("--all");
        for (const t of toplevels) {
            if (t?.title)
                args.push("--title", t.title);
        }
        const execHint = root.desktopEntry?.execString || "";
        if (execHint)
            args.push("--exec", execHint);
        for (const p of pids)
            args.push("--pid", String(p));
        Quickshell.execDetached(args);
        root.close();
    }

    // [patch lokal] dock: window actions
    readonly property bool hasRunningWindow: !!(root.appData && (root.appData.type === "window" || (root.appData.type === "grouped" && root.appData.windowCount > 0)))
    property bool isAlwaysOnTop: false
    property string lockSnap: "none"
    property int _labwcStateGeneration: 0
    property string _pendingLabwcAction: ""
    readonly property string labwcActionHelper: (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-labwc-action.sh"

    readonly property Timer pendingLabwcActionTimer: Timer {
        interval: 80
        repeat: false
        onTriggered: {
            if (root._pendingLabwcAction) {
                const act = root._pendingLabwcAction;
                root._pendingLabwcAction = "";
                Quickshell.execDetached([root.labwcActionHelper, act]);
            }
        }
    }

    function targetToplevel() {
        if (!root.appData)
            return null;
        if (root.appData.type === "window")
            return root.appData.toplevel || null;
        if (root.appData.type === "grouped" && root.appData.allWindows && root.appData.allWindows.length > 0) {
            for (const w of root.appData.allWindows) {
                if (w?.toplevel?.activated)
                    return w.toplevel;
            }
            for (const w of root.appData.allWindows) {
                if (w?.toplevel)
                    return w.toplevel;
            }
        }
        return null;
    }

    function refreshLabwcWindowState() {
        const gen = ++_labwcStateGeneration;
        root.isAlwaysOnTop = false;
        root.lockSnap = "none";
        if (!CompositorService.isLabwc)
            return;
        const tl = root.targetToplevel();
        if (!tl || !tl.activated)
            return;
        Proc.runCommand("labwc-dockmenu-state", [root.labwcActionHelper, "?active-window"], (output, exitCode) => {
            if (gen !== root._labwcStateGeneration || exitCode !== 0 || !output)
                return;
            try {
                const info = JSON.parse(String(output).trim());
                root.isAlwaysOnTop = !!info.alwaysOnTop;
                root.lockSnap = String(info.lockSnap || "none");
            } catch (e) {}
        }, 0, 1000, root);
    }

    function runLabwcWindowAction(actionName) {
        const tl = root.targetToplevel();
        if (!tl) {
            root.close();
            return;
        }
        if (tl.activated) {
            root._pendingLabwcAction = "";
            pendingLabwcActionTimer.stop();
            Quickshell.execDetached([root.labwcActionHelper, actionName]);
        } else {
            CompositorService.activateToplevel(tl);
            root._pendingLabwcAction = actionName;
            pendingLabwcActionTimer.restart();
        }
        root.close();
    }

    function toggleWindowMinimize() {
        const tl = root.targetToplevel();
        if (!tl) {
            root.close();
            return;
        }
        if (tl.minimized) {
            CompositorService.activateToplevel(tl);
        } else {
            tl.minimized = true;
        }
        root.close();
    }

    function toggleWindowMaximize() {
        const tl = root.targetToplevel();
        if (!tl) {
            root.close();
            return;
        }
        if (tl.minimized)
            CompositorService.activateToplevel(tl);
        tl.maximized = !tl.maximized;
        root.close();
    }

    function toggleWindowFullscreen() {
        const tl = root.targetToplevel();
        if (!tl) {
            root.close();
            return;
        }
        if (tl.minimized)
            CompositorService.activateToplevel(tl);
        tl.fullscreen = !tl.fullscreen;
        root.close();
    }

    function showForButton(button, data, dockHeight, hidePinOption, entry, dockScreen, parentDockApps) {
        appData = Qt.binding(() => button?.appData ?? null);
        hidePin = hidePinOption || false;
        desktopEntry = entry || null;
        dockApps = parentDockApps || null;
        options = dockApps?.options ?? ({});
        refreshLabwcWindowState();
        show(button, dockHeight, dockScreen);
    }

    function buildSettingsJumpGroups() {
        const groups = [[]];
        for (const item of SettingsTabs.structure) {
            if (item.separator) {
                if (groups[groups.length - 1].length > 0)
                    groups.push([]);
                continue;
            }
            const entry = SettingsTabs.page(item.id);
            if (SettingsTabs.isVisible(entry))
                groups[groups.length - 1].push(entry);
        }
        return groups.filter(group => group.length > 0);
    }

    Repeater {
        model: {
            if (!root.appData || root.appData.type !== "grouped")
                return [];
            return (root.appData.allWindows || []).map(w => w.toplevel).filter(t => t != null);
        }

        Rectangle {
            implicitWidth: Theme.spacingS + windowTitle.implicitWidth + Theme.spacingXS + (minimizeButton.visible ? minimizeButton.width + 2 : 0) + closeButton.width + Theme.spacingXS
            width: parent.width
            height: PopoutMetrics.menuItemHeight
            radius: PopoutMetrics.menuItemRadius
            color: windowArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

            StyledText {
                id: windowTitle
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingS
                anchors.right: minimizeButton.visible ? minimizeButton.left : closeButton.left
                anchors.rightMargin: Theme.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                text: (modelData && modelData.title) ? modelData.title : I18n.tr("(Unnamed)", "dock menu fallback for a window without a title")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
                font.weight: PopoutMetrics.menuFontWeight
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            Rectangle {
                id: minimizeButton
                Accessible.role: Accessible.Button
                Accessible.name: modelData.minimized ? I18n.tr("Restore", "verb, action restoring a minimized window") : I18n.tr("Minimize", "verb, action minimizing a window")
                visible: CompositorService.canMinimize(modelData)
                anchors.right: closeButton.left
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                radius: DesignSystem.chipRadius
                color: minimizeMouseArea.containsMouse ? DesignSystem.controlFillHover : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: modelData.minimized ? "expand_content" : "minimize"
                    size: 12
                    color: Theme.surfaceText
                }

                MouseArea {
                    id: minimizeMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (modelData.minimized) {
                            CompositorService.activateToplevel(modelData);
                        } else {
                            modelData.minimized = true;
                        }
                        root.close();
                    }
                }
            }

            Rectangle {
                id: closeButton
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Close Window")
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                radius: DesignSystem.chipRadius
                color: closeMouseArea.containsMouse ? Theme.errorPressed : Theme.withAlpha(Theme.errorPressed, 0)

                DIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 12
                    color: closeMouseArea.containsMouse ? Theme.error : Theme.surfaceText
                }

                MouseArea {
                    id: closeMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (modelData && modelData.close) {
                            modelData.close();
                        }
                        root.close();
                    }
                }
            }

            DRipple {
                id: windowRipple
                rippleColor: Theme.surfaceText
                cornerRadius: PopoutMetrics.menuItemRadius
            }

            MouseArea {
                id: windowArea
                anchors.fill: parent
                anchors.rightMargin: minimizeButton.visible ? 46 : 24
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => windowRipple.trigger(mouse.x, mouse.y)
                onClicked: {
                    CompositorService.activateToplevel(modelData);
                    root.close();
                }
            }
        }
    }

    Rectangle {
        visible: {
            if (!root.appData)
                return false;
            if (root.appData.type !== "grouped")
                return false;
            return root.appData.windowCount > 0;
        }
        width: parent.width
        height: 1
        color: PopoutMetrics.menuSeparatorColor
    }

    Repeater {
        model: root.desktopEntry && root.desktopEntry.actions ? root.desktopEntry.actions : []

        Rectangle {
            implicitWidth: Theme.spacingS * 2 + (actionIcon.visible ? actionIcon.width + Theme.spacingXS : 0) + actionLabel.implicitWidth
            width: parent.width
            height: PopoutMetrics.menuItemHeight
            radius: PopoutMetrics.menuItemRadius
            color: actionArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

            Item {
                id: actionIcon
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                visible: modelData.icon && modelData.icon !== ""

                IconImage {
                    anchors.fill: parent
                    source: modelData.icon ? Paths.resolveIconPath(modelData.icon) : ""
                    smooth: true
                    asynchronous: true
                    visible: status === Image.Ready
                }
            }

            StyledText {
                id: actionLabel
                anchors.left: actionIcon.visible ? actionIcon.right : parent.left
                anchors.leftMargin: actionIcon.visible ? Theme.spacingXS : Theme.spacingS
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.name || ""
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
                font.weight: PopoutMetrics.menuFontWeight
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            DRipple {
                id: actionRipple
                rippleColor: Theme.surfaceText
                cornerRadius: PopoutMetrics.menuItemRadius
            }

            MouseArea {
                id: actionArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => actionRipple.trigger(mouse.x, mouse.y)
                onClicked: {
                    if (modelData) {
                        SessionService.launchDesktopAction(root.desktopEntry, modelData);
                    }
                    root.close();
                }
            }
        }
    }

    Repeater {
        model: root.settingsJumpGroups

        Column {
            id: jumpGroup

            required property var modelData
            required property int index

            width: parent.width
            spacing: 1

            Rectangle {
                visible: jumpGroup.index > 0
                width: parent.width
                height: 1
                color: PopoutMetrics.menuSeparatorColor
            }

            Repeater {
                model: jumpGroup.modelData

                DockTrashMenuItem {
                    required property var modelData

                    width: parent.width
                    text: modelData.text
                    iconName: modelData.icon
                    onTriggered: {
                        PopoutService.openSettingsWithTab(modelData.id);
                        root.close();
                    }
                }
            }
        }
    }

    Rectangle {
        visible: root.settingsJumpGroups.length > 0 && !root.hidePin
        width: parent.width
        height: 1
        color: PopoutMetrics.menuSeparatorColor
    }

    Rectangle {
        visible: {
            if (!root.desktopEntry?.actions || root.desktopEntry.actions.length === 0) {
                return false;
            }
            return !root.hidePin || (!root.isDmsWindow && root.desktopEntry && SessionService.nvidiaCommand);
        }
        width: parent.width
        height: 1
        color: PopoutMetrics.menuSeparatorColor
    }

    Rectangle {
        visible: !root.hidePin
        implicitWidth: Theme.spacingS * 2 + pinIcon.width + Theme.spacingXS + pinLabel.implicitWidth
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: pinArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: pinIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: root.appData && root.appData.isPinned ? "keep_off" : "push_pin"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: pinLabel
            anchors.left: pinIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: root.appData && root.appData.isPinned ? I18n.tr("Unpin from Dock") : I18n.tr("Pin to Dock")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DRipple {
            id: pinRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: pinArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => pinRipple.trigger(mouse.x, mouse.y)
            onClicked: {
                if (!root.appData)
                    return;

                if (root.appData.isPinned) {
                    root.dockApps.removePinnedApp(root.appData.appId);
                } else {
                    root.dockApps.addPinnedApp(root.appData.appId);
                }
                root.close();
            }
        }
    }

    Rectangle {
        visible: {
            const hasNvidia = !root.isDmsWindow && root.desktopEntry && SessionService.nvidiaCommand;
            const hasWindow = root.appData && (root.appData.type === "window" || (root.appData.type === "grouped" && root.appData.windowCount > 0));
            const hasPinOption = !root.hidePin;
            const hasContentAbove = hasPinOption || hasNvidia;
            return hasContentAbove && hasWindow;
        }
        width: parent.width
        height: 1
        color: PopoutMetrics.menuSeparatorColor
    }

    Rectangle {
        visible: !root.isDmsWindow && root.desktopEntry && SessionService.nvidiaCommand
        implicitWidth: Theme.spacingS * 2 + nvidiaIcon.width + Theme.spacingXS + nvidiaLabel.implicitWidth
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: nvidiaArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: nvidiaIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "memory"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: nvidiaLabel
            anchors.left: nvidiaIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Launch on dGPU")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DRipple {
            id: nvidiaRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: nvidiaArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => nvidiaRipple.trigger(mouse.x, mouse.y)
            onClicked: {
                if (root.desktopEntry) {
                    SessionService.launchDesktopEntry(root.desktopEntry, true);
                }
                root.close();
            }
        }
    }

    Rectangle {
        visible: root.hasRunningWindow && CompositorService.isLabwc
        implicitWidth: Theme.spacingS * 2 + aotIcon.width + Theme.spacingXS + aotLabel.implicitWidth + (aotCheck.visible ? Theme.spacingS + aotCheck.width : 0)
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: aotArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: aotIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "push_pin"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: aotLabel
            anchors.left: aotIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: aotCheck.visible ? aotCheck.left : parent.right
            anchors.rightMargin: aotCheck.visible ? Theme.spacingXS : Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Always on Top")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DIcon {
            id: aotCheck
            visible: root.isAlwaysOnTop
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: 14
            color: Theme.surfaceText
            opacity: 0.85
        }

        DRipple {
            id: aotRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: aotArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => aotRipple.trigger(mouse.x, mouse.y)
            onClicked: root.runLabwcWindowAction("ToggleAlwaysOnTop")
        }
    }

    Rectangle {
        visible: root.hasRunningWindow && CompositorService.isLabwc
        implicitWidth: Theme.spacingS * 2 + snapLeftIcon.width + Theme.spacingXS + snapLeftLabel.implicitWidth + (snapLeftCheck.visible ? Theme.spacingS + snapLeftCheck.width : 0)
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: snapLeftArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: snapLeftIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "align_horizontal_left"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: snapLeftLabel
            anchors.left: snapLeftIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: snapLeftCheck.visible ? snapLeftCheck.left : parent.right
            anchors.rightMargin: snapLeftCheck.visible ? Theme.spacingXS : Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Lock Snap Left")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DIcon {
            id: snapLeftCheck
            visible: root.lockSnap === "left"
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: 14
            color: Theme.surfaceText
            opacity: 0.85
        }

        DRipple {
            id: snapLeftRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: snapLeftArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => snapLeftRipple.trigger(mouse.x, mouse.y)
            onClicked: root.runLabwcWindowAction("ToggleLockSnapLeft")
        }
    }

    Rectangle {
        visible: root.hasRunningWindow && CompositorService.isLabwc
        implicitWidth: Theme.spacingS * 2 + snapRightIcon.width + Theme.spacingXS + snapRightLabel.implicitWidth + (snapRightCheck.visible ? Theme.spacingS + snapRightCheck.width : 0)
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: snapRightArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: snapRightIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "align_horizontal_right"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: snapRightLabel
            anchors.left: snapRightIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: snapRightCheck.visible ? snapRightCheck.left : parent.right
            anchors.rightMargin: snapRightCheck.visible ? Theme.spacingXS : Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Lock Snap Right")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DIcon {
            id: snapRightCheck
            visible: root.lockSnap === "right"
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: 14
            color: Theme.surfaceText
            opacity: 0.85
        }

        DRipple {
            id: snapRightRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: snapRightArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => snapRightRipple.trigger(mouse.x, mouse.y)
            onClicked: root.runLabwcWindowAction("ToggleLockSnapRight")
        }
    }

    Rectangle {
        visible: root.hasRunningWindow && CompositorService.isLabwc
        width: parent.width
        height: 1
        color: PopoutMetrics.menuSeparatorColor
    }

    Rectangle {
        visible: root.hasRunningWindow
        implicitWidth: Theme.spacingS * 2 + winMinIcon.width + Theme.spacingXS + winMinLabel.implicitWidth
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: winMinArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: winMinIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "remove"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: winMinLabel
            anchors.left: winMinIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Minimize")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DRipple {
            id: winMinRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: winMinArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => winMinRipple.trigger(mouse.x, mouse.y)
            onClicked: root.toggleWindowMinimize()
        }
    }

    Rectangle {
        visible: root.hasRunningWindow
        implicitWidth: Theme.spacingS * 2 + winMaxIcon.width + Theme.spacingXS + winMaxLabel.implicitWidth
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: winMaxArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: winMaxIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "crop_square"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: winMaxLabel
            anchors.left: winMaxIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Maximize")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DRipple {
            id: winMaxRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: winMaxArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => winMaxRipple.trigger(mouse.x, mouse.y)
            onClicked: root.toggleWindowMaximize()
        }
    }

    Rectangle {
        visible: root.hasRunningWindow
        implicitWidth: Theme.spacingS * 2 + winFsIcon.width + Theme.spacingXS + winFsLabel.implicitWidth
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: winFsArea.containsMouse ? DesignSystem.controlFillHover : Theme.withAlpha(DesignSystem.controlFillHover, 0)

        DIcon {
            id: winFsIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "fullscreen"
            size: 14
            color: Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: winFsLabel
            anchors.left: winFsIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Fullscreen")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DRipple {
            id: winFsRipple
            rippleColor: Theme.surfaceText
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: winFsArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => winFsRipple.trigger(mouse.x, mouse.y)
            onClicked: root.toggleWindowFullscreen()
        }
    }

    Rectangle {
        visible: root.hasRunningWindow
        width: parent.width
        height: 1
        color: PopoutMetrics.menuSeparatorColor
    }

    Rectangle {
        visible: root.appData && (root.appData.type === "window" || (root.appData.type === "grouped" && root.appData.windowCount > 0))
        implicitWidth: Theme.spacingS * 2 + closeIcon.width + Theme.spacingXS + closeLabel.implicitWidth
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: closeArea.containsMouse ? Theme.errorHover : Theme.withAlpha(Theme.errorHover, 0)

        DIcon {
            id: closeIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "close"
            size: 14
            color: closeArea.containsMouse ? Theme.error : Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: closeLabel
            anchors.left: closeIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: root.appData && root.appData.type === "grouped" ? I18n.tr("Close All Windows") : I18n.tr("Close Window")
            font.pixelSize: Theme.fontSizeSmall
            color: closeArea.containsMouse ? Theme.error : Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DRipple {
            id: closeRipple
            rippleColor: Theme.error
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: closeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => closeRipple.trigger(mouse.x, mouse.y)
            onClicked: {
                if (root.appData?.type === "window") {
                    root.appData?.toplevel?.close();
                } else if (root.appData?.type === "grouped") {
                    root.appData?.allWindows?.forEach(window => window.toplevel?.close());
                }
                root.close();
            }
        }
    }
    Rectangle {
        visible: root.appData && (root.appData.type === "window" || (root.appData.type === "grouped" && root.appData.windowCount > 0))
        implicitWidth: Theme.spacingS * 2 + forceCloseIcon.width + Theme.spacingXS + forceCloseLabel.implicitWidth
        width: parent.width
        height: PopoutMetrics.menuItemHeight
        radius: PopoutMetrics.menuItemRadius
        color: forceCloseArea.containsMouse ? Theme.errorHover : Theme.withAlpha(Theme.errorHover, 0)

        DIcon {
            id: forceCloseIcon
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "dangerous"
            size: 14
            color: forceCloseArea.containsMouse ? Theme.error : Theme.surfaceText
            opacity: 0.7
        }

        StyledText {
            id: forceCloseLabel
            anchors.left: forceCloseIcon.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Force Close")
            font.pixelSize: Theme.fontSizeSmall
            color: forceCloseArea.containsMouse ? Theme.error : Theme.surfaceText
            font.weight: PopoutMetrics.menuFontWeight
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        DRipple {
            id: forceCloseRipple
            rippleColor: Theme.error
            cornerRadius: PopoutMetrics.menuItemRadius
        }

        MouseArea {
            id: forceCloseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => forceCloseRipple.trigger(mouse.x, mouse.y)
            onClicked: root.forceCloseApp()
        }
    }
    DockTrashMenuItem {
        visible: root.dockApps?.surfaceContext?.kind === "dock"
        width: parent.width
        text: I18n.tr("Edit widgets")
        iconName: "edit"
        onTriggered: {
            root.dockApps.surfaceContext.host.editMode = true;
            root.close();
        }
    }
}
