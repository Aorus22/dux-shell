pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets

Item {
    id: root

    property var values: []
    property var secondaryValues: []
    property color color: SystemMonitorStyle.accent
    property color secondaryColor: SystemMonitorStyle.accentSecondary
    property real maximum: 0
    property int historyLength: 0
    property bool compact: false
    property bool grid: !compact
    property color gridColor: SystemMonitorStyle.dividerColor
    property bool curved: false
    property real fillOpacity: SystemMonitorStyle.adwaita ? 0.14 : Theme.tonalTintAlpha
    property real lineWidth: compact ? Theme.outlineWidth : (SystemMonitorStyle.tahoe ? 1.5 : Theme.outlineWidthFocused)
    property real insetBottom: lineWidth

    readonly property bool isPaper: SystemMonitorStyle.paper
    readonly property int span: Math.max(2, historyLength > 0 ? historyLength : (values?.length ?? 2))
    readonly property real effectiveMax: {
        if (maximum > 0)
            return maximum;
        let m = 1;
        for (const v of values ?? [])
            m = Math.max(m, Number(v) || 0);
        for (const v of secondaryValues ?? [])
            m = Math.max(m, Number(v) || 0);
        return m * 1.1;
    }

    // Deterministic hand-drawn wobble keyed by index so lines never jitter between samples.
    function wobble(index, seed, amp) {
        return (Math.sin(index * 1.73 + seed) * 0.55 + Math.sin(index * 3.19 + seed * 2.1) * 0.30 + Math.sin(index * 5.47 + seed * 0.7) * 0.15) * amp;
    }

    function buildSketchPath(series, seed, closeArea, amp) {
        const w = root.width;
        const h = root.height;
        if (w <= 2 || h <= 2 || !series || series.length < 2)
            return "";
        const maxVal = root.effectiveMax;
        const denom = Math.max(1, root.span - 1);
        const offset = Math.max(0, root.span - series.length);
        const pts = [];
        for (let i = 0; i < series.length; i++) {
            const raw = Math.max(0, Math.min(maxVal, Number(series[i]) || 0));
            const x = ((i + offset) / denom) * w + (i > 0 && i < series.length - 1 ? wobble(i, seed, amp * 0.6) : 0);
            const y = h - (raw / maxVal) * (h - 4) - 2 + wobble(i, seed + 4.3, amp);
            const cy = Math.max(1, Math.min(h - 1, y));
            pts.push([x, cy]);
        }
        let d = "M " + pts[0][0].toFixed(1) + " " + pts[0][1].toFixed(1);
        for (let i = 1; i < pts.length; i++)
            d += " L " + pts[i][0].toFixed(1) + " " + pts[i][1].toFixed(1);
        if (closeArea) {
            d += " L " + pts[pts.length - 1][0].toFixed(1) + " " + h.toFixed(1);
            d += " L " + pts[0][0].toFixed(1) + " " + h.toFixed(1) + " Z";
        }
        return d;
    }

    implicitHeight: compact ? Theme.iconButtonSize : Theme.listItemHeight * 3

    // Horizontal ruled grid lines for all non-compact charts.
    Repeater {
        model: root.grid ? 3 : 0

        Rectangle {
            required property int index

            width: root.width
            height: 1
            y: Math.round((root.height - height) * (index + 1) / 4)
            color: root.gridColor
        }
    }

    // Extra vertical graph-paper grid lines in Paper mode.
    Repeater {
        model: root.isPaper && !root.compact ? 5 : 0

        Rectangle {
            required property int index

            width: 1
            height: root.height
            x: Math.round((root.width - width) * (index + 1) / 6)
            color: Theme.withAlpha(SystemMonitorStyle.paperRule, 0.72)
        }
    }

    // Standard crisp GPU sparkline for Adwaita, Material, and Tahoe.
    DSparkline {
        id: sparkline
        anchors.fill: parent
        visible: !root.isPaper
        values: root.values
        secondaryValues: root.secondaryValues
        lineColor: root.color
        secondaryLineColor: "transparent"
        maximum: root.maximum
        historyLength: root.historyLength
        curved: root.curved
        fillOpacity: root.fillOpacity
        lineWidth: root.lineWidth
        insetBottom: root.insetBottom
    }

    Shape {
        anchors.fill: parent
        visible: !root.isPaper
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.secondaryColor
            strokeWidth: sparkline.lineWidth
            strokeStyle: ShapePath.DashLine
            dashPattern: [4, 3]
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: sparkline.secondaryLinePath
            }
        }
    }

    // Paper mode: GPU CurveRenderer hand-drawn ink chart (double-pass sketch + subtle ink wash).
    Shape {
        anchors.fill: parent
        visible: root.isPaper
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Theme.withAlpha(root.color, 0.14)
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: root.isPaper ? root.buildSketchPath(root.values, 1.1, true, root.compact ? 0.65 : 1.25) : ""
            }
        }

        // Faint offset pencil under-stroke for authentic notebook sketch feel.
        ShapePath {
            strokeColor: Theme.withAlpha(root.color, 0.30)
            strokeWidth: root.compact ? 1 : 1.3
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: root.isPaper && !root.compact ? root.buildSketchPath(root.values, 6.4, false, 1.6) : ""
            }
        }

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.compact ? 1.25 : 2.0
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: root.isPaper ? root.buildSketchPath(root.values, 1.1, false, root.compact ? 0.65 : 1.25) : ""
            }
        }

        ShapePath {
            strokeColor: root.secondaryColor
            strokeWidth: root.compact ? 1.0 : 1.6
            strokeStyle: ShapePath.DashLine
            dashPattern: [5, 3]
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: root.isPaper && (root.secondaryValues?.length ?? 0) >= 2 ? root.buildSketchPath(root.secondaryValues, 3.7, false, root.compact ? 0.55 : 1.1) : ""
            }
        }
    }
}
