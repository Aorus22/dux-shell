pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.Common
import qs.Services

// Sesi screenshot ala GNOME Shell.
//
// Pendekatan: begitu sesi dibuka, chrome DMS (bar/dock/island) disembunyikan,
// lalu layar dibekukan dengan grim DUA kali (tanpa dan dengan kursor). Overlay
// bekerja di atas frame beku itu, jadi:
//   - area terpilih bisa ditampilkan terang tanpa meng-capture ulang,
//   - simpan hasil = crop gambar beku (instan, tanpa kedip),
//   - animasi panel tidak pernah ikut terfoto.
Singleton {
    id: root

    readonly property var log: Log.scoped("ScreenshotService")
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string dmsBin: Quickshell.env("DMS_EXECUTABLE") || "dms"
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string tmpDir: runtimeDir + "/dms-screenshot"
    readonly property string stateHelper: home + "/.local/bin/aorus/aorus-labwc-overview-state"
    readonly property string cropHelper: home + "/.local/bin/aorus/aorus-dms-png-crop"
    readonly property string recorder: home + "/.local/bin/aorus/aorus-dms-screen-record.sh"
    readonly property string shutterSound: "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga"
    // DMS_SCREENSHOT_DIR hanya untuk pengujian di sesi nested.
    readonly property string picturesDir: Quickshell.env("DMS_SCREENSHOT_DIR")
        || (home + "/Pictures/Screenshots")
    readonly property bool available: CompositorService.isLabwc

    // Output fokus yang dibaca saat PrtScr ditekan (lihat open()).
    // LabwcOverviewService.focusedOutputName hanya terisi selama overview
    // dibuka, jadi di luar itu kosong dan dulu screenshot selalu jatuh ke
    // layar pertama.
    property string targetOutputName: ""

    readonly property var screen: {
        const screens = Quickshell.screens || [];
        const name = root.targetOutputName !== ""
            ? root.targetOutputName : LabwcOverviewService.focusedOutputName;
        return screens.find(s => s.name === name) || screens[0] || null;
    }
    readonly property string screenName: root.screen?.name || ""
    readonly property real screenScale: root.screen?.devicePixelRatio || 1
    // Ukuran layar dalam satuan layout (logis), sama dengan koordinat window
    // dari labwc action socket.
    readonly property real viewWidth: root.screen?.width || 0
    readonly property real viewHeight: root.screen?.height || 0
    // Sesi aktif (overlay atau rekaman sedang berjalan).
    property bool active: false
    // Warisan patch lama (sebelum screenshot ikut memuat bar/dock). Sekarang
    // selalu false: hanya overlay screenshot yang disembunyikan, seluruh shell
    // DMS tetap terlihat dan ikut terfoto/terekam. Properti dipertahankan
    // supaya cache DMS yang sudah dipatch versi lama tidak error.
    property bool chromeHidden: false
    // Overlay kelihatan (false saat menunggu grim / saat merekam).
    property bool uiVisible: false
    property bool opening: false
    property string mode: "selection"

    property string frozenPlainFile: ""
    property string frozenCursorFile: ""
    readonly property string frozenPath: {
        const file = (root.includeCursor && root.frozenCursorFile !== "")
            ? root.frozenCursorFile : root.frozenPlainFile;
        return file !== "" ? ("file://" + file) : "";
    }
    property int frozenWidth: 0
    property int frozenHeight: 0

    property var selection: ({ x: 0, y: 0, w: 0, h: 0 })
    property bool selectionValid: false
    property var windows: []
    property var hoverWindow: null

    property bool includeCursor: false
    // "screenshot" atau "record": tombol record di panel hanya mengganti mode
    // (seperti GNOME), rekaman baru mulai saat shutter ditekan.
    property string captureMode: "screenshot"
    property bool recording: false
    // Dipakai indikator di bar untuk menghitung durasi rekaman.
    property double recordingStartedAt: 0
    property string lastSavedPath: ""
    property string lastError: ""
    property int openGeneration: 0
    // Sedang mengambil gambar final (overlay & chrome disembunyikan sebentar).
    property bool saving: false
    property var pendingRegion: null
    // grim bisa gagal sekali tepat setelah shell reload (screens belum siap);
    // satu percobaan ulang singkat membuatnya tidak terlihat oleh user.
    property int backdropAttempt: 0

    // ------------------------------------------------------------------
    // Util
    // ------------------------------------------------------------------
    function shq(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    function pad2(value) {
        return String(value).padStart(2, "0");
    }

    function timestampSuffix() {
        const d = new Date();
        return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
            + " " + pad2(d.getHours()) + "-" + pad2(d.getMinutes()) + "-" + pad2(d.getSeconds());
    }

    function emptyRect() {
        return { x: 0, y: 0, w: 0, h: 0 };
    }

    function clampRect(rect) {
        if (!rect)
            return emptyRect();
        let x = Math.max(0, Math.min(rect.x, root.viewWidth));
        let y = Math.max(0, Math.min(rect.y, root.viewHeight));
        let w = Math.min(rect.w, root.viewWidth - x);
        let h = Math.min(rect.h, root.viewHeight - y);
        return { x: x, y: y, w: Math.max(0, w), h: Math.max(0, h) };
    }

    function setSelection(x, y, w, h) {
        const nx = Math.max(0, Math.min(x, x + w));
        const ny = Math.max(0, Math.min(y, y + h));
        const nw = Math.abs(w);
        const nh = Math.abs(h);
        const rect = root.clampRect({ x: nx, y: ny, w: nw, h: nh });
        root.selection = rect;
        root.selectionValid = rect.w >= 2 && rect.h >= 2;
    }

    function setSelectionRect(rect) {
        root.selection = root.clampRect(rect);
        root.selectionValid = root.selection.w >= 2 && root.selection.h >= 2;
    }

    function nudgeSelection(dx, dy) {
        const rect = root.selection;
        if (!root.selectionValid)
            return;
        const x = Math.max(0, Math.min(rect.x + dx, root.viewWidth - rect.w));
        const y = Math.max(0, Math.min(rect.y + dy, root.viewHeight - rect.h));
        root.setSelectionRect({ x: x, y: y, w: rect.w, h: rect.h });
    }

    function currentRegion() {
        if (root.mode === "screen")
            return { x: 0, y: 0, w: root.viewWidth, h: root.viewHeight };
        if (root.mode === "window") {
            const win = root.hoverWindow;
            if (!win)
                return root.emptyRect();
            return root.clampRect({ x: win.x, y: win.y, w: win.w, h: win.h });
        }
        return root.selectionValid ? root.clampRect(root.selection) : root.emptyRect();
    }

    // ------------------------------------------------------------------
    // Buka / tutup
    // ------------------------------------------------------------------
    property string pendingOpenMode: ""
    property bool resolvingOutput: false

    function parseFocusedOutput(payload) {
        try {
            const snapshot = JSON.parse(String(payload).trim());
            return typeof snapshot?.focusedOutput === "string" ? snapshot.focusedOutput : "";
        } catch (error) {
            root.log.warn("Gagal baca output fokus:", error);
            return "";
        }
    }

    // Nama layar yang memuat titik (x, y) di ruang layout.
    function screenAt(x, y) {
        const screens = Quickshell.screens || [];
        for (const candidate of screens) {
            if (x >= candidate.x && x < candidate.x + candidate.width
                    && y >= candidate.y && y < candidate.y + candidate.height)
                return candidate.name;
        }
        return "";
    }

    // Output fokus labwc mengikuti window yang fokus, bukan posisi pointer --
    // kalau mouse digeser ke monitor lain tanpa klik, nilainya tetap monitor
    // lama. Jadi utamakan posisi kursor ("?cursor"), dan baru pakai
    // focusedOutput sebagai cadangan.
    function resolveOutputName(callback) {
        Proc.runCommand("screenshot-cursor", [root.stateHelper, "--cursor"], (out, exitCode) => {
            let name = "";
            if (exitCode === 0 && out) {
                const parts = String(out).trim().split(/\s+/);
                const x = Number(parts[0]);
                const y = Number(parts[1]);
                if (Number.isFinite(x) && Number.isFinite(y))
                    name = root.screenAt(x, y);
            }
            if (name !== "") {
                callback(name);
                return;
            }
            Proc.runCommand("screenshot-focus-output", [root.stateHelper], (out2, exit2) => {
                callback(exit2 === 0 && out2 ? root.parseFocusedOutput(out2) : "");
            }, 0, 1500, root);
        }, 0, 1500, root);
    }

    // Output fokus tidak bisa dibaca sinkron dari labwc: tanya state helper
    // dulu (beberapa milidetik), baru mulai sesi supaya overlay, grim, dan
    // koordinat seleksi semuanya memakai layar yang benar.
    function open(requestedMode) {
        const wanted = (requestedMode === "screen" || requestedMode === "window")
            ? requestedMode : "selection";
        if (!root.available || !root.screen || root.saving)
            return false;
        if (root.recording) {
            root.stopRecording();
            return true;
        }
        if (root.active) {
            root.setMode(wanted);
            return true;
        }
        if (root.resolvingOutput)
            return true;
        root.resolvingOutput = true;
        root.pendingOpenMode = wanted;
        root.resolveOutputName(name => {
            root.resolvingOutput = false;
            const mode = root.pendingOpenMode;
            root.pendingOpenMode = "";
            root.targetOutputName = name;
            root.startSession(mode);
        });
        return true;
    }

    function startSession(requestedMode) {
        const wanted = (requestedMode === "screen" || requestedMode === "window")
            ? requestedMode : "selection";
        if (!root.available || !root.screen || root.saving)
            return false;

        // Saat merekam, Print = berhenti (sama seperti GNOME: tombol yang sama).
        if (root.recording) {
            root.stopRecording();
            return true;
        }
        if (root.active) {
            root.setMode(wanted);
            return true;
        }

        root.openGeneration++;
        root.selection = root.emptyRect();
        root.selectionValid = false;
        root.windows = [];
        root.hoverWindow = null;
        root.frozenPlainFile = "";
        root.frozenCursorFile = "";
        root.frozenWidth = 0;
        root.saving = false;
        root.pendingRegion = null;
        root.frozenHeight = 0;
        root.lastError = "";
        root.backdropAttempt = 0;
        root.mode = wanted;
        root.active = true;
        root.opening = true;
        root.uiVisible = false;

        // Popout, bar, dan dock TIDAK ditutup/disembunyikan: semuanya bagian
        // dari layar dan diperlakukan sama seperti aplikasi lain (ikut masuk
        // frame beku, ikut dipudarkan di luar area seleksi).
        root.chromeHidden = false;
        // Ambil frame beku SEGERA sebelum overlay dipetakan, supaya popup /
        // context menu (mis. klik kanan browser) dan posisi kursor saat
        // PrtScr ditekan tidak terganggu oleh perpindahan fokus overlay.
        root.captureBackdrop();
        return true;
    }

    function teardown() {
        root.openGeneration++;
        root.active = false;
        root.uiVisible = false;
        root.opening = false;
        root.windows = [];
        root.hoverWindow = null;
        root.selection = root.emptyRect();
        root.selectionValid = false;
        root.frozenPlainFile = "";
        root.frozenCursorFile = "";
        root.frozenWidth = 0;
        root.frozenHeight = 0;
        root.saving = false;
        root.pendingRegion = null;
        root.captureMode = "screenshot";
        root.chromeHidden = false;
        root.targetOutputName = "";
        PopoutManager.screenshotActive = false;
    }

    function cancel() {
        // Saat gambar final sedang diambil, biarkan selesai (UI sudah hilang).
        if (root.saving)
            return;
        if (root.recording) {
            root.stopRecording();
            return;
        }
        root.teardown();
    }

    function setMode(newMode) {
        if (newMode !== "selection" && newMode !== "screen" && newMode !== "window")
            return;
        if (root.mode === newMode)
            return;
        root.mode = newMode;
        if (newMode === "screen") {
            root.setSelection(0, 0, root.viewWidth, root.viewHeight);
            return;
        }
        root.selection = root.emptyRect();
        root.selectionValid = false;
        if (newMode === "window")
            root.refreshWindows();
    }

    function nextMode(step) {
        const modes = ["selection", "screen", "window"];
        const index = modes.indexOf(root.mode);
        root.setMode(modes[(index + step + modes.length) % modes.length]);
    }

    function toggleCursor() {
        root.includeCursor = !root.includeCursor;
    }

    function setCaptureMode(value) {
        if (value !== "screenshot" && value !== "record")
            return;
        root.captureMode = value;
    }

    // Tombol shutter / Enter: tergantung mode yang dipilih di panel.
    function primaryAction() {
        if (root.recording)
            return root.stopRecording();
        if (root.captureMode === "record")
            return root.startRecording();
        return root.capture();
    }

    // ------------------------------------------------------------------
    // Frame beku
    // ------------------------------------------------------------------
    function captureBackdrop() {
        if (!root.active || !root.screenName)
            return;
        const generation = root.openGeneration;
        const plain = root.tmpDir + "/frozen-" + generation + "-plain.png";
        const withCursor = root.tmpDir + "/frozen-" + generation + "-cursor.png";
        const outputName = root.screenName;
        // Preview memakai layar apa adanya (termasuk popout, bar, dan dock);
        // overlay berada di atas semuanya, jadi tidak ada yang tergambar dobel.
        // Ambil frame TANPA kursor DULUAN baru DENGAN kursor (-c): di wlroots
        // `grim -c` mengunci software cursor ke framebuffer, sehingga kalau
        // `grim -c` jalan duluan, `grim` berikutnya yang langsung menyusul bisa
        // ikut menangkap sisa software cursor di framebuffer yang sama.
        const script = "rm -f " + root.shq(root.tmpDir) + "/screen-*.png "
            + root.shq(root.tmpDir) + "/frozen-*.png "
            + root.shq(root.tmpDir) + "/capture-*.ppm"
            + " && mkdir -p " + root.shq(root.tmpDir)
            + " && grim -l 0 -o " + root.shq(outputName) + " -t png " + root.shq(plain)
            + " && grim -c -l 0 -o " + root.shq(outputName) + " -t png " + root.shq(withCursor)
            + " && if [ -x " + root.shq(root.cropHelper) + " ]; then "
            + root.shq(root.cropHelper) + " --info " + root.shq(plain)
            + "; else identify -format '%w %h' " + root.shq(plain) + "; fi";

        Proc.runCommand("screenshot-backdrop-" + generation, ["sh", "-c", script], (out, exitCode) => {
            if (generation !== root.openGeneration || !root.active)
                return;
            if (exitCode !== 0) {
                if (root.backdropAttempt < 1) {
                    root.backdropAttempt++;
                    root.log.warn("Screenshot backdrop failed, retry:",
                        String(out || "").trim());
                    retryTimer.restart();
                    return;
                }
                root.lastError = String(out || "").trim() || "grim gagal";
                root.log.warn("Screenshot backdrop failed:", root.lastError);
                root.teardown();
                return;
            }
            const parts = String(out || "").trim().split(/\s+/);
            root.frozenPlainFile = plain;
            root.frozenCursorFile = withCursor;
            root.frozenWidth = Number(parts[0]) || Math.round(root.viewWidth * root.screenScale);
            root.frozenHeight = Number(parts[1]) || Math.round(root.viewHeight * root.screenScale);
            root.opening = false;
            root.uiVisible = true;
            if (root.mode === "screen")
                root.setSelection(0, 0, root.viewWidth, root.viewHeight);
            else if (root.mode === "window")
                root.refreshWindows();
        }, 0, 8000, root);
    }

    // ------------------------------------------------------------------
    // Window mode (rect dari labwc action socket)
    // ------------------------------------------------------------------
    function refreshWindows() {
        if (!root.available || root.stateHelper === "")
            return;
        Proc.runCommand("screenshot-windows", [root.stateHelper], (out, exitCode) => {
            if (exitCode !== 0 || !out)
                return;
            let snapshot = null;
            try {
                snapshot = JSON.parse(String(out).trim());
            } catch (error) {
                root.log.warn("Gagal parse state labwc:", error);
                return;
            }
            if (!snapshot || !Array.isArray(snapshot.workspaces))
                return;
            const list = [];
            for (const workspace of snapshot.workspaces) {
                if (!workspace || !workspace.active || !Array.isArray(workspace.windows))
                    continue;
                for (const win of workspace.windows) {
                    if (!win || win.minimized || !(win.width > 0) || !(win.height > 0))
                        continue;
                    if (win.output && root.screenName && win.output !== root.screenName)
                        continue;
                    // Jendela DMS sendiri (mis. launcher) tidak masuk hitungan.
                    if (win.appId === "dev.duxlabs.shell")
                        continue;
                    list.push({
                        id: win.id,
                        title: win.title,
                        appId: win.appId,
                        x: win.x,
                        y: win.y,
                        w: win.width,
                        h: win.height
                    });
                }
            }
            root.windows = list;
            const current = root.hoverWindow;
            const stillThere = current && list.some(item => item.id === current.id);
            if (!stillThere) {
                const active = ToplevelManager.activeToplevel;
                const match = active
                    ? list.find(item => item.appId === active.appId && item.title === active.title)
                    : null;
                root.hoverWindow = match || list[0] || null;
            }
        }, 0, 3000, root);
    }

    function windowAt(x, y) {
        let best = null;
        for (const win of root.windows) {
            if (x < win.x || y < win.y || x > win.x + win.w || y > win.y + win.h)
                continue;
            if (!best || (win.w * win.h) < (best.w * best.h))
                best = win;
        }
        return best;
    }

    function hoverWindowAt(x, y) {
        if (root.mode !== "window")
            return;
        const win = root.windowAt(x, y);
        if (win && (!root.hoverWindow || root.hoverWindow.id !== win.id))
            root.hoverWindow = win;
    }

    // ------------------------------------------------------------------
    // Ambil gambar
    // ------------------------------------------------------------------
    function capture() {
        if (!root.active || !root.uiVisible || root.saving)
            return false;
        if (root.recording) {
            root.stopRecording();
            return true;
        }
        let rect = root.currentRegion();
        if (!rect || rect.w < 2 || rect.h < 2) {
            // Tanpa seleksi: ambil seluruh layar (sama seperti GNOME).
            if (root.mode !== "selection")
                return false;
            rect = { x: 0, y: 0, w: root.viewWidth, h: root.viewHeight };
        }
        const region = root.clampRect(rect);
        root.pendingRegion = region;
        root.saving = true;
        root.lastError = "";
        // Crop langsung dari frame beku (plain / dengan kursor) yang sudah
        // diambil saat PrtScr ditekan: kursor berada di posisi/bentuk aslinya,
        // popup/context menu tetap ikut terfoto, dan simpan berlangsung instan
        // tanpa mengambil ulang layar hidup.
        const sourceFile = (root.includeCursor && root.frozenCursorFile !== "")
            ? root.frozenCursorFile : root.frozenPlainFile;
        const otherFile = sourceFile === root.frozenCursorFile
            ? root.frozenPlainFile : root.frozenCursorFile;
        root.uiVisible = false;
        root.chromeHidden = false;
        if (sourceFile !== "") {
            root.saveCaptureFrom(sourceFile, root.frozenWidth, root.frozenHeight, otherFile);
        } else {
            captureDelay.restart();
        }
        return true;
    }

    function grabForSave() {
        if (!root.saving || !root.active)
            return;
        const generation = root.openGeneration;
        // PPM, bukan PNG: kompresi PNG di grim memakan ~50 ms tambahan, dan
        // selama itu bar/dock harus tetap tersembunyi. PPM lossless dan magick
        // yang mengubahnya jadi PNG.
        const shot = root.tmpDir + "/capture-" + generation + ".ppm";
        const args = ["grim", "-o", root.screenName];
        if (root.includeCursor)
            args.push("-c");
        args.push("-t", "ppm", shot);

        Proc.runCommand("screenshot-grab-" + generation, args, (out, exitCode) => {
            if (generation !== root.openGeneration)
                return;
            if (exitCode !== 0) {
                root.lastError = String(out || "").trim() || "grim gagal";
                root.log.warn("Screenshot grab failed:", root.lastError);
                Quickshell.execDetached([root.dmsBin, "notify", "-a", "Screenshot",
                    "-u", "critical", "Screenshot gagal", root.lastError]);
                root.teardown();
                return;
            }
            root.saveCaptureFrom(shot, root.frozenWidth, root.frozenHeight, "");
        }, 0, 8000, root);
    }

    function saveCaptureFrom(sourcePath, width, height, cleanupPath) {
        // Gambar sudah didapat; kembalikan bar/dock segera supaya layar tidak
        // lama tampil tanpa chrome saat proses crop berjalan.
        root.chromeHidden = false;
        const region = root.pendingRegion;
        if (!region) {
            root.teardown();
            return;
        }
        const factor = (width > 0 && root.viewWidth > 0)
            ? width / root.viewWidth : root.screenScale;
        let px = Math.max(0, Math.round(region.x * factor));
        let py = Math.max(0, Math.round(region.y * factor));
        let pw = Math.round(region.w * factor);
        let ph = Math.round(region.h * factor);
        if (px + pw > width)
            pw = width - px;
        if (py + ph > height)
            ph = height - py;
        if (pw < 1 || ph < 1) {
            root.teardown();
            return;
        }
        const baseName = "Screenshot From " + root.timestampSuffix();

        // Semua data untuk menyimpan sudah ada (sourcePath + region). Tutup
        // overlay SEKARANG, jangan menunggu skrip selesai: selama magick +
        // wl-copy + paplay + notify berjalan (±0,8 dtk) overlay masih
        // menggenggam keyboard exclusive + input mask selayar, jadi klik
        // apa pun tidak sampai ke bar/dock — terasa "freeze" sekejap.
        // Suara shutter/notifikasi tetap muncul belakangan seperti kamera.
        const picturesDir = root.picturesDir;
        const shutterSound = root.shutterSound;
        const shutterVolume = Math.round(Math.max(0, Math.min(1, AudioService.notificationsVolume)) * 65536);
        const dmsBin = root.dmsBin;
        const cropHelper = root.cropHelper;
        const workPath = root.tmpDir + "/saving-" + root.openGeneration + "-" + Date.now() + ".png";
        const extraCleanup = cleanupPath || "";
        root.teardown();

        // Mainkan suara shutter secara non-blocking agar tidak menahan crop/wl-copy/notify (~1 dtk).
        if (shutterVolume > 0) {
            Quickshell.execDetached(["paplay", "--volume=" + shutterVolume, shutterSound]);
        }

        // sh -c dengan argumen posisional supaya path berspasi tidak perlu
        // di-escape manual.
        const script = [
            "dir=\"$1\"; base=\"$2\"; src=\"$3\"; work=\"$4\"; extra=\"$5\";",
            "px=\"$6\"; py=\"$7\"; pw=\"$8\"; ph=\"$9\"; crop=\"${10}\";",
            "mkdir -p \"$dir\" || exit 1;",
            "mv -f \"$src\" \"$work\" || exit 2;",
            "if [ -n \"$extra\" ]; then rm -f \"$extra\"; fi;",
            "f=\"$dir/$base.png\"; i=1;",
            "while [ -e \"$f\" ]; do i=$((i+1)); f=\"$dir/$base ($i).png\"; done;",
            "if [ -x \"$crop\" ] && \"$crop\" \"$work\" \"$f\" \"$px\" \"$py\" \"$pw\" \"$ph\" 2>/dev/null; then",
            "  :;",
            "else",
            "  magick \"$work\" -crop \"${pw}x${ph}+${px}+${py}\" +repage -define png:compression-level=1 \"$f\" || { rm -f \"$work\"; exit 2; };",
            "fi;",
            "wl-copy --type image/png < \"$f\" >/dev/null 2>&1 || true;",
            "shift 10;",
            "\"$@\" notify -a Screenshot -i \"$f\" 'Screenshot captured' \"$(basename \"$f\")\" --file \"$f\" >/dev/null 2>&1 || true;",
            "rm -f \"$work\";",
            "printf '%s' \"$f\""
        ].join(" ");

        Proc.runCommand("screenshot-save", [
            "sh", "-c", script, "sh",
            picturesDir, baseName, sourcePath, workPath, extraCleanup,
            String(px), String(py), String(pw), String(ph),
            cropHelper, dmsBin
        ], (out, exitCode) => {
            if (exitCode !== 0) {
                root.lastError = String(out || "").trim() || "gagal menyimpan screenshot";
                root.log.warn("Screenshot save failed:", root.lastError);
                Quickshell.execDetached([root.dmsBin, "notify", "-a", "Screenshot",
                    "-u", "critical", "Screenshot gagal", root.lastError]);
                return;
            }
            root.lastSavedPath = String(out || "").trim();
            root.log.info("Screenshot saved:", root.lastSavedPath);
        }, 0, 15000, root);
    }

    // ------------------------------------------------------------------
    // Rekaman layar (wf-recorder via helper dms-screen-record)
    // ------------------------------------------------------------------
    function startRecording() {
        if (!root.active || !root.uiVisible || root.recording)
            return false;
        let rect = root.currentRegion();
        // true = tidak ada area dipilih, jadi seluruh layar yang direkam.
        // Ditampilkan di notifikasi supaya tidak terkesan pilihan area gagal.
        let fallbackScreen = false;
        if (!rect || rect.w < 2 || rect.h < 2) {
            // Belum ada seleksi: rekam seluruh layar (GNOME juga langsung
            // merekam layar penuh kalau tidak ada area yang dipilih).
            if (root.mode === "selection") {
                rect = { x: 0, y: 0, w: root.viewWidth, h: root.viewHeight };
                fallbackScreen = true;
            } else {
                return false;
            }
        }
        const geometry = Math.round(rect.x) + "," + Math.round(rect.y) + " "
            + Math.round(rect.w) + "x" + Math.round(rect.h);
        // Helper hanya mengenal screen/region/window; "selection" = region.
        let kind = root.mode === "screen" ? "screen"
            : root.mode === "window" ? "window" : "region";
        if (kind === "region" && rect.w >= root.viewWidth - 1
                && rect.h >= root.viewHeight - 1)
            kind = "screen";
        const args = kind === "screen"
            ? [root.recorder, "start", "screen", root.screenName]
            : [root.recorder, "start", kind, geometry];
        root.recording = true;
        root.recordingStartedAt = Date.now();
        // Hanya overlay screenshot yang ditutup. Bar/dock tetap tampil dan
        // bisa diklik selama merekam (konsekuensinya ikut terekam).
        root.uiVisible = false;
        root.chromeHidden = false;
        // Indikator + tombol Stop. Bar/dock tetap terlihat (ikut terekam),
        // overlay screenshot ditutup supaya tidak menghalangi desktop.
        // Berhenti dengan Print (open() saat recording = stop) atau tombol
        // Stop di notifikasi.
        const notice = fallbackScreen
            ? "Merekam seluruh layar (belum ada area dipilih). Klik Stop atau tekan Print."
            : "Merekam " + Math.round(rect.w) + "×" + Math.round(rect.h)
                + " px. Klik Stop atau tekan Print.";
        const stopScript = "act=$(\"$1\" notify --wait -t 8000 -a Screenshot"
            + " -i media-record -A stop=Stop 'Recording started'"
            + " " + root.shq(notice) + " 2>/dev/null);"
            + " if [ \"$act\" = stop ]; then \"$1\" ipc call screenshotui stop"
            + " >/dev/null 2>&1; fi";
        Quickshell.execDetached(["sh", "-c", stopScript, "sh", root.dmsBin]);
        Proc.runCommand("screenshot-record-start", args, (out, exitCode) => {
            if (exitCode === 0)
                return;
            root.recording = false;
            root.lastError = String(out || "").trim() || "wf-recorder gagal start";
            root.log.warn("Recording start failed:", root.lastError);
            Quickshell.execDetached([root.dmsBin, "notify", "-a", "Screenshot",
                "-u", "critical", "Recording gagal", root.lastError]);
            root.teardown();
        }, 0, 12000, root);
        return true;
    }

    function stopRecording() {
        if (!root.recording)
            return false;
        root.recording = false;
        root.recordingStartedAt = 0;
        Proc.runCommand("screenshot-record-stop", [root.recorder, "stop"], (out, exitCode) => {
            const lines = String(out || "").trim().split("\n").filter(line => line.trim() !== "");
            const candidate = lines.length > 0 ? lines[lines.length - 1].trim() : "";
            const path = candidate.startsWith("/") ? candidate : "";
            if (path !== "" && exitCode === 0) {
                root.lastSavedPath = path;
                Quickshell.execDetached([root.dmsBin, "notify", "-a", "Screenshot",
                    "-i", path, "Recording saved", path.split("/").pop(), "--file", path]);
            } else {
                root.lastError = String(out || "").trim() || "rekaman gagal dihentikan";
                Quickshell.execDetached([root.dmsBin, "notify", "-a", "Screenshot",
                    "-u", "critical", "Recording gagal", root.lastError]);
            }
        }, 0, 10000, root);
        root.teardown();
        return true;
    }

    // ------------------------------------------------------------------
    // Timer
    // ------------------------------------------------------------------
    Timer {
        id: retryTimer
        interval: 160
        repeat: false
        onTriggered: root.captureBackdrop()
    }

    Timer {
        // Cukup satu frame: surface chrome di-unmap langsung saat
        // chromeHidden=true, dan grim butuh ~30-50 ms untuk connect. Jeda
        // lama hanya membuat bar/dock terlihat "hilang" lebih lama.
        id: captureDelay
        interval: 16
        repeat: false
        onTriggered: root.grabForSave()
    }
}
