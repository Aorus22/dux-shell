pragma Singleton

import QtQuick
import Quickshell

/*
 * Jembatan pindah halaman app grid.
 *
 * Touchpad di mesin ini tidak mengirim scroll horizontal yang bisa dipakai
 * Qt (selalu vertikal lebih besar), jadi gerakan dua jari dibaca oleh
 * daemon input backend compositor dari event libinput mentah. Daemon itu mengirim
 * delta horizontal secara terus-menerus (bukan satu "step" setelah ambang),
 * supaya PagedAppsGrid bisa menggeser halaman 1:1 dengan jari lalu
 * menyelesaikan snap saat gerakan berhenti.
 *
 * `pageRequested` tetap ada untuk roda mouse, keyboard, dan IPC debug.
 */
Singleton {
    id: root

    // Lompat satu halaman (roda mouse / keyboard / IPC).
    signal pageRequested(int step)
    // Tarikan touchpad yang mengikuti jari.
    signal dragStarted()
    signal dragUpdated(real dx)
    signal dragEnded()

    function request(step) {
        const value = Number(step) || 0;
        if (value === 0)
            return;
        pageRequested(value > 0 ? 1 : -1);
    }

    function beginDrag() {
        dragStarted();
    }

    function drag(dx) {
        const value = Number(dx) || 0;
        if (value !== 0)
            dragUpdated(value);
    }

    function endDrag() {
        dragEnded();
    }
}
