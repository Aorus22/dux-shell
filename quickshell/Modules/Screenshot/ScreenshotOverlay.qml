pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.Modules.Screenshot

// Overlay screenshot ala GNOME Shell.
//
// Seluruh layar menampilkan frame beku (diambil grim sebelum overlay tampil),
// diberi dim. Area yang akan diambil ditampilkan tanpa dim lewat clip kedua
// dari gambar yang sama, jadi hasilnya persis seperti yang terlihat.
Scope {
    id: root

    readonly property var service: ScreenshotService

    // Panel harus di-map SETELAH surface overlay selesai ter-commit ke
    // compositor: keduanya sama-sama di WlrLayer.Overlay, sehingga yang
    // terakhir ter-map berada di paling atas. Jika dibuka bersamaan saat
    // uiVisible=true, panelWindow (ringan) bisa ter-commit lebih dulu daripada
    // overlay (memuat gambar layar penuh) dan akhirnya tertimbun overlay.
    property bool panelReady: false

    Timer {
        id: panelRevealDelay
        interval: 45
        repeat: false
        onTriggered: {
            if (root.service.uiVisible)
                root.panelReady = true;
        }
    }

    Connections {
        target: root.service

        function onUiVisibleChanged() {
            if (root.service.uiVisible) {
                root.panelReady = false;
                panelRevealDelay.restart();
            } else {
                panelRevealDelay.stop();
                root.panelReady = false;
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: overlay

            required property var modelData

            readonly property bool onTargetScreen: root.service.screenName === ""
                || root.service.screenName === modelData.name

            readonly property var region: root.service.currentRegion()
            readonly property bool hasRegion: region.w > 0 && region.h > 0
            // Hanya animasi masuk. Saat capture, overlay harus hilang
            // seketika (kalau fade-out, frame yang di-grim masih menangkap
            // bayangan bar/dock dari frame beku).
            property real reveal: 0

            NumberAnimation {
                id: appearAnimation
                target: overlay
                property: "reveal"
                from: 0
                to: 1
                duration: 170
                easing.type: Easing.OutCubic
            }

            screen: modelData
            // Surface baru dipetakan setelah frame beku selesai diambil
            // (uiVisible=true). Kalau dipetakan lebih awal dengan
            // WlrKeyboardFocus.Exclusive, compositor langsung memindahkan fokus
            // keyboard sebelum grim berjalan sehingga popup/context menu
            // (mis. klik kanan browser) langsung tertutup sebelum sempat
            // terfoto.
            visible: root.service.uiVisible && overlay.onTargetScreen
            color: "transparent"
            anchors {
                top: true
                left: true
                right: true
                bottom: true
            }
            // Overlay: bar, dock, dan popout DMS memang di layer Overlay, dan
            // di mode screenshot semuanya diperlakukan sama seperti aplikasi
            // lain -- ikut dipudarkan. Frame beku sudah memuat semuanya, jadi
            // yang terlihat di luar area seleksi adalah versi redupnya.
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "dms:screenshot"
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            onVisibleChanged: {
                if (visible) {
                    appearAnimation.stop();
                    reveal = 0;
                    Qt.callLater(() => {
                        appearAnimation.restart();
                        keyboardScope.forceActiveFocus();
                    });
                } else {
                    appearAnimation.stop();
                    reveal = 0;
                }
            }

            // PanelWindow bukan Item: opacity/animasi harus di dalam.
            Item {
                id: stage

                anchors.fill: parent
                opacity: overlay.reveal

            // ----------------------------------------------------------
            // Frame beku
            // ----------------------------------------------------------
            Image {
                id: backdrop

                anchors.fill: parent
                source: root.service.uiVisible ? root.service.frozenPath : ""
                fillMode: Image.Stretch
                smooth: true
                mipmap: true
                cache: false
                asynchronous: false
            }

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.55
            }

            // Area terpilih: gambar yang sama tanpa dim.
            Item {
                id: bright

                x: overlay.region.x
                y: overlay.region.y
                width: overlay.region.w
                height: overlay.region.h
                visible: overlay.hasRegion
                clip: true

                Image {
                    x: -bright.x
                    y: -bright.y
                    width: overlay.width
                    height: overlay.height
                    source: root.service.frozenPath
                    fillMode: Image.Stretch
                    smooth: true
                    mipmap: true
                    cache: false
                    asynchronous: false
                }
            }

            Rectangle {
                id: selectionBorder

                x: overlay.region.x
                y: overlay.region.y
                width: overlay.region.w
                height: overlay.region.h
                visible: root.service.mode !== "screen"
                    && overlay.hasRegion
                color: "transparent"
                border.width: 1.5
                border.color: Theme.primary
                antialiasing: true
            }

            // Empat titik sudut seperti GNOME (hanya di mode Selection).
            Repeater {
                model: (root.service.mode === "selection"
                    && root.service.selectionValid) ? 4 : 0

                delegate: Rectangle {
                    required property int index

                    width: 12
                    height: 12
                    radius: 6
                    color: Theme.primary
                    border.width: 1
                    border.color: "#33000000"
                    x: overlay.region.x
                        + (index % 2 === 0 ? -6 : overlay.region.w - 6)
                    y: overlay.region.y
                        + (index < 2 ? -6 : overlay.region.h - 6)
                }
            }

            // Judul window yang sedang disorot (mode Window).
            Rectangle {
                id: windowLabel

                readonly property var win: root.service.hoverWindow

                visible: root.service.mode === "window" && !!win
                    && overlay.hasRegion
                x: Math.max(8, Math.min(overlay.region.x,
                    overlay.width - width - 8))
                y: Math.max(8, overlay.region.y - 34)
                width: Math.min(labelText.implicitWidth + 22, 460)
                height: 26
                radius: PopoutMetrics.tooltipRadius
                color: PopoutMetrics.tooltipColor
                border.width: 1
                border.color: PopoutMetrics.tooltipBorderColor

                Text {
                    id: labelText

                    anchors.centerIn: parent
                    width: parent.width - 22
                    text: windowLabel.win?.title || ""
                    color: PopoutMetrics.tooltipTextColor
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            // ----------------------------------------------------------
            // Input seleksi
            // ----------------------------------------------------------
            MouseArea {
                id: canvas

                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                hoverEnabled: true
                cursorShape: {
                    if (root.service.mode === "window")
                        return Qt.PointingHandCursor;
                    if (canvas.dragMode === "move")
                        return Qt.SizeAllCursor;
                    if (canvas.dragMode === "tl" || canvas.dragMode === "br")
                        return Qt.SizeFDiagCursor;
                    if (canvas.dragMode === "tr" || canvas.dragMode === "bl")
                        return Qt.SizeBDiagCursor;
                    if (canvas.dragMode === "l" || canvas.dragMode === "r")
                        return Qt.SizeHorCursor;
                    if (canvas.dragMode === "t" || canvas.dragMode === "b")
                        return Qt.SizeVerCursor;
                    return Qt.CrossCursor;
                }

                property string dragMode: ""
                property point origin
                property var baseRect: null
                property real pressX: 0
                property real pressY: 0

                function handleAt(px, py) {
                    const r = root.service.selection;
                    if (!root.service.selectionValid || r.w < 6 || r.h < 6)
                        return "";
                    const reach = 11;
                    const nearL = Math.abs(px - r.x) <= reach;
                    const nearR = Math.abs(px - (r.x + r.w)) <= reach;
                    const nearT = Math.abs(py - r.y) <= reach;
                    const nearB = Math.abs(py - (r.y + r.h)) <= reach;
                    if (px < r.x - reach || px > r.x + r.w + reach
                            || py < r.y - reach || py > r.y + r.h + reach)
                        return "";
                    if (nearL && nearT)
                        return "tl";
                    if (nearR && nearT)
                        return "tr";
                    if (nearL && nearB)
                        return "bl";
                    if (nearR && nearB)
                        return "br";
                    if (nearL)
                        return "l";
                    if (nearR)
                        return "r";
                    if (nearT)
                        return "t";
                    if (nearB)
                        return "b";
                    if (px > r.x && px < r.x + r.w && py > r.y && py < r.y + r.h)
                        return "move";
                    return "";
                }

                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        root.service.cancel();
                        return;
                    }
                    if (root.service.mode === "window") {
                        root.service.hoverWindowAt(mouse.x, mouse.y);
                        return;
                    }
                    // Mode Screen = seluruh layar, jadi drag biasanya diabaikan.
                    // Di mode rekam itu menjebak: layar tidak diperedup sehingga
                    // tidak terlihat bedanya, lalu drag tidak menghasilkan apa
                    // pun dan shutter merekam layar penuh. Kalau pengguna
                    // men-drag, anggap ia ingin area tertentu: pindah ke
                    // Selection supaya chip ikut berubah dan kotaknya terlihat.
                    if (root.service.mode === "screen") {
                        if (root.service.captureMode !== "record")
                            return;
                        root.service.setMode("selection");
                    }

                    canvas.pressX = mouse.x;
                    canvas.pressY = mouse.y;
                    const handle = canvas.handleAt(mouse.x, mouse.y);
                    if (handle !== "") {
                        canvas.dragMode = handle;
                        canvas.baseRect = root.service.selection;
                        return;
                    }
                    canvas.dragMode = "new";
                    canvas.origin = Qt.point(mouse.x, mouse.y);
                    root.service.setSelection(mouse.x, mouse.y, 0, 0);
                }

                onPositionChanged: mouse => {
                    if (root.service.mode === "window") {
                        root.service.hoverWindowAt(mouse.x, mouse.y);
                        return;
                    }
                    if (!canvas.pressed || canvas.dragMode === "")
                        return;

                    if (canvas.dragMode === "new") {
                        root.service.setSelection(canvas.origin.x,
                            canvas.origin.y,
                            mouse.x - canvas.origin.x,
                            mouse.y - canvas.origin.y);
                        return;
                    }

                    const base = canvas.baseRect;
                    if (!base)
                        return;
                    const dx = mouse.x - canvas.pressX;
                    const dy = mouse.y - canvas.pressY;
                    let x = base.x;
                    let y = base.y;
                    let w = base.w;
                    let h = base.h;

                    if (canvas.dragMode === "move") {
                        x = Math.max(0, Math.min(base.x + dx,
                            overlay.width - base.w));
                        y = Math.max(0, Math.min(base.y + dy,
                            overlay.height - base.h));
                    } else {
                        if (canvas.dragMode.indexOf("l") >= 0) {
                            const nx = Math.max(0, Math.min(base.x + dx,
                                base.x + base.w - 1));
                            w = base.w - (nx - base.x);
                            x = nx;
                        }
                        if (canvas.dragMode.indexOf("r") >= 0)
                            w = Math.max(1, Math.min(base.w + dx,
                                overlay.width - base.x));
                        if (canvas.dragMode.indexOf("t") >= 0) {
                            const ny = Math.max(0, Math.min(base.y + dy,
                                base.y + base.h - 1));
                            h = base.h - (ny - base.y);
                            y = ny;
                        }
                        if (canvas.dragMode.indexOf("b") >= 0)
                            h = Math.max(1, Math.min(base.h + dy,
                                overlay.height - base.y));
                    }
                    root.service.setSelectionRect({
                        x: x, y: y, w: w, h: h
                    });
                }

                onReleased: mouse => {
                    if (mouse.button === Qt.RightButton)
                        return;
                    // Mode screen/window: klik-lepas = capture langsung.
                    // Di mode video jangan: merekam baru mulai lewat shutter,
                    // dan klik di layar tidak boleh diam-diam mengambil foto.
                    if (root.service.mode === "window"
                            || root.service.mode === "screen") {
                        canvas.dragMode = "";
                        if (root.service.captureMode === "screenshot")
                            root.service.capture();
                        return;
                    }
                    if (canvas.dragMode === "new") {
                        const s = root.service.selection;
                        if (s.w < 6 || s.h < 6) {
                            root.service.selectionValid = false;
                            root.service.selection = root.service.emptyRect();
                        }
                    }
                    canvas.dragMode = "";
                    canvas.baseRect = null;
                }

                onDoubleClicked: root.service.capture()
            }

            // ----------------------------------------------------------
            // Keyboard
            // ----------------------------------------------------------
            FocusScope {
                id: keyboardScope

                anchors.fill: parent
                focus: true

                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Escape:
                        root.service.cancel();
                        event.accepted = true;
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                    case Qt.Key_Space:
                        root.service.primaryAction();
                        event.accepted = true;
                        break;
                    case Qt.Key_C:
                        if (event.modifiers & Qt.ControlModifier) {
                            root.service.capture();
                            event.accepted = true;
                        }
                        break;
                    case Qt.Key_Tab:
                    case Qt.Key_Backtab:
                        root.service.nextMode(event.key === Qt.Key_Tab ? 1 : -1);
                        event.accepted = true;
                        break;
                    case Qt.Key_Left:
                    case Qt.Key_Right:
                    case Qt.Key_Up:
                    case Qt.Key_Down:
                        if (root.service.mode === "selection"
                                && root.service.selectionValid) {
                            const step = event.modifiers & Qt.ShiftModifier ? 10 : 1;
                            const dx = event.key === Qt.Key_Left ? -step
                                : event.key === Qt.Key_Right ? step : 0;
                            const dy = event.key === Qt.Key_Up ? -step
                                : event.key === Qt.Key_Down ? step : 0;
                            root.service.nudgeSelection(dx, dy);
                        } else {
                            root.service.nextMode(event.key === Qt.Key_Right
                                || event.key === Qt.Key_Down ? 1 : -1);
                        }
                        event.accepted = true;
                        break;
                    }
                }
            }
            }
        }
    }

    // ------------------------------------------------------------------
    // Surface panel terpisah. Kalau panel digambar di surface overlay,
    // frame beku (yang menutupi seluruh layar) ikut menutup backdrop blur
    // compositor, jadi panel cuma bisa jadi translucent biasa. Dengan
    // window sendiri di atas overlay, backdrop yang diburamkan adalah
    // frame beku itu sendiri -> kaca yang sama dengan popout DMS.
    // ------------------------------------------------------------------
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panelWindow

            required property var modelData

            readonly property bool onTargetScreen: root.service.screenName === ""
                || root.service.screenName === modelData.name

            property real panelReveal: 0
            NumberAnimation on panelReveal {
                running: panelWindow.visible
                from: 0
                to: 1
                duration: 170
                easing.type: Easing.OutCubic
            }

            screen: modelData
            visible: root.service.uiVisible && root.panelReady && onTargetScreen
            color: "transparent"

            anchors {
                bottom: true
                left: true
                right: true
            }
            implicitHeight: panel.height + 74
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "dms:screenshot-panel"
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Backdrop blur hanya seluas panel; alpha panel (popupTransparency)
            // yang menentukan bentuk kacanya.
            BackgroundEffect.blurRegion: panelBlurRegion
            Region {
                id: panelBlurRegion
                x: panel.x
                y: panel.y
                width: panel.width
                height: panel.height
            }
            onWidthChanged: panelBlurRegion.changed()
            onHeightChanged: panelBlurRegion.changed()

            // Input hanya di sekitar panel (plus tombol tutup yang menonjol
            // sedikit di atas/kanan panel), sisanya tembus ke overlay.
            mask: Region {
                x: panel.x - 16
                y: panel.y - 18
                width: panel.width + 32
                height: panel.height + 34
            }

            ScreenshotPanel {
                id: panel

                anchors.horizontalCenter: parent.horizontalCenter
                width: 356
                height: 166
                y: parent.height - height - 34
                    + 26 * (1 - panelWindow.panelReveal)
                mode: root.service.mode
                captureMode: root.service.captureMode
                includeCursor: root.service.includeCursor
                recording: root.service.recording

                onModeSelected: mode => root.service.setMode(mode)
                onCaptureModeSelected: captureMode => root.service.setCaptureMode(captureMode)
                onCaptureRequested: root.service.primaryAction()
                onRecordRequested: {
                    if (root.service.recording)
                        root.service.stopRecording();
                    else
                        root.service.startRecording();
                }
                onCursorToggled: root.service.toggleCursor()
                onCloseRequested: root.service.cancel()
            }
        }
    }
}
