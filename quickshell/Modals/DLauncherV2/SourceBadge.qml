import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Common as DCommon

Item {
    id: root

    property string source: ""
    property int glyphSize: Theme.iconSizeSmall
    property bool badgeVisible: true
    property bool showRepoBadge: false

    readonly property var sourceAsset: ({
            "flatpak": "../../assets/package-sources/flatpak.svg",
            "snap": "../../assets/package-sources/snap.svg",
            "appimage": "../../assets/package-sources/appimage.svg",
            "nix": "../../assets/package-sources/nix.svg",
            "waydroid": "../../assets/package-sources/waydroid.svg",
            "pacman-local": "../../assets/package-sources/pacman-local.svg",
            "rpm-local": "../../assets/package-sources/rpm-local.svg",
            "custom": "../../assets/package-sources/custom.svg"
        })

    readonly property var repoAsset: ({
            "pacman-repo": "../../assets/package-sources/pacman-repo.svg",
            "aur": "../../assets/package-sources/aur.svg",
            "rpm-repo": "../../assets/package-sources/rpm-repo.svg",
            "copr": "../../assets/package-sources/copr.svg"
        })

    readonly property var themeIcon: ({
            "steam": "steam"
        })

    readonly property string iconSource: {
        const asset = (showRepoBadge && repoAsset[source]) || sourceAsset[source];
        if (asset)
            return Qt.resolvedUrl(asset);
        if (themeIcon[source])
            return Quickshell.iconPath(themeIcon[source], true);
        return "";
    }

    visible: badgeVisible && (showRepoBadge || SettingsData.dankLauncherV2ShowSourceBadges) && iconSource.length > 0
    implicitWidth: glyphSize
    implicitHeight: glyphSize

    IconImage {
        anchors.fill: parent
        source: root.iconSource
        backer.sourceSize: {
            const size = DCommon.Paths.iconLoadSize(root.iconSource, root.glyphSize, Screen.devicePixelRatio);
            return Qt.size(size, size);
        }
        smooth: true
        mipmap: true
        asynchronous: true
    }
}
