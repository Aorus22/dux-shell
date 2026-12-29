pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services

// [patch lokal] Click-through foreground falling snow overlay + optional "Hide snow" pill.
// Uses an empty input mask (mask: Region {}) on the fullscreen snow layer so all
// mouse/touch/keyboard input passes straight through to windows underneath.
Scope {
    id: root

    readonly property var service: WindowEffectsService

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData

            PanelWindow {
                id: snowWindow

                screen: screenScope.modelData
                visible: root.service.snowOverlayEnabled
                color: "transparent"

                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: true
                }

                // Fully click-through empty input region
                mask: Region {}

                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "dms:snow-overlay"
                WlrLayershell.exclusiveZone: -1
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                Canvas {
                    id: snowCanvas
                    anchors.fill: parent
                    renderTarget: Canvas.FramebufferObject
                    renderStrategy: Canvas.Cooperative

                    property var flakes: []
                    property real simTime: 0
                    property int targetCount: Math.max(16, Math.round(24 + root.service.snow.intensity * 76))

                    function spawnFlake(randomY) {
                        const w = Math.max(width, 1);
                        const h = Math.max(height, 1);
                        const depth = Math.random(); // 0 = far, 1 = near
                        const baseR = (root.service.snow.flakeSize * 0.24) * (0.45 + depth * 0.95);
                        return {
                            x: Math.random() * w,
                            y: randomY ? (Math.random() * h) : (-baseR * 2 - Math.random() * 24),
                            r: Math.max(1.0, baseR),
                            depth: depth,
                            speed: (22 + depth * 56) * (0.75 + Math.random() * 0.5),
                            swayAmp: 6 + depth * 14,
                            swayFreq: 0.6 + Math.random() * 1.1,
                            phase: Math.random() * Math.PI * 2,
                            alpha: 0.28 + depth * 0.54
                        };
                    }

                    function ensureFlakes() {
                        if (width <= 0 || height <= 0)
                            return;
                        const list = flakes ? flakes.slice() : [];
                        while (list.length < targetCount)
                            list.push(spawnFlake(true));
                        if (list.length > targetCount)
                            list.length = targetCount;
                        flakes = list;
                    }

                    onWidthChanged: ensureFlakes()
                    onHeightChanged: ensureFlakes()
                    onTargetCountChanged: ensureFlakes()

                    Component.onCompleted: ensureFlakes()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (!flakes || flakes.length === 0)
                            return;

                        for (let i = 0; i < flakes.length; i++) {
                            const f = flakes[i];
                            ctx.beginPath();
                            ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                            ctx.fillStyle = "rgba(244, 249, 255, " + f.alpha.toFixed(3) + ")";
                            ctx.fill();
                        }
                    }

                    Timer {
                        id: stepTimer
                        interval: 33 // ~30fps, light on Radeon 610M
                        repeat: true
                        running: snowWindow.visible && root.service.snow.animate
                        onTriggered: {
                            if (snowCanvas.width <= 0 || snowCanvas.height <= 0)
                                return;
                            if (!snowCanvas.flakes || snowCanvas.flakes.length === 0)
                                snowCanvas.ensureFlakes();

                            const dt = 0.033;
                            const speedScale = Math.max(0.0, root.service.snow.fallSpeed);
                            const windRad = root.service.snow.windAngle * Math.PI / 180.0;
                            const windFactor = Math.tan(windRad);
                            const w = snowCanvas.width;
                            const h = snowCanvas.height;

                            snowCanvas.simTime += dt;
                            const t = snowCanvas.simTime;
                            const list = snowCanvas.flakes;
                            const sizeScale = root.service.snow.flakeSize / 6.0;

                            for (let i = 0; i < list.length; i++) {
                                const f = list[i];
                                const dy = f.speed * speedScale * dt;
                                const dx = (dy * windFactor) + Math.cos(t * f.swayFreq + f.phase) * f.swayAmp * dt;
                                f.y += dy;
                                f.x += dx;
                                f.r = Math.max(1.0, (1.44 * sizeScale) * (0.45 + f.depth * 0.95));

                                if (f.y > h + f.r * 2) {
                                    f.y = -f.r * 2;
                                    f.x = Math.random() * w;
                                }
                                if (f.x < -12)
                                    f.x = w + 12;
                                else if (f.x > w + 12)
                                    f.x = -12;
                            }
                            snowCanvas.requestPaint();
                        }
                    }
                }
            }

            // Sleek floating "Hide snow ×" pill on the primary screen (matching reference UI)
            PanelWindow {
                id: hidePillWindow

                readonly property bool isPrimary: Quickshell.screens.length > 0 && screenScope.modelData === Quickshell.screens[0]

                screen: screenScope.modelData
                visible: root.service.snowOverlayEnabled && (SettingsData.snowShowHidePill ?? true) && isPrimary
                color: "transparent"

                anchors {
                    right: true
                    bottom: true
                }
                margins {
                    right: 20
                    bottom: 72
                }
                implicitWidth: pillRect.implicitWidth
                implicitHeight: pillRect.implicitHeight

                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "dms:snow-pill"
                WlrLayershell.exclusiveZone: -1
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                Rectangle {
                    id: pillRect
                    implicitWidth: pillRow.implicitWidth + 24
                    implicitHeight: 30
                    radius: 15
                    color: pillMouse.containsMouse ? Qt.rgba(0.16, 0.18, 0.22, 0.92) : Qt.rgba(0.09, 0.10, 0.13, 0.80)
                    border.width: 1
                    border.color: pillMouse.containsMouse ? Qt.rgba(0.86, 0.93, 1.0, 0.34) : Qt.rgba(0.86, 0.93, 1.0, 0.18)

                    Behavior on color {
                        ColorAnimation {
                            duration: 120
                        }
                    }

                    Row {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: I18n.tr("Hide snow")
                            color: Qt.rgba(0.92, 0.95, 0.99, 0.92)
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "×"
                            color: Qt.rgba(0.76, 0.84, 0.94, 0.85)
                            font.pixelSize: 14
                            font.weight: Font.Normal
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: pillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.service.disableSnow()
                    }
                }
            }
        }
    }
}
