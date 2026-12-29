import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Widgets

// Menu window ala DMS (rounded, blur, animasi) untuk window yang sedang fokus.
DContextMenu {
    id: root

    layerNamespace: "dms:window-menu"
    keyboardNavigable: true

    property bool isAlwaysOnTop: false
    property string lockSnap: "none"
    property int _stateGeneration: 0

    function refreshActiveWindowState() {
        const gen = ++_stateGeneration;
        root.isAlwaysOnTop = false;
        root.lockSnap = "none";
        CompositorService.backend.queryActiveWindow(info => {
            if (gen !== root._stateGeneration || !info)
                return;
            root.isAlwaysOnTop = info.pinned;
            root.lockSnap = info.snapLock;
        });
    }

    // POSISI. Pemanggil IPC mengirim koordinat kursor dari compositor. Koordinat itu
    // LOGIS di ruang layout, dan `Quickshell.screens[i].x/y/width/height` juga logis.
    // Jadi x,y dipakai apa adanya: yang perlu hanya memilih output yang benar
    // lalu kurangi origin output-nya. (Sempat ada yang menganggapnya piksel
    // fisik lalu membaginya dengan scale; itu salah dan menggandakan konversi.)
    //
    // Argumen ke-3 opsional: nama output dari compositor (kalau pemanggil
    // tahu namanya). Kalau kosong, output dicari lewat hit-test.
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
    // yang fullscreen (layer-shell menggenggam pointer), jadi mousebind compositor
    // tidak pernah jalan dan menu tetap menempel di titik pertama. Handler ini
    // memindahkannya ke titik klik baru. DesktopContextMenu punya handler yang
    // sama; WindowMenu sebelumnya tidak.
    onBackdropRightClicked: (x, y) => {
        root.refreshActiveWindowState();
        root.open(root.targetScreen, x, y, false);
    }

    function run(actionName) {
        CompositorService.backend.runWindowAction(actionName);
        root.hide();
    }

    menuItems: [
        {
            type: "item",
            icon: "open_with",
            text: I18n.tr("Move"),
            action: () => root.run("move")
        },
        {
            type: "item",
            icon: "aspect_ratio",
            text: I18n.tr("Resize"),
            action: () => root.run("resize")
        },
        {
            type: "separator"
        },
        {
            type: "item",
            icon: "push_pin",
            text: I18n.tr("Always on Top"),
            trailingIcon: root.isAlwaysOnTop ? "check" : "",
            action: () => root.run("pin")
        },
        {
            type: "item",
            icon: "align_horizontal_left",
            text: I18n.tr("Lock Snap Left"),
            trailingIcon: root.lockSnap === "left" ? "check" : "",
            action: () => root.run("snapLockLeft")
        },
        {
            type: "item",
            icon: "align_horizontal_right",
            text: I18n.tr("Lock Snap Right"),
            trailingIcon: root.lockSnap === "right" ? "check" : "",
            action: () => root.run("snapLockRight")
        },
        {
            type: "separator"
        },
        {
            type: "item",
            icon: "remove",
            text: I18n.tr("Minimize"),
            action: () => root.run("minimize")
        },
        {
            type: "item",
            icon: "crop_square",
            text: I18n.tr("Maximize"),
            action: () => root.run("maximize")
        },
        {
            type: "item",
            icon: "fullscreen",
            text: I18n.tr("Fullscreen"),
            action: () => root.run("fullscreen")
        },
        {
            type: "separator"
        },
        {
            type: "item",
            icon: "close",
            text: I18n.tr("Close"),
            action: () => root.run("close")
        },
        {
            type: "item",
            icon: "dangerous",
            text: I18n.tr("Force Close"),
            isDestructive: true,
            action: () => root.run("kill")
        }
    ]
}
