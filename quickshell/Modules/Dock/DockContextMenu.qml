import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Common as DCommon
import qs.DCommon.Widgets
import "../../Common/settings/DockPins.js" as DockPins
import "../../Common/settings/AppFolders.js" as AppFolders

DockContextMenuBase {
    id: root

    property var appData: null
    property bool hidePin: false
    property var desktopEntry: null
    property var dockApps: null
    readonly property bool appPinned: appData?.isPinned === true || (!dockApps?.barHosted && dockApps?.isPinnedApp(appData?.appId) === true)
    readonly property bool isDmsWindow: Paths.isDmsAppId(appData?.appId)
    readonly property var settingsJumpGroups: visible && appData?.appId === "dms_settings" ? buildSettingsJumpGroups() : []
    property bool foldersExpanded: false
    readonly property var folderActions: visible && !hidePin && dockApps && !dockApps.barHosted && appData?.appId ? buildFolderActions(appData.appId) : []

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
        CompositorService.backend.killWindows({
            appId: root.appData.appId || "",
            titles: toplevels.map(t => t?.title).filter(title => title),
            pids: pids,
            exec: root.desktopEntry?.execString || "",
            all: root.appData.type === "grouped"
        });
        root.close();
    }

    // [patch lokal] dock: window actions
    readonly property bool hasRunningWindow: !!(root.appData && (root.appData.type === "window" || (root.appData.type === "grouped" && root.appData.windowCount > 0)))
    property bool isAlwaysOnTop: false
    property string lockSnap: "none"
    property int _windowStateGeneration: 0
    property string _pendingWindowAction: ""

    readonly property Timer pendingWindowActionTimer: Timer {
        interval: 80
        repeat: false
        onTriggered: {
            if (root._pendingWindowAction) {
                const act = root._pendingWindowAction;
                root._pendingWindowAction = "";
                CompositorService.backend.runWindowAction(act);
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

    function refreshWindowState() {
        const gen = ++_windowStateGeneration;
        root.isAlwaysOnTop = false;
        root.lockSnap = "none";
        const tl = root.targetToplevel();
        if (!tl || !tl.activated)
            return;
        CompositorService.backend.queryActiveWindow(info => {
            if (gen !== root._windowStateGeneration || !info)
                return;
            root.isAlwaysOnTop = info.pinned;
            root.lockSnap = info.snapLock;
        });
    }

    function runWindowAction(actionName) {
        const tl = root.targetToplevel();
        if (!tl) {
            root.close();
            return;
        }
        if (tl.activated) {
            root._pendingWindowAction = "";
            pendingWindowActionTimer.stop();
            CompositorService.backend.runWindowAction(actionName);
        } else {
            CompositorService.activateToplevel(tl);
            root._pendingWindowAction = actionName;
            pendingWindowActionTimer.restart();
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
        foldersExpanded = false;
        desktopEntry = entry || null;
        dockApps = parentDockApps || null;
        options = dockApps?.options ?? ({});
        refreshWindowState();
        show(button, dockHeight, dockScreen);
    }

    function buildFolderActions(appId) {
        const strip = dockApps;
        if (strip.folderForApp(appId))
            return [
                {
                    icon: "folder_off",
                    text: I18n.tr("Remove from folder"),
                    action: () => strip.removeAppFromFolder(appId)
                }
            ];
        return [
            {
                icon: "create_new_folder",
                text: I18n.tr("Create folder"),
                action: () => strip.createFolderFor(appId)
            }
        ].concat(AppFolders.addToFolderEntries(strip.pinnedApps.filter(DockPins.isFolder), {
            header: I18n.tr("Add to folder"),
            label: folder => I18n.tr("Add to %1").arg(folder.name || I18n.tr("Folder")),
            indent: Theme.spacingS,
            expanded: root.foldersExpanded,
            toggle: () => {
                root.holdPosition();
                root.foldersExpanded = !root.foldersExpanded;
            },
            add: folder => strip.addAppToFolder(folder.id, appId)
        }));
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

        Item {
            id: windowRow

            required property var modelData
            readonly property string title: modelData?.title || I18n.tr("(Unnamed)", "dock menu fallback for a window without a title")

            width: parent.width
            height: windowEntry.height
            LayoutMirroring.enabled: I18n.isRtl
            LayoutMirroring.childrenInherit: true

            DockMenuItem {
                id: windowEntry
                implicitWidth: Math.ceil(itemPadding + windowTitle.implicitWidth + DCommon.Style.spacingS + windowControls.implicitWidth + DCommon.Style.spacingXS)
                Accessible.name: windowRow.title
                onClicked: {
                    CompositorService.activateToplevel(windowRow.modelData);
                    root.close();
                }
            }

            StyledText {
                id: windowTitle
                anchors.left: parent.left
                anchors.leftMargin: windowEntry.itemPadding
                anchors.right: windowControls.left
                anchors.rightMargin: DCommon.Style.spacingS
                anchors.verticalCenter: parent.verticalCenter
                text: windowRow.title
                color: windowEntry.contentColor
                font.pixelSize: windowEntry.itemFontSize
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            Row {
                id: windowControls

                readonly property real buttonSize: Math.min(DCommon.Style.buttonHeightXS, windowEntry.height - DCommon.Style.spacingXS)

                anchors.right: parent.right
                anchors.rightMargin: DCommon.Style.spacingXS
                anchors.verticalCenter: parent.verticalCenter

                DActionButton {
                    visible: CompositorService.canMinimize(windowRow.modelData)
                    iconName: windowRow.modelData.minimized ? "expand_content" : "minimize"
                    iconSize: Math.min(DCommon.Style.iconSizeSmall, windowEntry.itemIconSize)
                    buttonSize: windowControls.buttonSize
                    Accessible.name: windowRow.modelData.minimized ? I18n.tr("Restore", "verb, action restoring a minimized window") : I18n.tr("Minimize", "verb, action minimizing a window")
                    onClicked: {
                        if (windowRow.modelData.minimized)
                            CompositorService.activateToplevel(windowRow.modelData);
                        else
                            windowRow.modelData.minimized = true;
                        root.close();
                    }
                }

                DActionButton {
                    iconName: "close"
                    iconSize: Math.min(DCommon.Style.iconSizeSmall, windowEntry.itemIconSize)
                    buttonSize: windowControls.buttonSize
                    stateColor: DCommon.Style.error
                    Accessible.name: I18n.tr("Close Window")
                    onClicked: {
                        windowRow.modelData?.close?.();
                        root.close();
                    }
                }
            }
        }
    }

    DMenuDivider {
        visible: root.appData?.type === "grouped" && root.appData.windowCount > 0
    }

    Repeater {
        model: root.desktopEntry?.actions ?? []

        DockMenuItem {
            required property var modelData

            appIcon: modelData.icon || ""
            text: modelData.name || ""
            onClicked: {
                SessionService.launchDesktopAction(root.desktopEntry, modelData);
                root.close();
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

            DMenuDivider {
                visible: jumpGroup.index > 0
            }

            Repeater {
                model: jumpGroup.modelData

                DockMenuItem {
                    required property var modelData

                    text: modelData.text
                    iconName: modelData.icon
                    onClicked: {
                        PopoutService.openSettingsWithTab(modelData.id);
                        root.close();
                    }
                }
            }
        }
    }

    DMenuDivider {
        visible: root.settingsJumpGroups.length > 0 && !root.hidePin
    }

    DMenuDivider {
        visible: {
            if (!root.desktopEntry?.actions || root.desktopEntry.actions.length === 0)
                return false;
            return !root.hidePin || (!root.isDmsWindow && root.desktopEntry && SessionService.nvidiaCommand);
        }
    }

    DockMenuItem {
        visible: !root.hidePin
        iconName: root.appPinned ? "keep_off" : "push_pin"
        text: root.appPinned ? I18n.tr("Unpin from Dock") : I18n.tr("Pin to Dock")
        onClicked: {
            if (!root.appData)
                return;
            if (root.appPinned)
                root.dockApps.removePinnedApp(root.appData.appId);
            else
                root.dockApps.addPinnedApp(root.appData.appId);
            root.close();
        }
    }

    Repeater {
        model: root.folderActions

        DockMenuItem {
            id: folderActionItem
            required property var modelData

            x: modelData.indent ?? 0
            width: parent.width - x
            visible: !modelData.hidden
            text: modelData.text
            iconName: modelData.icon
            trailingIconName: modelData.trailingIcon ?? ""
            onClicked: {
                if (folderActionItem.modelData.keepOpen) {
                    folderActionItem.modelData.action();
                    return;
                }
                root.folderAction.run = folderActionItem.modelData.action;
                root.folderAction.schedule();
                root.close();
            }
        }
    }

    // Deferred: running the action rebuilds the menu that triggered it.
    property DeferredAction folderAction: DeferredAction {
        property var run: null
        onTriggered: {
            const action = run;
            run = null;
            action?.();
        }
    }

    DMenuDivider {
        visible: {
            const hasNvidia = !root.isDmsWindow && root.desktopEntry && SessionService.nvidiaCommand;
            const hasWindow = root.appData && (root.appData.type === "window" || (root.appData.type === "grouped" && root.appData.windowCount > 0));
            const hasPinOption = !root.hidePin;
            const hasContentAbove = hasPinOption || hasNvidia;
            return hasContentAbove && hasWindow;
        }
    }

    DockMenuItem {
        visible: !root.isDmsWindow && root.desktopEntry && SessionService.nvidiaCommand
        iconName: "memory"
        text: I18n.tr("Launch on dGPU")
        onClicked: {
            if (root.desktopEntry)
                SessionService.launchDesktopEntry(root.desktopEntry, true);
            root.close();
        }
    }

    DockMenuItem {
        visible: root.hasRunningWindow && CompositorService.backend.supportsPinWindow
        iconName: "push_pin"
        checked: root.isAlwaysOnTop
        text: I18n.tr("Always on Top")
        onClicked: root.runWindowAction("pin")
    }

    DockMenuItem {
        visible: root.hasRunningWindow && CompositorService.backend.supportsSnapLock
        iconName: "align_horizontal_left"
        checked: root.lockSnap === "left"
        text: I18n.tr("Lock Snap Left")
        onClicked: root.runWindowAction("snapLockLeft")
    }

    DockMenuItem {
        visible: root.hasRunningWindow && CompositorService.backend.supportsSnapLock
        iconName: "align_horizontal_right"
        checked: root.lockSnap === "right"
        text: I18n.tr("Lock Snap Right")
        onClicked: root.runWindowAction("snapLockRight")
    }

    DMenuDivider {
        visible: root.hasRunningWindow && CompositorService.backend.supportsPinWindow
    }

    DockMenuItem {
        visible: root.hasRunningWindow
        iconName: "remove"
        text: I18n.tr("Minimize")
        onClicked: root.toggleWindowMinimize()
    }

    DockMenuItem {
        visible: root.hasRunningWindow
        iconName: "crop_square"
        text: I18n.tr("Maximize")
        onClicked: root.toggleWindowMaximize()
    }

    DockMenuItem {
        visible: root.hasRunningWindow
        iconName: "fullscreen"
        text: I18n.tr("Fullscreen")
        onClicked: root.toggleWindowFullscreen()
    }

    DMenuDivider {
        visible: root.hasRunningWindow
    }

    DockMenuItem {
        visible: root.hasRunningWindow
        danger: true
        iconName: "close"
        text: root.appData && root.appData.type === "grouped" ? I18n.tr("Close All Windows") : I18n.tr("Close Window")
        onClicked: {
            if (root.appData?.type === "window")
                root.appData?.toplevel?.close();
            else if (root.appData?.type === "grouped")
                root.appData?.allWindows?.forEach(window => window.toplevel?.close());
            root.close();
        }
    }

    DockMenuItem {
        visible: root.hasRunningWindow
        danger: true
        iconName: "dangerous"
        text: I18n.tr("Force Close")
        onClicked: root.forceCloseApp()
    }

    DockMenuItem {
        visible: root.dockApps?.surfaceContext?.kind === "dock" && root.options.showEditWidgetsInContextMenu !== false
        iconName: "edit"
        text: I18n.tr("Edit widgets")
        onClicked: {
            root.dockApps.surfaceContext.host.editMode = true;
            root.close();
        }
    }
}
