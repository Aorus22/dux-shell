pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.Common

// [patch lokal] Saring window sesuai workspace aktif, untuk labwc.
//
// Opsi dock/bar "Current workspace" memanggil
// CompositorService.filterCurrentWorkspace(), tetapi fungsi itu hanya tahu
// niri / Hyprland / Mango; labwc jatuh ke `return toplevels` sehingga semua app
// dari semua workspace tetap tampil.
//
// labwc tidak memberi info workspace lewat protokol toplevel: window yang
// sedang hidden (workspace lain) tetap mapped dan tetap mendapat
// `output enter`, jadi `toplevel.screens` tidak bisa dipakai untuk menyaring
// workspace. Sumbernya bridge action socket `?state` (override labwc-anim)
// yang memuat daftar window per workspace, lengkap dengan appId + judul.
// Query-nya di-cache di sini karena filterCurrentWorkspace() dipanggil dari
// banyak binding: socket tidak boleh ditembak tiap pemanggilan.
Singleton {
    id: root

    readonly property var log: Log.scoped("LabwcWorkspaceWindows")
    readonly property string stateHelper: (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-labwc-overview-state"
    readonly property bool available: (Quickshell.env("LABWC_PID") || "") !== ""

    // Window (appId + judul) di workspace aktif, gabungan semua output.
    property var activeWindows: []
    // output -> [window] untuk workspace aktif di output itu.
    property var activeWindowsByOutput: ({})
    // Window yang belum punya output (mis. baru dipetakan); selalu diloloskan.
    property var activeWindowsWithoutOutput: []
    property int activeWorkspaceIndex: 0
    property string activeWorkspaceName: ""
    property string focusedOutput: ""
    // Sidik jari daftar window; berubah juga saat judul berubah atau window
    // pindah workspace tanpa mengubah himpunan appId.
    property string activeWindowSignature: ""
    // Naik setiap snapshot berubah, dipakai binding supaya ikut segar.
    property int revision: 0
    // false = query pertama belum berhasil; filter harus meloloskan semuanya
    // supaya dock tidak kosong saat helper gagal.
    property bool ready: false

    // App milik shell sendiri tidak muncul di `?state` (layer surface, bukan
    // view), jadi jangan ikut disaring.
    readonly property var shellAppIds: ["org.quickshell", "dev.duxlabs.shell", "com.danklinux.dms"]

    // Pemicu 1: workspace aktif berganti. ext-workspace sudah memberi tahu
    // sebelum animasi labwc selesai, jadi dock ikut berganti lebih awal.
    readonly property int workspaceTrigger: {
        const sets = WindowManager.windowsets || [];
        for (let i = 0; i < sets.length; i++) {
            if (sets[i] && sets[i].active)
                return i + 1;
        }
        return 0;
    }
    onWorkspaceTriggerChanged: scheduleRefresh()

    // Pemicu 2: window dibuka/ditutup/berpindah layar atau judulnya berubah.
    Connections {
        target: ToplevelManager.toplevels
        function onValuesChanged() {
            root.scheduleRefresh();
        }
    }

    Connections {
        target: ToplevelManager
        enabled: root.available
        function onActiveToplevelChanged() {
            root.scheduleRefresh();
        }
    }

    // Pemicu 3: window dipindah antar-workspace (drag di overview). Tidak ada
    // event protokol untuk ini, jadi segarkan saat overview memperbarui
    // snapshot-nya (justru di situ window biasanya dipindah).
    Connections {
        target: LabwcOverviewService
        enabled: root.available
        function onWorkspacesChanged() {
            root.scheduleRefresh();
        }
    }

    Component.onCompleted: {
        if (available)
            scheduleRefresh();
    }

    onAvailableChanged: {
        if (available)
            scheduleRefresh();
    }

    property int _generation: 0

    function scheduleRefresh() {
        if (!available)
            return;
        const generation = ++_generation;
        Proc.runCommand("labwc-workspace-windows", [stateHelper], (output, exitCode) => {
            if (generation !== _generation)
                return;
            root.applyState(output, exitCode);
        }, 80, 2000, root);
    }

    function applyState(output, exitCode) {
        if (exitCode !== 0 || !output)
            return;
        let snapshot = null;
        try {
            snapshot = JSON.parse(String(output).trim());
        } catch (error) {
            log.warn("state JSON tidak valid:", error);
            return;
        }
        const nextFocused = typeof snapshot?.focusedOutput === "string" ? snapshot.focusedOutput : "";
        if (nextFocused && nextFocused !== focusedOutput)
            focusedOutput = nextFocused;

        const workspaces = snapshot?.workspaces;
        if (!Array.isArray(workspaces))
            return;

        let active = null;
        let activeCount = 0;
        for (const workspace of workspaces) {
            if (workspace && workspace.active) {
                active = workspace;
                activeCount++;
            }
        }
        // labwc selalu menandai tepat satu workspace (output fokus).
        if (!active || activeCount !== 1)
            return;

        const windows = active.windows || [];
        const list = [];
        const byOutput = {};
        const withoutOutput = [];
        const signature = [];
        for (const window of windows) {
            const appId = window && typeof window.appId === "string" ? window.appId : "";
            if (!appId)
                continue;
            const entry = {
                appId: appId,
                title: String(window.title ?? "")
            };
            list.push(entry);
            const outputName = window && typeof window.output === "string" ? window.output : "";
            if (outputName !== "") {
                if (!byOutput[outputName])
                    byOutput[outputName] = [];
                byOutput[outputName].push(entry);
            } else {
                withoutOutput.push(entry);
            }
            signature.push(String(window.id ?? "") + "\u0000" + appId + "\u0000" + entry.title);
        }
        const nextSignature = signature.join("\u0001");

        const nextIndex = Number(active.index) || 0;
        const nextName = String(active.name ?? "");
        const sameWindows = ready && nextSignature === activeWindowSignature;
        const sameWorkspace = ready && nextIndex === activeWorkspaceIndex && nextName === activeWorkspaceName;

        if (!sameWindows) {
            root.activeWindows = list;
            root.activeWindowsByOutput = byOutput;
            root.activeWindowsWithoutOutput = withoutOutput;
            root.activeWindowSignature = nextSignature;
        }
        if (!sameWorkspace) {
            root.activeWorkspaceIndex = nextIndex;
            root.activeWorkspaceName = nextName;
        }
        ready = true;
        if (!sameWindows || !sameWorkspace)
            revision++;
    }

    function isShellApp(toplevel) {
        return shellAppIds.includes(toplevel.appId);
    }

    function screenMatches(toplevel, screenName) {
        if (screenName === "")
            return true;
        const screens = toplevel.screens;
        if (!screens || screens.length === 0)
            return true;
        return screens.some(screen => screen && screen.name === screenName);
    }

    // Jendela workspace aktif yang berhak tampil di layar ini.
    //
    // Dock bersifat per workspace per monitor: workspace dinilai global oleh
    // labwc (satu `server.workspaces.current` untuk semua output), jadi satu
    // layar hanya boleh memuat window yang memang berada di layar itu. Kalau
    // workspace aktif tidak punya window di layar ini, hasilnya kosong (hanya
    // pin + shell app), bukan jatuh ke daftar layar lain.
    function windowsForScreen(screenName) {
        if (screenName === "")
            return activeWindows.concat(activeWindowsWithoutOutput);
        const perOutput = activeWindowsByOutput[screenName];
        return (perOutput ?? []).concat(activeWindowsWithoutOutput);
    }

    // Dipanggil dari CompositorService.filterCurrentWorkspace().
    //
    // screenName = layar tempat dock/bar berada. Window di layar lain TIDAK
    // diloloskan: dock di monitor 2 hanya memuat app yang punya window di
    // monitor 2 pada workspace aktif, begitu juga monitor lain.
    function filterToplevels(toplevels, screenName) {
        if (!available || !ready || !toplevels || toplevels.length === undefined)
            return toplevels || [];

        const wanted = String(screenName ?? "");
        const expected = windowsForScreen(wanted);

        // appId -> jendela aktif di workspace ini. `used` mencegah satu
        // window aktif dipakai dua kali saat app punya window di workspace
        // lain juga (mis. browser dengan tab di dua workspace).
        const pool = {};
        for (const window of expected) {
            const appId = String(window.appId ?? "");
            if (appId === "")
                continue;
            if (!pool[appId])
                pool[appId] = {windows: [], used: []};
            pool[appId].windows.push(window);
            pool[appId].used.push(false);
        }

        const count = toplevels.length;
        const show = new Array(count).fill(false);

        // Pass 1: judul sama = pasangan paling akurat. Dikerjakan untuk semua
        // toplevel dulu supaya window workspace lain yang kebetulan muncul
        // lebih dulu di daftar tidak "mencuri" slot window yang benar.
        for (let i = 0; i < count; i++) {
            const toplevel = toplevels[i];
            if (!toplevel)
                continue;
            if (isShellApp(toplevel)) {
                show[i] = screenMatches(toplevel, wanted);
                continue;
            }
            const slot = pool[String(toplevel.appId ?? "")];
            if (!slot)
                continue;
            const title = String(toplevel.title ?? "");
            for (let j = 0; j < slot.windows.length; j++) {
                if (!slot.used[j] && slot.windows[j].title === title) {
                    slot.used[j] = true;
                    show[i] = true;
                    break;
                }
            }
        }

        // Pass 2: sisa window dari app yang ada di workspace aktif. Kalau
        // jumlah window aktif lebih sedikit daripada toplevel-nya, kelebihan
        // toplevel itu milik workspace lain dan disembunyikan.
        for (let i = 0; i < count; i++) {
            const toplevel = toplevels[i];
            if (!toplevel || show[i] || isShellApp(toplevel))
                continue;
            const slot = pool[String(toplevel.appId ?? "")];
            if (!slot)
                continue;
            for (let j = 0; j < slot.windows.length; j++) {
                if (!slot.used[j]) {
                    slot.used[j] = true;
                    show[i] = true;
                    break;
                }
            }
        }

        const result = [];
        for (let i = 0; i < count; i++) {
            if (show[i])
                result.push(toplevels[i]);
        }
        return result;
    }
}
