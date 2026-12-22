import QtQuick
import qs.DCommon.Design
import qs.Services
import qs.Widgets
import qs.Modules.DDash

DSeekbar {
    id: root

    required property var player

    height: DashMetrics.mediaSeekbarHeight
    activePlayer: root.player.activePlayer
    stableLength: root.player.presentation?.length ?? 0
    enabled: root.player.stableLength > 0
    forceFlat: DesignSystem.tahoe
    accentColor: DesignSystem.tahoe ? DesignSystem.textColor : root.player.accent
    accentTrackColor: DesignSystem.tahoe ? Theme.macGlassControlFillStrong : MediaAccentService.accentTrack
    accentSubtleColor: DesignSystem.tahoe ? Qt.rgba(DesignSystem.textColor.r, DesignSystem.textColor.g, DesignSystem.textColor.b, 0.5) : MediaAccentService.accentSubtle
    focusRingColor: MediaAccentService.focusRing
    isSeeking: root.player.isSeeking
    onIsSeekingChanged: root.player.isSeeking = isSeeking
}
