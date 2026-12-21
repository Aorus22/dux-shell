import QtQuick
import Quickshell.Widgets
import qs.Common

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

    readonly property string assetPath: {
        if (showRepoBadge && source === "pacman-repo")
            return "../../assets/package-sources/pacman-repo.svg";
        if (showRepoBadge && source === "aur")
            return "../../assets/package-sources/aur.svg";
        if (showRepoBadge && source === "rpm-repo")
            return "../../assets/package-sources/rpm-repo.svg";
        if (showRepoBadge && source === "copr")
            return "../../assets/package-sources/copr.svg";
        return sourceAsset[source] || "";
    }

    visible: badgeVisible && (showRepoBadge || SettingsData.dankLauncherV2ShowSourceBadges) && assetPath.length > 0
    implicitWidth: glyphSize
    implicitHeight: glyphSize

    IconImage {
        anchors.fill: parent
        source: root.assetPath ? Qt.resolvedUrl(root.assetPath) : ""
        implicitSize: root.glyphSize * 2
        backer.sourceSize: Qt.size(root.glyphSize * 2, root.glyphSize * 2)
        smooth: true
        mipmap: true
        asynchronous: true
    }
}
