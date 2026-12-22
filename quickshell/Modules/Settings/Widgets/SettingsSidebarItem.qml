import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

Rectangle {
    id: root

    property string iconName: ""
    property string title: ""
    property string hint: ""
    property string accent: ""
    property bool active: false
    property bool highlighted: false

    signal clicked(bool keyboard)

    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.description: hint
    Accessible.onPressAction: clicked(true)

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Space:
        case Qt.Key_Return:
        case Qt.Key_Enter:
            root.clicked(true);
            event.accepted = true;
            break;
        }
    }

    readonly property var accentPair: Theme.accent(accent)
    readonly property color macBadgeColor: {
        const key = (accent || iconName || title || "").toLowerCase();
        if (key.includes("wifi") || key.includes("network") || key.includes("bluetooth") || key.includes("display") || key.includes("monitor") || key.includes("blue") || key.includes("globe") || key.includes("language") || key.includes("keyboard"))
            return "#007AFF";
        if (key.includes("battery") || key.includes("power") || key.includes("bolt") || key.includes("energy") || key.includes("green"))
            return "#34C759";
        if (key.includes("wallpaper") || key.includes("image") || key.includes("cyan") || key.includes("teal") || key.includes("secondary"))
            return "#30B0C7";
        if (key.includes("notif") || key.includes("bell") || key.includes("orange") || key.includes("warn") || key.includes("sun"))
            return "#FF9500";
        if (key.includes("sound") || key.includes("audio") || key.includes("volume") || key.includes("media") || key.includes("red") || key.includes("security") || key.includes("shield") || key.includes("lock"))
            return "#FF3B30";
        if (key.includes("wellbeing") || key.includes("focus") || key.includes("purple") || key.includes("night") || key.includes("moon") || key.includes("time"))
            return "#AF52DE";
        if (key.includes("appearance") || key.includes("layer") || key.includes("style") || key.includes("dock") || key.includes("dark") || key.includes("dash"))
            return Theme.isLightMode ? "#1C1C1E" : "#3A3A3C";
        if (key.includes("pink") || key.includes("tertiary") || key.includes("heart"))
            return "#FF2D55";
        if (key.includes("user") || key.includes("account") || key.includes("person"))
            return "#5856D6";
        return "#8E8E93";
    }
    readonly property color badgeColor: SettingsMetrics.navIconBadges ? accentPair?.container ?? Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha) : "transparent"
    readonly property color glyphColor: {
        if (SettingsMetrics.navIconBadges)
            return accentPair?.onContainer ?? Theme.primary;
        return active ? Theme.onSelectedContainer : Theme.primary;
    }
    property bool isFirstInGroup: true
    property bool isLastInGroup: true
    property real topRadius: {
        if (!SettingsMetrics.isMaterial)
            return SettingsMetrics.sidebarItemRadius;
        return SettingsData.blurEnabled ? 10 : ((active && Theme.shapeMorph) || isFirstInGroup ? Theme.groupedListOuterRadius : SettingsMetrics.groupInnerRadius);
    }
    property real bottomRadius: {
        if (!SettingsMetrics.isMaterial)
            return SettingsMetrics.sidebarItemRadius;
        return SettingsData.blurEnabled ? 10 : ((active && Theme.shapeMorph) || isLastInGroup ? Theme.groupedListOuterRadius : SettingsMetrics.groupInnerRadius);
    }

    Behavior on topRadius {
        enabled: Theme.currentAnimationSpeed !== SettingsData.AnimationSpeed.None
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    Behavior on bottomRadius {
        enabled: Theme.currentAnimationSpeed !== SettingsData.AnimationSpeed.None
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    width: parent?.width ?? 0
    height: !SettingsMetrics.isMaterial ? SettingsMetrics.navItemMinHeight : Math.max(SettingsMetrics.navItemMinHeight, textColumn.implicitHeight + Theme.spacingS * 2)
    topLeftRadius: topRadius
    topRightRadius: topRadius
    bottomLeftRadius: bottomRadius
    bottomRightRadius: bottomRadius
    color: {
        if (SettingsMetrics.isTahoe)
            return active ? Theme.primary : "transparent";
        if (SettingsMetrics.isAdwaita)
            return active ? SettingsMetrics.controlSurface : "transparent";
        if (SettingsMetrics.isPaper)
            return active ? Theme.withAlpha(Theme.primary, 0.16) : "transparent";
        return active ? SettingsMetrics.selectedRowColor : (SettingsData.blurEnabled ? "transparent" : SettingsMetrics.sidebarRowColor);
    }
    border.width: SettingsMetrics.isPaper && active ? 1 : ((SettingsMetrics.isMaterial && !SettingsData.blurEnabled) ? SettingsMetrics.groupEdgeWidth : 0)
    border.color: SettingsMetrics.isPaper && active ? SettingsMetrics.paperBorder : Theme.outlineMedium

    // Tactile bookmark strip on active Paper navigation item
    Rectangle {
        visible: SettingsMetrics.isPaper && root.active
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 5
        anchors.bottomMargin: 5
        width: 3
        radius: 1.5
        color: Theme.primary
    }

    Rectangle {
        x: Theme.spacingL
        width: parent.width - Theme.spacingL * 2
        height: Theme.dividerWidth
        visible: SettingsMetrics.isMaterial && !SettingsData.blurEnabled && SettingsMetrics.continuousGroups && !root.isFirstInGroup && !root.active
        color: SettingsMetrics.groupDividerColor
    }

    Behavior on color {
        enabled: Theme.currentAnimationSpeed !== SettingsData.AnimationSpeed.None
        ColorAnimation {
            duration: SettingsMetrics.fadeDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
        }
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topRadius
        topRightRadius: root.topRadius
        bottomLeftRadius: root.bottomRadius
        bottomRightRadius: root.bottomRadius
        color: Theme.surfaceText
        opacity: mouseArea.pressed ? Theme.stateLayerPressed : focusRing.visible ? Theme.stateLayerFocus : (mouseArea.containsMouse || root.highlighted ? Theme.stateLayerHover : 0)

        Behavior on opacity {
            enabled: Theme.currentAnimationSpeed !== SettingsData.AnimationSpeed.None
            NumberAnimation {
                duration: SettingsMetrics.fadeDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }
    }

    DRipple {
        id: ripple
        visible: SettingsMetrics.isMaterial
        rippleColor: Theme.surfaceText
        topLeftRadius: root.topRadius
        topRightRadius: root.topRadius
        bottomLeftRadius: root.bottomRadius
        bottomRightRadius: root.bottomRadius
    }

    Rectangle {
        id: iconCircle
        width: SettingsMetrics.isTahoe ? 22 : (SettingsMetrics.isAdwaita ? 18 : (SettingsMetrics.isPaper ? 20 : SettingsMetrics.navIconSize))
        height: width
        radius: SettingsMetrics.isTahoe ? 6 : (SettingsMetrics.isPaper ? 4 : (SettingsData.blurEnabled ? 8 : Theme.fullRadius(width, height)))
        anchors.left: parent.left
        anchors.leftMargin: SettingsMetrics.isTahoe ? 10 : ((SettingsMetrics.isAdwaita || SettingsMetrics.isPaper) ? 12 : Theme.spacingL)
        anchors.verticalCenter: parent.verticalCenter
        color: SettingsMetrics.isTahoe ? root.macBadgeColor : (SettingsMetrics.isMaterial ? root.badgeColor : "transparent")
        border.width: 0
        border.color: "transparent"

        Behavior on color {
            enabled: Theme.currentAnimationSpeed !== SettingsData.AnimationSpeed.None
            ColorAnimation {
                duration: SettingsMetrics.fadeDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }

        DIcon {
            anchors.centerIn: parent
            name: root.iconName
            size: SettingsMetrics.isTahoe ? 14 : ((SettingsMetrics.isAdwaita || SettingsMetrics.isPaper) ? 16 : Theme.iconSizeMedium)
            color: SettingsMetrics.isTahoe ? "#ffffff" : ((SettingsMetrics.isAdwaita || SettingsMetrics.isPaper) ? (root.active && SettingsMetrics.isPaper ? Theme.primary : SettingsMetrics.contentTextColor) : root.glyphColor)
            filled: SettingsMetrics.isTahoe ? true : root.active
        }
    }

    Column {
        id: textColumn
        anchors.left: iconCircle.right
        anchors.leftMargin: !SettingsMetrics.isMaterial ? 10 : Theme.spacingM
        anchors.right: parent.right
        anchors.rightMargin: !SettingsMetrics.isMaterial ? 10 : Theme.spacingL
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXXS

        StyledText {
            width: parent.width
            text: root.title
            font.pixelSize: Theme.fontSizeMedium
            font.weight: (SettingsMetrics.isTahoe && root.active) ? Font.DemiBold : ((SettingsMetrics.isAdwaita || SettingsMetrics.isPaper) ? (root.active ? Font.Bold : Font.Normal) : Theme.fontWeightMedium)
            color: SettingsMetrics.isTahoe ? (root.active ? Theme.onPrimary : Theme.macGlassTextColor) : ((SettingsMetrics.isAdwaita || SettingsMetrics.isPaper) ? SettingsMetrics.contentTextColor : (root.active ? Theme.onSelectedContainer : Theme.surfaceText))
            wrapMode: !SettingsMetrics.isMaterial ? Text.NoWrap : Text.WordWrap
            elide: !SettingsMetrics.isMaterial ? Text.ElideRight : Text.ElideNone
            horizontalAlignment: Text.AlignLeft
        }

        StyledText {
            width: parent.width
            text: root.hint
            font.pixelSize: Theme.fontSizeSmall
            color: root.active ? Theme.onSelectedContainer : Theme.surfaceVariantText
            wrapMode: Text.WordWrap
            visible: SettingsMetrics.isMaterial && root.hint !== ""
            horizontalAlignment: Text.AlignLeft
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            focusRing.pointerFocused = true;
            root.forceActiveFocus(Qt.MouseFocusReason);
            ripple.trigger(mouse.x, mouse.y);
        }
        onClicked: root.clicked(false)
    }

    FocusRing {
        id: focusRing
        anchors.margins: Theme.focusRingWidth / 2
        topLeftRadius: Math.max(0, root.topRadius - Theme.focusRingWidth / 2)
        topRightRadius: topLeftRadius
        bottomLeftRadius: Math.max(0, root.bottomRadius - Theme.focusRingWidth / 2)
        bottomRightRadius: bottomLeftRadius
    }
}
