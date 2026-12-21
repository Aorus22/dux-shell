pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import qs.Common
import qs.Services

// [patch lokal] Buka jendela aplikasi pemutar media aktif.
//
// Urutan: jendela yang sudah ada (termasuk minimized) -> ikon tray (Activate)
// -> launch desktop entry kalau aplikasinya belum jalan / tray-only tanpa
// Activate. Dipakai oleh widget media di bar dan chip "Listening from ...".
Singleton {
    id: root

    function playerIdentity(player) {
        return player && "identity" in player ? String(player.identity || "") : "";
    }

    function playerDesktopEntry(player) {
        return player && "desktopEntry" in player ? String(player.desktopEntry || "") : "";
    }

    function normalized(value) {
        return String(value || "").toLowerCase().trim().replace(/\.desktop$/, "");
    }

    // Jangan pakai Paths.isAppIdMatch(appId, identity, desktopEntry): fungsi itu
    // juga mencocokkan desktopEntry pemutar, sehingga identity "sonora" cocok
    // dengan SEMUA toplevel (desktopEntry pemutar mengandung "sonora").
    function appMatches(appId, identity, desktopEntry) {
        const id = normalized(appId);
        if (!id)
            return false;
        const identityKey = normalized(identity);
        const desktopKey = normalized(desktopEntry);
        if (desktopKey && (id === desktopKey
                || id.endsWith("." + desktopKey)
                || desktopKey.endsWith("." + id)))
            return true;
        if (identityKey && (id === identityKey || id.endsWith("." + identityKey)))
            return true;
        const lastSegment = id.slice(id.lastIndexOf(".") + 1);
        if (identityKey && lastSegment === identityKey)
            return true;
        if (desktopKey && lastSegment === desktopKey)
            return true;
        return false;
    }

    function findToplevel(identity, desktopEntry) {
        const values = ToplevelManager.toplevels?.values ?? [];
        for (let i = 0; i < values.length; i++) {
            const toplevel = values[i];
            if (appMatches(toplevel?.appId, identity, desktopEntry))
                return toplevel;
        }
        return null;
    }

    function findTrayItem(identity, desktopEntry) {
        const items = SystemTray.items?.values ?? [];
        const wanted = (identity || "").toLowerCase();
        for (let i = 0; i < items.length; i++) {
            const item = items[i];
            if (!item)
                continue;
            if (appMatches(item.id, identity, desktopEntry))
                return item;
            const title = String(item.title || "").toLowerCase();
            if (wanted && title && (title.includes(wanted) || wanted.includes(title)))
                return item;
        }
        return null;
    }

    function desktopEntryFor(identity, desktopEntry) {
        let entry = SessionService.resolveDesktopId(desktopEntry);
        if (entry)
            return entry;
        if (identity) {
            entry = SessionService.resolveDesktopId(identity + ".desktop");
            if (entry)
                return entry;
        }
        return DesktopEntries.heuristicLookup(identity || desktopEntry || "");
    }

    function openPlayer(player) {
        if (!player)
            return false;
        const identity = playerIdentity(player);
        const desktopEntry = playerDesktopEntry(player);
        if (!identity && !desktopEntry)
            return false;

        const toplevel = findToplevel(identity, desktopEntry);
        if (toplevel) {
            CompositorService.activateToplevel(toplevel);
            return true;
        }

        const tray = findTrayItem(identity, desktopEntry);
        if (tray && !tray.onlyMenu) {
            tray.activate();
            return true;
        }

        const entry = desktopEntryFor(identity, desktopEntry);
        if (entry) {
            SessionService.launchDesktopEntry(entry, false);
            return true;
        }
        return false;
    }

    function openActive() {
        return openPlayer(MprisController.activePlayer);
    }
}
