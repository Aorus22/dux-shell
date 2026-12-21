import QtQuick
import qs.Modules.DDash
import qs.Modules.DDash.Overview

QtObject {
    readonly property Component overviewTab: Component { OverviewTab {} }
    readonly property Component mediaTab: Component { MediaPlayerTab {} }
    readonly property Component wallpaperTab: Component { WallpaperTab {} }
    readonly property Component weatherTab: Component { WeatherTab {} }
    readonly property Component notificationsTab: Component { NotificationsTab {} }
    readonly property Component notificationsCard: Component { NotificationsOverviewCard {} }
    readonly property Component wellbeingTab: Component { WellbeingTab {} }
    readonly property Component wellbeingCard: Component { WellbeingOverviewCard {} }
    readonly property Component clockCard: Component { ClockCard {} }
    readonly property Component weatherCard: Component { WeatherOverviewCard {} }
    readonly property Component userCard: Component { UserInfoCard {} }
    readonly property Component calendarCard: Component { CalendarOverviewCard {} }
    readonly property Component mediaCard: Component { MediaOverviewCard {} }
    readonly property Component sysmonCard: Component { SystemMonitorCard {} }
    readonly property Component cpuCard: Component { CpuCard {} }
    readonly property Component memoryCard: Component { MemoryCard {} }
    readonly property Component networkCard: Component { NetworkCard {} }
    readonly property Component diskCard: Component { DiskCard {} }
    readonly property Component batteryCard: Component { BatteryCard {} }
}
