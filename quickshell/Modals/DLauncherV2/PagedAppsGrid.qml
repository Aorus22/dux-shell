pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Modals.DLauncherV2.Components

// GNOME-style paged app grid. Mouse wheel animates one page in/out;
// two-finger touchpad drags track 1:1 and settle using GNOME SwipeTracker
// math (deceleration projection + ease-out cubic duration).
Item {
    id: root

    property var controller: null
    property int columns: 7
    property int rowsPerPage: 4
    property int page: 0
    property bool preloadAdjacentPages: true
    property bool keepPagesLoaded: false
    property color customTextColor: "transparent"
    property Item focusReturnTarget: null

    signal itemRightClicked(var item, real sceneX, real sceneY)

    // All non-header entries from flatModel (both All and Apps modes).
    // Reuse the previous array when items & flatIndex match so reopening
    // the launcher does not tear down and rebuild every tile delegate.
    property var entries: []
    readonly property var _flatModelRef: controller?.flatModel ?? []
    on_FlatModelRefChanged: _syncEntries()
    Component.onCompleted: {
        _syncEntries();
        Qt.callLater(resetToFirstPage);
    }

    function _syncEntries() {
        const fm = _flatModelRef || [];
        const next = [];
        for (let i = 0; i < fm.length; i++) {
            const e = fm[i];
            if (e && !e.isHeader && e.item)
                next.push({
                    "item": e.item,
                    "flatIndex": i
                });
        }
        const prev = entries;
        if (prev.length === next.length) {
            let same = true;
            for (let i = 0; i < next.length; i++) {
                if (prev[i].flatIndex !== next[i].flatIndex || prev[i].item !== next[i].item) {
                    same = false;
                    break;
                }
            }
            if (same)
                return;
        }
        entries = next;
    }

    readonly property int pageSize: Math.max(1, columns * rowsPerPage)
    readonly property int pageCount: Math.max(1, Math.ceil(entries.length / pageSize))

    property real contentMaxWidth: width
    readonly property real contentWidth:
        Math.min(Math.max(1, width), Math.max(1, contentMaxWidth))
    readonly property real cellWidth:
        Math.max(1, Math.floor(contentWidth / columns))
    readonly property real cellHeight: Math.min(156,
        Math.max(96, Math.floor((height - dotsRow.height - Theme.spacingXL * 2) / rowsPerPage)))

    readonly property real dragUnitsPerPage: 100.0
    readonly property real dragVelocityThreshold: 0.6
    readonly property real dragHistoryMs: 150

    property real targetPage: 0
    property real visualPage: 0
    property real rawDragPage: 0
    property int dragStep: 0
    property bool dragActive: false
    property var dragHistory: []

    readonly property real dragSpan: Math.max(1, width)

    function goToPage(target, animate) {
        dragSettle.stop();
        dragActive = false;
        const clamped = Math.max(0, Math.min(pageCount - 1, target));
        if (!animate) {
            pageSettleAnim.stop();
            page = clamped;
            targetPage = clamped;
            visualPage = clamped;
            dragStep = 0;
            _syncGlass();
            return;
        }
        if (pageSettleAnim.running && Math.abs(pageSettleAnim.to - clamped) < 0.001)
            return;
        page = clamped;
        targetPage = clamped;
        if (Math.abs(visualPage - clamped) < 0.001) {
            pageSettleAnim.stop();
            visualPage = clamped;
            dragStep = 0;
            _syncGlass();
            return;
        }
        dragStep = clamped > visualPage ? 1 : -1;
        pageSettleAnim.stop();
        pageSettleAnim.from = visualPage;
        pageSettleAnim.to = clamped;
        pageSettleAnim.duration = Math.max(190,
            Math.min(270, Math.round(210 + Math.abs(clamped - visualPage) * 40)));
        pageSettleAnim.restart();
    }

    function resetToFirstPage() {
        if (!controller || entries.length === 0)
            return;
        const firstFlat = entries[0].flatIndex;
        if (controller.selectedFlatIndex !== firstFlat) {
            controller.selectedFlatIndex = firstFlat;
            if (typeof controller.updateSelectedItem === "function")
                controller.updateSelectedItem();
        }
        if (page === 0 && targetPage === 0 && visualPage === 0 && !dragActive && dragStep === 0 && !pageSettleAnim.running && !dragSettle.running)
            return;
        pageSettleAnim.stop();
        dragSettle.stop();
        page = 0;
        targetPage = 0;
        visualPage = 0;
        rawDragPage = 0;
        dragStep = 0;
        dragActive = false;
        dragHistory = [];
        if (glassHost)
            Qt.callLater(_syncGlass);
    }

    function pageOfFlat(flatIndex) {
        const rel = entries.findIndex(e => e.flatIndex === flatIndex);
        if (rel < 0)
            return -1;
        return Math.floor(rel / pageSize);
    }

    function _selectEntry(relIndex) {
        if (!controller || entries.length === 0)
            return;
        const clamped = Math.max(0, Math.min(entries.length - 1, relIndex));
        const entry = entries[clamped];
        if (!entry)
            return;
        controller.keyboardNavigationActive = true;
        controller.selectedFlatIndex = entry.flatIndex;
        if (typeof controller.updateSelectedItem === "function")
            controller.updateSelectedItem();
        const targetPage = Math.floor(clamped / pageSize);
        if (targetPage !== page)
            goToPage(targetPage, true);
    }

    function handleNavigationKey(event) {
        if (!visible || !controller || entries.length === 0)
            return false;
        const currentRel = entries.findIndex(e => e.flatIndex === controller.selectedFlatIndex);
        const rel = currentRel >= 0 ? currentRel : (page * pageSize);

        switch (event.key) {
        case Qt.Key_Right: {
            const step = I18n.isRtl ? -1 : 1;
            _selectEntry(rel + step);
            event.accepted = true;
            return true;
        }
        case Qt.Key_Left: {
            const step = I18n.isRtl ? 1 : -1;
            _selectEntry(rel + step);
            event.accepted = true;
            return true;
        }
        case Qt.Key_Down: {
            const next = rel + columns;
            if (next < entries.length) {
                _selectEntry(next);
            } else {
                const pageStart = page * pageSize;
                const lastInPage = Math.min(entries.length - 1, pageStart + pageSize - 1);
                if (rel < lastInPage)
                    _selectEntry(lastInPage);
            }
            event.accepted = true;
            return true;
        }
        case Qt.Key_Up: {
            const prev = rel - columns;
            if (prev >= 0)
                _selectEntry(prev);
            event.accepted = true;
            return true;
        }
        case Qt.Key_PageDown:
            if (page + 1 < pageCount) {
                goToPage(page + 1, true);
                _selectEntry((page + 1) * pageSize);
            }
            event.accepted = true;
            return true;
        case Qt.Key_PageUp:
            if (page > 0) {
                goToPage(page - 1, true);
                _selectEntry((page - 1) * pageSize);
            }
            event.accepted = true;
            return true;
        default:
            return false;
        }
    }

    function getSelectedItemPosition() {
        if (controller?.activeFolderId && folderPopupLoader.item)
            return folderPopupLoader.item.selectedCellScenePosition();
        const rel = entries.findIndex(e => e.flatIndex === controller?.selectedFlatIndex);
        if (rel < 0)
            return mapToItem(null, width / 2, height / 2);
        const slot = rel % pageSize;
        const rowsOnPage = Math.ceil(Math.min(pageSize, entries.length - page * pageSize) / columns);
        const top = (height - (dotsRow.height + Theme.spacingL) - rowsOnPage * cellHeight) / 2;
        const column = I18n.isRtl ? columns - 1 - slot % columns : slot % columns;
        const left = (width - columns * cellWidth) / 2;
        return mapToItem(null, left + (column + 0.5) * cellWidth, top + (Math.floor(slot / columns) + 0.5) * cellHeight);
    }

    function _applyRubberBandPage(rawPage) {
        const lower = 0;
        const upper = Math.max(0, pageCount - 1);
        if (rawPage >= lower && rawPage <= upper)
            return rawPage;
        const maxStretch = 0.14;
        if (rawPage < lower) {
            const over = lower - rawPage;
            return lower - maxStretch * (1 - 1 / (1 + over / maxStretch));
        }
        const over = rawPage - upper;
        return upper + maxStretch * (1 - 1 / (1 + over / maxStretch));
    }

    function beginDrag() {
        if (!visible || pageCount < 1)
            return;
        pageSettleAnim.stop();
        dragActive = true;
        rawDragPage = visualPage;
        targetPage = visualPage;
        dragHistory = [];
        dragSettle.restart();
    }

    function dragBy(deltaUnits) {
        if (!visible || pageCount < 1 || deltaUnits === 0)
            return;
        if (!dragActive)
            beginDrag();
        if (!dragActive)
            return;

        dragSettle.restart();
        const now = Date.now();
        const pageDelta = -deltaUnits / dragUnitsPerPage;

        const cutoff = now - dragHistoryMs;
        const history = dragHistory.filter(entry => entry.t >= cutoff);
        history.push({
            "t": now,
            "d": pageDelta
        });
        if (history.length > 64)
            history.shift();
        dragHistory = history;

        rawDragPage = Math.max(-0.65,
            Math.min(pageCount - 1 + 0.65, rawDragPage + pageDelta));
        targetPage = _applyRubberBandPage(rawDragPage);
        dragStep = targetPage > page + 0.001 ? 1 : (targetPage < page - 0.001 ? -1 : 0);
    }

    function endDrag() {
        if (!dragActive)
            return;
        dragSettle.stop();
        pageSettleAnim.stop();
        dragActive = false;

        const velocity = dragVelocity();
        const dest = projectedDestPage(targetPage, velocity);
        const isOverscroll = targetPage < 0 || targetPage > pageCount - 1;

        page = dest;
        targetPage = dest;

        const remaining = Math.abs(dest - visualPage);
        if (remaining < 0.001) {
            visualPage = dest;
            dragStep = 0;
            Qt.callLater(_syncGlass);
            return;
        }

        const speed = Math.abs(velocity);
        let duration;
        if (isOverscroll) {
            duration = 210;
        } else if (speed > dragVelocityThreshold) {
            duration = Math.max(170, Math.min(280, Math.round(250 - Math.min(80, speed * 22))));
        } else {
            duration = Math.max(190, Math.min(280, Math.round(190 + remaining * 90)));
        }

        dragStep = dest > visualPage ? 1 : -1;
        pageSettleAnim.stop();
        pageSettleAnim.from = visualPage;
        pageSettleAnim.to = dest;
        pageSettleAnim.duration = duration;
        pageSettleAnim.restart();
    }

    function dragVelocity() {
        const cutoff = Date.now() - dragHistoryMs;
        const history = dragHistory.filter(entry => entry.t >= cutoff);
        if (history.length < 2)
            return 0;
        const first = history[0];
        const last = history[history.length - 1];
        const period = last.t - first.t;
        if (period <= 0)
            return 0;
        let total = 0;
        for (let i = 1; i < history.length; i++)
            total += history[i].d;
        return (total / period) * 1000.0;
    }

    function projectedDestPage(currentPagePos, velocity) {
        const maxPage = Math.max(0, pageCount - 1);
        const clampedPos = Math.max(0, Math.min(maxPage, currentPagePos));
        if (velocity >= dragVelocityThreshold)
            return Math.min(maxPage, Math.floor(clampedPos) + 1);
        if (velocity <= -dragVelocityThreshold)
            return Math.max(0, Math.ceil(clampedPos) - 1);
        return Math.round(clampedPos);
    }

    onPageCountChanged: {
        if (page > pageCount - 1) {
            page = Math.max(0, pageCount - 1);
            targetPage = page;
            visualPage = page;
        }
    }
    onPageChanged: Qt.callLater(_syncGlass)
    onWidthChanged: Qt.callLater(_syncGlass)
    onHeightChanged: Qt.callLater(_syncGlass)
    onGlassTilesChanged: Qt.callLater(_syncGlass)
    onVisibleChanged: {
        if (visible) {
            Qt.callLater(_syncGlass);
            return;
        }
        dragSettle.stop();
        pageSettleAnim.stop();
        dragActive = false;
        dragStep = 0;
        rawDragPage = page;
        targetPage = page;
        visualPage = page;
        dragHistory = [];
    }

    Connections {
        target: root.controller
        ignoreUnknownSignals: true

        function onActiveChanged() {
            if (root.controller && root.controller.active)
                Qt.callLater(root.resetToFirstPage);
        }

        function onSelectedFlatIndexChanged() {
            if (!root.controller)
                return;
            if (root.controller.keyboardNavigationActive) {
                const target = root.pageOfFlat(root.controller.selectedFlatIndex);
                if (target >= 0 && target !== root.page)
                    root.goToPage(target, true);
            }
            Qt.callLater(root._syncGlass);
        }
    }

    FrameAnimation {
        running: root.dragActive
        onTriggered: {
            const dt = Math.min(Math.max(0, frameTime), 1 / 45);
            const alpha = 1 - Math.exp(-32.0 * dt);
            root.visualPage += (root.targetPage - root.visualPage) * alpha;
        }
    }

    NumberAnimation {
        id: pageSettleAnim
        target: root
        property: "visualPage"
        duration: 240
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.16, 1.0, 0.3, 1.0]
        onFinished: {
            root.dragStep = 0;
            Qt.callLater(root._syncGlass);
        }
    }

    Timer {
        id: dragSettle
        interval: 220
        repeat: false
        onTriggered: root.endDrag()
    }

    Item {
        id: pagerViewport
        anchors.fill: parent
        clip: true
        opacity: root.activeFolderId ? 0.25 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
                easing.type: Easing.OutCubic
            }
        }

        Repeater {
            model: root.pageCount
            delegate: Item {
                id: pageContainer
                required property int index
                readonly property var itemsForPage: root.entries.slice(
                    index * root.pageSize,
                    Math.min(root.entries.length, (index + 1) * root.pageSize))
                readonly property real distFromVisual: Math.abs(index - root.visualPage)

                x: (index - root.visualPage) * root.dragSpan
                y: 0
                width: pagerViewport.width
                height: pagerViewport.height
                visible: distFromVisual < 1.05

                Loader {
                    id: pageLoader
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -(dotsRow.height + Theme.spacingL) / 2
                    asynchronous: index !== 0 && pageContainer.distFromVisual >= 0.5
                    active: (root.visible || root.keepPagesLoaded) && (
                        index === 0
                        || (root.preloadAdjacentPages && (root.pageCount <= 6 || Math.abs(index - root.page) <= 2))
                        || pageContainer.distFromVisual < 1.2
                    )
                    sourceComponent: pageGridComponent
                    onLoaded: item.items = Qt.binding(() => pageContainer.itemsForPage)
                }
            }
        }
    }

    Component {
        id: pageGridComponent
        Grid {
            id: gridArea
            property var items: []
            columns: root.columns
            columnSpacing: 0
            rowSpacing: 0
            Repeater {
                model: gridArea.items
                delegate: appCellComponent
            }
        }
    }

    Component {
        id: appCellComponent
        Item {
            id: cell
            required property var modelData
            required property int index

            readonly property int flatIndex: modelData?.flatIndex ?? -1
            readonly property bool selected: (root.controller?.keyboardNavigationActive ?? false)
                && flatIndex === root.controller?.selectedFlatIndex
            readonly property bool tileHovered: tile.isHovered
            readonly property bool floated: root.glassTiles
                && !root.dragActive && root.dragStep === 0
                && (cell.selected || cell.tileHovered)

            width: root.cellWidth
            height: root.cellHeight

            Component.onCompleted: {
                if (root.glassHost) {
                    root.registerCell(cell);
                    if (selected || tileHovered)
                        Qt.callLater(root._syncGlass);
                }
            }
            Component.onDestruction: if (root.glassHost) root.unregisterCell(cell)
            onSelectedChanged: {
                if (root.glassHost && (selected || root._selectedCell === cell))
                    root._syncGlass();
            }
            onTileHoveredChanged: {
                if (root.glassHost && (tileHovered || root._hoverCell === cell))
                    Qt.callLater(root._syncGlass);
            }

            Item {
                anchors.fill: parent
                anchors.margins: Theme.spacingS
                visible: cell.selected && !cell.floated

                readonly property bool paperStyle: DesignSystem.paper || (SettingsData.paperModeEnabled ?? false)

                Loader {
                    anchors.fill: parent
                    anchors.margins: -3
                    active: cell.selected && !root.glassTiles && parent.paperStyle
                    sourceComponent: PaperSurface {
                        seed: 31.4 + (cell.flatIndex % 17) * 2.3
                        roughness: Math.min(4.2, SettingsData.paperTearRoughness ?? 5.0)
                        grainStrength: SettingsData.paperGrain ?? 0.04
                        paperColor: DesignSystem.isLightMode ? "#FAF5E8" : DesignSystem.cardBg
                        showTape: SettingsData.paperShowTape ?? true
                        tapeCorner: "topRight"
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    visible: !parent.paperStyle
                    radius: DesignSystem.material ? Theme.cornerRadiusL : DesignSystem.cardRadius
                    color: {
                        const base = DesignSystem.material ? Theme.selectedContainer : DesignSystem.selectedFill;
                        return DesignSystem.material && Theme.blurLayersActive ? Theme.withAlpha(base, 0.55) : base;
                    }
                    border.width: DesignSystem.tahoe ? DesignSystem.borderWidth : 0
                    border.color: DesignSystem.tahoe ? DesignSystem.borderStrong : "transparent"
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Math.max(0, (DesignSystem.material ? Theme.cornerRadiusL : DesignSystem.cardRadius) - 1)
                    visible: Theme.blurLayersActive && !parent.paperStyle
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Theme.withAlpha(Theme.surfaceBright, 0.12)
                        }
                        GradientStop {
                            position: 0.35
                            color: "transparent"
                        }
                    }
                }
            }

            LauncherTile {
                id: tile

                anchors.fill: parent
                externalHighlight: true
                customTextColor: root.customTextColor
                item: cell.modelData?.item ?? null
                isSelected: cell.selected
                controller: root.controller
                flatIndex: cell.flatIndex
                opacity: cell.floated ? 0 : 1
                onClicked: root.controller?.executeItem(cell.modelData?.item)
                onRightClicked: (sceneX, sceneY) => root.itemRightClicked(cell.modelData?.item ?? null, sceneX, sceneY)
            }
        }
    }

    property Item glassHost: null
    property var glassScreen: null
    property bool glassVisible: true

    // Disable separate WlrLayer.Overlay PanelWindows (caused 1-2 frame blink on handoff).
    readonly property bool glassTiles: false

    property var _cells: []
    property var _selectedCell: null
    property var _hoverCell: null
    property int _glassTick: 0

    readonly property var selectedGlassItem: _selectedCell
        ? (_selectedCell.modelData?.item ?? null) : null
    readonly property var hoverGlassItem: _hoverCell
        ? (_hoverCell.modelData?.item ?? null) : null

    function registerCell(cell) {
        if (!glassHost)
            return;
        if (_cells.indexOf(cell) < 0)
            _cells.push(cell);
    }

    function unregisterCell(cell) {
        if (!glassHost && _cells.length === 0)
            return;
        _cells = _cells.filter(c => c !== cell);
        let changed = false;
        if (_selectedCell === cell) { _selectedCell = null; changed = true; }
        if (_hoverCell === cell) { _hoverCell = null; changed = true; }
        if (changed)
            _glassTick++;
    }

    function _cellRect(cell) {
        if (!cell || !glassHost)
            return Qt.rect(0, 0, 0, 0);
        const p = cell.mapToItem(glassHost, 0, 0);
        const m = Theme.spacingS;
        return Qt.rect(Math.round(p.x + m), Math.round(p.y + m),
            Math.max(1, Math.round(cell.width - 2 * m)),
            Math.max(1, Math.round(cell.height - 2 * m)));
    }

    readonly property rect selectedGlassRect: {
        _glassTick;
        return glassTiles ? _cellRect(_selectedCell) : Qt.rect(0, 0, 0, 0);
    }
    readonly property rect hoverGlassRect: {
        _glassTick;
        if (!glassTiles || !_hoverCell || _hoverCell === _selectedCell)
            return Qt.rect(0, 0, 0, 0);
        return _cellRect(_hoverCell);
    }

    // Event-driven: called only when selection/hover/page changes, without a 60Hz polling timer.
    function _syncGlass() {
        if (!glassTiles || !visible)
            return;
        let sel = null;
        let hov = null;
        for (let i = 0; i < _cells.length; i++) {
            const c = _cells[i];
            if (!c.visible)
                continue;
            if (c.selected && !sel) sel = c;
            if (c.tileHovered && !hov) hov = c;
        }
        _selectedCell = sel;
        _hoverCell = hov;
        _glassTick++;
    }

    Loader {
        active: root.glassTiles
        sourceComponent: glassWindowsComponent

        Component {
            id: glassWindowsComponent

            Item {
                PanelWindow {
                    id: selectedGlass

                    screen: root.glassScreen ?? Quickshell.screens[0]
                    visible: root.glassTiles && !root.dragActive && root.dragStep === 0
                        && root.selectedGlassRect.width > 1
                    color: "transparent"

                    anchors { top: true; left: true }
                    implicitWidth: root.selectedGlassRect.width
                    implicitHeight: root.selectedGlassRect.height

                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.namespace: "dms:app-tile-glass:selected"
                    WlrLayershell.exclusiveZone: -1
                    WlrLayershell.exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    WlrLayershell.margins {
                        left: root.selectedGlassRect.x
                        top: root.selectedGlassRect.y
                    }

                    BackgroundEffect.blurRegion: selectedGlassRegion
                    Region {
                        id: selectedGlassRegion
                        width: selectedGlass.width
                        height: selectedGlass.height
                    }
                    onWidthChanged: selectedGlassRegion.changed()
                    onHeightChanged: selectedGlassRegion.changed()

                    mask: Region {}

                    LauncherTile {
                        anchors.fill: parent
                        externalHighlight: false
                        isSelected: true
                        item: root.selectedGlassItem
                        controller: root.controller
                        flatIndex: root._selectedCell ? root._selectedCell.flatIndex : -1
                    }
                }

                PanelWindow {
                    id: hoverGlass

                    screen: root.glassScreen ?? Quickshell.screens[0]
                    visible: root.glassTiles && !root.dragActive && root.dragStep === 0
                        && root.hoverGlassRect.width > 1
                    color: "transparent"

                    anchors { top: true; left: true }
                    implicitWidth: root.hoverGlassRect.width
                    implicitHeight: root.hoverGlassRect.height

                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.namespace: "dms:app-tile-glass:hover"
                    WlrLayershell.exclusiveZone: -1
                    WlrLayershell.exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    WlrLayershell.margins {
                        left: root.hoverGlassRect.x
                        top: root.hoverGlassRect.y
                    }

                    BackgroundEffect.blurRegion: hoverGlassRegion
                    Region {
                        id: hoverGlassRegion
                        width: hoverGlass.width
                        height: hoverGlass.height
                    }
                    onWidthChanged: hoverGlassRegion.changed()
                    onHeightChanged: hoverGlassRegion.changed()

                    mask: Region {}

                    LauncherTile {
                        anchors.fill: parent
                        externalHighlight: false
                        isSelected: false
                        customTextColor: root.customTextColor
                        item: root.hoverGlassItem
                        controller: root.controller
                        flatIndex: root._hoverCell ? root._hoverCell.flatIndex : -1
                    }
                }
            }
        }
    }

    readonly property string activeFolderId: controller?.activeFolderId ?? ""
    property bool _folderPopupShown: false

    onActiveFolderIdChanged: {
        if (activeFolderId) {
            _folderPopupShown = visible;
            return;
        }
        if (!folderPopupLoader.item?.close())
            _folderPopupShown = false;
    }

    function _hideFolderPopup() {
        if (!activeFolderId)
            _folderPopupShown = false;
    }

    // Folders open centred over the grid
    function cellSceneRect(flatIndex, itemId) {
        return null;
    }

    Connections {
        target: root.controller
        ignoreUnknownSignals: true
        function onFolderOpened(folderId) {
            folderPopupLoader.item?.open(folderId);
        }
    }

    Loader {
        id: folderPopupLoader
        anchors.fill: parent
        z: 102
        active: root._folderPopupShown
        sourceComponent: FolderPopup {
            controller: root.controller
            host: root
            showScrim: false
            focusReturnTarget: root.focusReturnTarget
            animationsEnabled: root.visible && (root.controller?.active ?? false)
            onDismissed: Qt.callLater(root._hideFolderPopup)
            onMemberRightClicked: (item, sceneX, sceneY) => root.itemRightClicked(item, sceneX, sceneY)
        }
    }

    Connections {
        target: AppGridPageService
        function onPageRequested(step) {
            if (!root.visible)
                return;
            root.goToPage(root.page + step, true);
        }
        function onDragStarted() {
            if (Date.now() - wheelHandler.lastVerticalMs < 250)
                return;
            root.beginDrag();
        }
        function onDragUpdated(dx) {
            if (Date.now() - wheelHandler.lastVerticalMs < 250)
                return;
            root.dragBy(Number(dx) || 0);
        }
        function onDragEnded() {
            root.endDrag();
        }
    }

    WheelHandler {
        id: wheelHandler
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real accumulated: 0
        property real lastStepMs: 0
        property real lastVerticalMs: 0

        onWheel: event => {
            if (event.phase === Qt.ScrollBegin) {
                accumulated = 0;
                return;
            }
            if (event.phase === Qt.ScrollEnd) {
                accumulated = 0;
                root.endDrag();
                return;
            }
            if (event.phase === Qt.ScrollMomentum) {
                event.accepted = true;
                return;
            }

            const isTouchpadPhase = event.phase === Qt.ScrollUpdate;
            const ay = event.angleDelta.y;
            const ax = event.angleDelta.x;
            const py = event.pixelDelta.y;
            const px = event.pixelDelta.x;

            if (isTouchpadPhase) {
                // Horizontal touchpad swipe arrives through AppGridPageService.drag.
                const verticalDominant = (py !== 0 || px !== 0)
                    ? Math.abs(py) > Math.abs(px) * 1.25
                    : Math.abs(ay) > Math.abs(ax) * 1.25;
                if (!verticalDominant || root.dragActive)
                    return;
            }

            let delta = 0;
            let threshold = 120;
            if (isTouchpadPhase && (py !== 0 || px !== 0)) {
                delta = Math.abs(py) >= Math.abs(px) ? py : px;
                threshold = 60;
            } else if (ay !== 0 || ax !== 0) {
                delta = Math.abs(ay) >= Math.abs(ax) ? ay : ax;
            } else if (py !== 0 || px !== 0) {
                delta = Math.abs(py) >= Math.abs(px) ? py : px;
                threshold = 60;
            }
            if (delta === 0)
                return;

            const now = Date.now();
            if (Math.abs(py) >= Math.abs(px) && Math.abs(ay) >= Math.abs(ax))
                lastVerticalMs = now;

            if ((accumulated > 0 && delta < 0) || (accumulated < 0 && delta > 0))
                accumulated = 0;

            if (isTouchpadPhase && now - lastStepMs < 200) {
                accumulated = 0;
                event.accepted = true;
                return;
            }

            accumulated += delta;
            if (Math.abs(accumulated) < threshold) {
                event.accepted = true;
                return;
            }

            const step = accumulated < 0 ? 1 : -1;
            accumulated = 0;
            lastStepMs = now;
            root.goToPage(root.page + step, true);
            event.accepted = true;
        }
    }

    Item {
        id: dotsRow
        readonly property real dotSize: 8
        readonly property real dotHitWidth: dotSize + 6
        readonly property real dotGap: Theme.spacingS
        readonly property real totalWidth: root.pageCount * dotHitWidth
            + Math.max(0, root.pageCount - 1) * dotGap
        readonly property real position: Math.max(0,
            Math.min(root.pageCount - 1, root.visualPage))
        width: totalWidth
        height: 20
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 64
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.pageCount > 1

        Row {
            anchors.centerIn: parent
            spacing: dotsRow.dotGap

            Repeater {
                model: root.pageCount

                Item {
                    required property int index
                    width: dotsRow.dotHitWidth
                    height: dotsRow.height
                    Rectangle {
                        anchors.centerIn: parent
                        width: dotsRow.dotSize
                        height: dotsRow.dotSize
                        radius: width / 2
                        color: Theme.withAlpha(Theme.onSurface,
                            dotArea.containsMouse ? 0.65 : 0.35)
                    }
                    MouseArea {
                        id: dotArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.goToPage(parent.index, true)
                    }
                }
            }
        }

        Rectangle {
            id: activeDot
            width: 20
            height: dotsRow.dotSize
            radius: height / 2
            color: DesignSystem.accentColor
            y: (dotsRow.height - height) / 2
            x: dotsRow.position * (dotsRow.dotHitWidth + dotsRow.dotGap)
                + dotsRow.dotHitWidth / 2 - width / 2
        }
    }
}
