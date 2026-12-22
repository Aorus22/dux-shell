pragma ComponentBehavior: Bound

import QtQuick
import qs.Common

// Style-aware boxed/ruled/grouped container for System Monitor stat lists and rows.
Item {
    id: root

    default property alias content: host.data
    property real spacing: SystemMonitorStyle.groupGap
    property real customPaddingH: SystemMonitorStyle.groupPadH
    property real customPaddingV: 0
    property bool flat: false
    property color slotColor: SystemMonitorStyle.cardBg
    property bool showOuterBorder: !flat && (SystemMonitorStyle.adwaita || SystemMonitorStyle.tahoe || SystemMonitorStyle.paper)

    property var _slots: []
    property bool _layingOut: false
    property bool _ready: false

    readonly property bool continuous: SystemMonitorStyle.adwaita || SystemMonitorStyle.tahoe || SystemMonitorStyle.paper || flat
    readonly property real outerRadius: flat ? 0 : SystemMonitorStyle.groupOuterRadius
    readonly property real innerRadius: flat ? 0 : SystemMonitorStyle.groupInnerRadius

    width: parent?.width ?? 0
    implicitHeight: 0
    height: implicitHeight

    onWidthChanged: layout()
    onSpacingChanged: layout()
    onCustomPaddingHChanged: layout()
    onCustomPaddingVChanged: layout()
    onVisibleChanged: layout()
    Component.onCompleted: {
        _ready = true;
        layout();
    }
    Component.onDestruction: _ready = false

    function _sameSlots(a, b) {
        if (a.length !== b.length)
            return false;
        for (let i = 0; i < a.length; i++) {
            if (a[i].y !== b[i].y || a[i].height !== b[i].height)
                return false;
        }
        return true;
    }

    function layout() {
        if (!_ready || !visible || _layingOut)
            return;
        _layingOut = true;
        const items = [];
        for (let i = 0; i < host.children.length; i++) {
            const c = host.children[i];
            if (!c.visible || typeof c.itemAt === "function")
                continue;
            const h = c.implicitHeight > 0 && c.height <= 0 ? c.implicitHeight : c.height;
            if (h <= 0)
                continue;
            items.push(c);
        }
        let y = 0;
        const next = [];
        for (let i = 0; i < items.length; i++) {
            const c = items[i];
            c.x = customPaddingH;
            c.width = Math.max(0, root.width - customPaddingH * 2);
            c.y = y + customPaddingV;
            const h = c.height + customPaddingV * 2;
            next.push({
                "y": y,
                "height": h
            });
            y += h + spacing;
        }
        if (!_sameSlots(_slots, next))
            _slots = next;
        implicitHeight = Math.max(0, y - spacing);
        _layingOut = false;
    }

    // Unified card background for continuous styles (Adwaita, Tahoe, Paper).
    Rectangle {
        anchors.fill: parent
        z: -2
        visible: !root.flat && root.continuous && root._slots.length > 0
        radius: root.outerRadius
        color: root.slotColor
        border.width: root.showOuterBorder ? 1 : 0
        border.color: SystemMonitorStyle.borderColor
    }

    Repeater {
        model: root._slots.length

        Item {
            required property int index
            readonly property var slot: root._slots[index]
            readonly property bool first: index === 0
            readonly property bool last: index === root._slots.length - 1

            z: -1
            x: 0
            y: slot.y
            width: root.width
            height: slot.height

            // Per-row rounded pill slot for Material grouped cards.
            Rectangle {
                anchors.fill: parent
                visible: !root.flat && !root.continuous
                topLeftRadius: parent.first ? root.outerRadius : root.innerRadius
                topRightRadius: parent.first ? root.outerRadius : root.innerRadius
                bottomLeftRadius: parent.last ? root.outerRadius : root.innerRadius
                bottomRightRadius: parent.last ? root.outerRadius : root.innerRadius
                color: root.slotColor
                border.width: Theme.layerOutlineWidth
                border.color: SystemMonitorStyle.borderColor
            }

            // Crisp hairline rule between rows for Adwaita, Tahoe, Paper, and flat lists.
            Rectangle {
                x: SystemMonitorStyle.tahoe ? root.customPaddingH : 0
                y: 0
                width: SystemMonitorStyle.tahoe ? Math.max(0, parent.width - root.customPaddingH * 2) : parent.width
                height: 1
                visible: root.continuous && !parent.first
                color: SystemMonitorStyle.dividerColor
            }
        }
    }

    Item {
        id: host
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.implicitHeight
        onChildrenChanged: root.layout()
    }

    Instantiator {
        model: host.children.length

        QtObject {
            required property int index
            readonly property Item child: host.children[index] ?? null
            readonly property bool childVisible: child?.visible ?? false
            readonly property real childHeight: child?.height ?? 0

            onChildVisibleChanged: root.layout()
            onChildHeightChanged: root.layout()
        }
    }
}
