import QtQuick
import Quickshell
import qs.Common
import qs.Widgets

// Menu window ala DMS (rounded, blur, animasi) yang menjalankan aksi labwc
// lewat bridge `aorus-labwc-action.sh` (unix socket di $XDG_RUNTIME_DIR).
DContextMenu {
    id: root

    layerNamespace: "dms:window-menu"
    keyboardNavigable: true

    property bool isAlwaysOnTop: false
    property string lockSnap: "none"
    property int _stateGeneration: 0
    readonly property string actionHelper: (Quickshell.env("HOME") || "") + "/.local/bin/aorus/aorus-labwc-action.sh"

    function refreshActiveWindowState() {
        const gen = ++_stateGeneration;
        root.isAlwaysOnTop = false;
        root.lockSnap = "none";
        Proc.runCommand("labwc-windowmenu-state", [root.actionHelper, "?active-window"], (output, exitCode) => {
            if (gen !== root._stateGeneration || exitCode !== 0 || !output)
                return;
            try {
                const info = JSON.parse(String(output).trim());
                root.isAlwaysOnTop = !!info.alwaysOnTop;
                root.lockSnap = String(info.lockSnap || "none");
            } catch (e) {}
        }, 0, 1000, root);
    }

    // POSISI. `aorus-labwc-windowmenu` mengirim koordinat kursor dari `?cursor`
    // (src/action-ipc.c). Di wlroots 0.21 koordinat itu LOGIS di ruang layout --
    // lihat komentar di src/magnifier.c: "Cursor position in per-output logical
    // coordinate" -- dan `Quickshell.screens[i].x/y/width/height` juga logis.
    // Jadi x,y dipakai apa adanya: yang perlu hanya memilih output yang benar
    // lalu kurangi origin output-nya. (Sempat ada yang menganggapnya piksel
    // fisik lalu membaginya dengan scale; itu salah dan menggandakan konversi.)
    //
    // Argumen ke-3 opsional: nama output dari labwc (kalau nanti `?cursor`
    // ikut mengirim nama). Kalau kosong, output dicari lewat hit-test.
    function openAt(x, y, screenName) {
        let screen = null;

        if (screenName)
            screen = Quickshell.screens.find(s => s.name === screenName) ?? null;

        if (!screen) {
            for (const s of Quickshell.screens) {
                if (x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height) {
                    screen = s;
                    break;
                }
            }
        }

        if (!screen)
            screen = Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
        if (!screen)
            return;

        root.refreshActiveWindowState();
        root.open(screen, x - screen.x, y - screen.y, false);
    }

    // Klik kanan kedua saat menu masih terbuka mendarat di backdrop overlay
    // yang fullscreen (layer-shell menggenggam pointer), jadi mousebind labwc
    // tidak pernah jalan dan menu tetap menempel di titik pertama. Handler ini
    // memindahkannya ke titik klik baru. DesktopContextMenu punya handler yang
    // sama; WindowMenu sebelumnya tidak.
    onBackdropRightClicked: (x, y) => {
        root.refreshActiveWindowState();
        root.open(root.targetScreen, x, y, false);
    }

    function run(actionName) {
        Quickshell.execDetached([root.actionHelper, actionName]);
        root.hide();
    }

    menuItems: [
        {
            type: "item",
            icon: "open_with",
            text: I18n.tr("Move"),
            action: () => root.run("Move")
        },
        {
            type: "item",
            icon: "aspect_ratio",
            text: I18n.tr("Resize"),
            action: () => root.run("Resize")
        },
        {
            type: "separator"
        },
        {
            type: "item",
            icon: "push_pin",
            text: I18n.tr("Always on Top"),
            trailingIcon: root.isAlwaysOnTop ? "check" : "",
            action: () => root.run("ToggleAlwaysOnTop")
        },
        {
            type: "item",
            icon: "align_horizontal_left",
            text: I18n.tr("Lock Snap Left"),
            trailingIcon: root.lockSnap === "left" ? "check" : "",
            action: () => root.run("ToggleLockSnapLeft")
        },
        {
            type: "item",
            icon: "align_horizontal_right",
            text: I18n.tr("Lock Snap Right"),
            trailingIcon: root.lockSnap === "right" ? "check" : "",
            action: () => root.run("ToggleLockSnapRight")
        },
        {
            type: "separator"
        },
        {
            type: "item",
            icon: "remove",
            text: I18n.tr("Minimize"),
            action: () => root.run("Iconify")
        },
        {
            type: "item",
            icon: "crop_square",
            text: I18n.tr("Maximize"),
            action: () => root.run("ToggleMaximize")
        },
        {
            type: "item",
            icon: "fullscreen",
            text: I18n.tr("Fullscreen"),
            action: () => root.run("ToggleFullscreen")
        },
        {
            type: "separator"
        },
        {
            type: "item",
            icon: "close",
            text: I18n.tr("Close"),
            action: () => root.run("Close")
        },
        {
            type: "item",
            icon: "dangerous",
            text: I18n.tr("Force Close"),
            isDestructive: true,
            action: () => root.run("ForceClose")
        }
    ]
}
