pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Design
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.DDash
import "../../../Common/Format.js" as Format
import "../../../DCommon/Common/FocusNavigation.js" as FocusNavigation

MediaChromeBase {
    id: root

    readonly property real contentWidth: Math.max(0, width - (padding + DashMetrics.cardBorderWidth) * 2)
    readonly property bool compact: width < Theme.smallBreakpoint
    // Whole pixels throughout: the lyrics draw through a layer, and a layer placed between pixels
    // resamples every glyph.
    readonly property real artColumnWidth: compact ? contentWidth : Math.round((contentWidth - Theme.spacingXL) * DashMetrics.mediaArtColumnRatio)
    readonly property real deckWidth: compact ? contentWidth : contentWidth - artColumnWidth - Theme.spacingXL
    readonly property real artworkSize: Math.round(Math.min(artColumnWidth, artSize))
    readonly property bool lyricsShown: root.player.lyricsOpen
    readonly property bool miniArtVisible: lyricsShown && !compact
    readonly property real miniArtSize: 60
    readonly property bool cardBackgrounds: root.player.options?.cardBackgrounds ?? MediaOptions.defaults.cardBackgrounds
    readonly property real cardPadding: cardBackgrounds ? Theme.spacingL : (DesignSystem.tahoe ? Theme.spacingL : 0)
    // The transport takes what the artwork leaves over, so both columns end up about as tall.
    // seekBlock.visible reads false while a sheet hides the controls, which would resize the transport.
    readonly property bool seekShown: seekbarEnabled && !!presentation
    readonly property real deckFixedHeight: sourceRow.height + titleBlock.height + (seekShown ? seekBlock.height + Theme.spacingL : 0) + optionGroup.height + cardPadding * 2 + Theme.spacingXL * 2 + Theme.spacingL
    readonly property real transportSize: DesignSystem.tahoe ? 52 : Math.round(Math.max(Theme.buttonHeightM, Math.min(DashMetrics.mediaTransportMaxHeight, artworkSize - deckFixedHeight)))
    readonly property real stageWidth: lyricsShown && !compact ? artColumnWidth : artworkSize
    readonly property real stageHeight: lyricsShown && !compact ? Math.max(artworkSize, deck.height) : artworkSize
    readonly property real columnHeight: compact ? stageHeight + Theme.spacingXL + deck.height : Math.max(stageHeight, deck.height)

    surfaceColor: DesignSystem.material ? Theme.foregroundColor(Theme.hostSurface) : DashMetrics.cardColor
    baseHeight: Math.max(DashMetrics.tabMinHeight, padding * 2 + columnHeight)
    focusTargets: [playerButton, openAppButton].concat(seekbar.canSeek && root.hasSeekbar ? [seekbar] : [], transport.focusTargets, optionGroup.segments)
    panelButtons: [playerButton, volumeButton, outputButton]
    inlinePanel: playbackSheet

    MediaArtView {
        id: stage

        x: {
            const start = root.compact || !I18n.isRtl ? 0 : parent.width - root.artColumnWidth;
            return Math.round(start + (root.artColumnWidth - width) / 2);
        }
        y: root.compact ? 0 : Math.round((parent.height - height) / 2)
        width: root.stageWidth
        height: root.stageHeight
        player: root.player
        holdArt: TrackArtService.loading && TrackArtService.resolvedArtUrl === ""
    }

    Item {
        id: deck

        x: root.compact || I18n.isRtl ? 0 : parent.width - width
        y: root.compact ? stage.height + Theme.spacingXL : Math.round((parent.height - height) / 2)
        width: root.deckWidth
        height: controls.height

        Column {
            id: controls

            width: parent.width
            spacing: Theme.spacingXL
            opacity: playbackSheet.controlsOpacity
            visible: opacity > 0 || !playbackSheet.opened
            enabled: !playbackSheet.opened
            transform: Translate {
                x: playbackSheet.controlsShift
            }

            // [local patch] Audio source selector is always left-clickable (shows count when > 1)
            // plus a separate icon button to open the player app.
            Item {
                id: sourceRow

                width: parent.width
                height: Theme.buttonHeightXS

                Row {
                    x: (root.miniArtVisible || (DesignSystem.tahoe && !root.compact)) ? 0 : Math.round((parent.width - width) / 2)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingS
                    visible: !!root.presentation

                    DButton {
                        id: playerButton

                        readonly property string panelId: "players"
                        readonly property int sourceCount: root.player.selectablePlayerCount

                        focusRingColor: MediaAccentService.focusRing
                        anchors.verticalCenter: parent.verticalCenter
                        maximumWidth: Math.max(0, sourceRow.width - openAppButton.width - Theme.spacingS)
                        buttonHeight: Theme.buttonHeightXS
                        horizontalPadding: Theme.spacingM
                        iconName: sourceCount > 1 ? "swap_horiz" : "expand_more"
                        text: (root.presentation?.identity ?? "") + (sourceCount > 1 ? " · " + sourceCount : "")
                        backgroundColor: DesignSystem.tahoe ? Theme.macGlassControlFill : (sourceCount > 1 ? MediaAccentService.accentSecondaryContainer : Theme.surfaceContainerHigh)
                        textColor: DesignSystem.tahoe ? DesignSystem.textColor : (sourceCount > 1 ? MediaAccentService.onAccentSecondaryContainer : Theme.surfaceText)
                        tooltipText: sourceCount > 1 ? I18n.tr("Players", "Media player selection") + " (" + sourceCount + ")" : I18n.tr("Players", "Media player selection")
                        Accessible.name: tooltipText + ": " + (root.presentation?.identity ?? "")
                        onClicked: root.player.togglePanel(panelId, playerButton)
                    }

                    DIconButton {
                        id: openAppButton

                        anchors.verticalCenter: parent.verticalCenter
                        buttonSize: Theme.buttonHeightXS
                        width: buttonSize
                        height: buttonSize
                        variant: "tonal"
                        iconName: "open_in_new"
                        iconSize: Theme.iconSizeSmall
                        containerColor: DesignSystem.tahoe ? Theme.macGlassControlFill : Theme.surfaceContainerHigh
                        contentColor: DesignSystem.tahoe ? DesignSystem.textMuted : Theme.onSurfaceVariant
                        focusRingColor: MediaAccentService.focusRing
                        tooltipText: I18n.tr("Open app", "Open the app playing this media")
                        onClicked: MediaAppOpener.openActive()
                    }
                }
            }

            Item {
                width: parent.width
                height: deckCard.height + root.cardPadding * 2

                Rectangle {
                    anchors.fill: parent
                    visible: DesignSystem.tahoe || root.cardBackgrounds
                    radius: DashMetrics.surfaceRadius
                    color: DesignSystem.tahoe ? DashMetrics.panelCardColor : DashMetrics.cardColor
                    border.width: DashMetrics.cardBorderWidth
                    border.color: DashMetrics.cardBorderColor
                }

                Column {
                    id: deckCard

                    x: root.cardPadding
                    y: root.cardPadding
                    width: parent.width - root.cardPadding * 2
                    spacing: Theme.spacingXL

                    // [local patch] When lyrics are open, show a clean album art thumbnail beside the title
                    // instead of a full-card blurred wallpaper.
                    Item {
                        id: titleBlock

                        width: parent.width
                        height: root.miniArtVisible ? Math.max(root.miniArtSize, titleCol.height) : titleCol.height

                        // Measured from the token, not from titleText's font, which takes its size from here.
                        StyledTextMetrics {
                            id: fullSizeTitle
                            text: root.title
                            fontToken: root.titleFontToken
                            font.weight: DesignSystem.tahoe ? Font.DemiBold : Font.Normal
                            font.variableAxes: !DesignSystem.tahoe && titleText.expressiveFont ? DashMetrics.mediaTitleFontAxes : ({})
                            font.pixelSize: DesignSystem.tahoe ? (root.miniArtVisible ? Theme.fontSizeXLarge : Theme.fontSizeXXLarge) : (root.miniArtVisible ? Theme.fontSizeXXLarge : Theme.fontSizeDisplay)
                        }

                        FontMetrics {
                            id: fullSizeTitleFont
                            font: fullSizeTitle.font
                        }

                        Item {
                            id: miniArtWrap

                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.miniArtSize
                            height: root.miniArtSize
                            visible: root.miniArtVisible

                            MediaArtwork {
                                anchors.fill: parent
                                cornerRadius: DashMetrics.cardRadius
                                placeholderIconSize: Theme.iconSizeLarge
                                artUrl: (TrackArtService.loading && TrackArtService.resolvedArtUrl === "") ? "" : root.artUrl
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: DashMetrics.cardRadius
                                color: "transparent"
                                border.width: DashMetrics.cardBorderWidth
                                border.color: DashMetrics.cardBorderColor
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaAppOpener.openActive()
                            }
                        }

                        Column {
                            id: titleCol

                            anchors.left: root.miniArtVisible ? miniArtWrap.right : parent.left
                            anchors.leftMargin: root.miniArtVisible ? Theme.spacingM : 0
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingXS

                            ScrollingText {
                                id: titleText

                                readonly property bool expressiveFont: !DesignSystem.tahoe && root.titleFontToken === "ui"
                                readonly property real basePx: DesignSystem.tahoe ? (root.miniArtVisible ? Theme.fontSizeXLarge : Theme.fontSizeXXLarge) : (root.miniArtVisible ? Theme.fontSizeXXLarge : Theme.fontSizeDisplay)
                                readonly property real minPx: DesignSystem.tahoe ? Theme.fontSizeLarge : (root.miniArtVisible ? Theme.fontSizeXLarge : Theme.fontSizeXXLarge)
                                readonly property real fittedPixelSize: {
                                    if (fullSizeTitle.advanceWidth <= width)
                                        return basePx;
                                    return Math.max(minPx, Math.floor(basePx * width / fullSizeTitle.advanceWidth));
                                }

                                width: parent.width
                                height: Math.ceil(fullSizeTitleFont.height)
                                text: root.title
                                fontToken: root.titleFontToken
                                color: DesignSystem.tahoe ? DesignSystem.textColor : Theme.surfaceText
                                font.pixelSize: fittedPixelSize
                                // The bundled static weights share the family name and carry no axes, so
                                // the regular weight selects the variable font and wght sets the weight.
                                font.weight: DesignSystem.tahoe ? Font.DemiBold : Font.Normal
                                font.variableAxes: expressiveFont ? DashMetrics.mediaTitleFontAxes : ({})
                                horizontalAlignment: (root.miniArtVisible || (DesignSystem.tahoe && !root.compact)) ? Text.AlignLeft : Text.AlignHCenter
                                active: root.scrolling
                                loop: true
                                fadeEdges: true
                                pxPerMs: DashMetrics.mediaTextScrollSpeed / 1000
                                frameDriven: true
                            }

                            ScrollingText {
                                width: parent.width
                                text: [root.artist, root.album].filter(Boolean).join(" · ") || " "
                                color: DesignSystem.tahoe ? DesignSystem.textMuted : Theme.onSurfaceVariant
                                font.pixelSize: Theme.fontSizeMedium
                                horizontalAlignment: (root.miniArtVisible || (DesignSystem.tahoe && !root.compact)) ? Text.AlignLeft : Text.AlignHCenter
                                active: root.scrolling
                                loop: true
                                fadeEdges: true
                                pxPerMs: DashMetrics.mediaTextScrollSpeed / 1000
                                frameDriven: true
                            }
                        }
                    }

                    Column {
                        id: controlsBlock

                        width: parent.width
                        spacing: Theme.spacingL

                        // Kept for a length-less stream, so the deck does not resize when one comes up.
                        Column {
                            id: seekBlock

                            width: parent.width
                            spacing: Theme.spacingXS
                            visible: root.seekShown
                            LayoutMirroring.enabled: false
                            LayoutMirroring.childrenInherit: true

                            MediaSeekbar {
                                id: seekbar
                                width: parent.width
                                opacity: root.hasSeekbar ? 1 : 0
                                height: DesignSystem.tahoe ? 16 : DashMetrics.mediaSeekbarExpressiveHeight
                                player: root.player
                                accentTrackColor: DesignSystem.tahoe ? Theme.macGlassControlFillStrong : MediaAccentService.accentRail
                                waveLineWidth: DesignSystem.tahoe ? 5 : DashMetrics.mediaSeekbarExpressiveLineWidth
                                waveAmplitude: DesignSystem.tahoe ? 0 : DashMetrics.mediaSeekbarExpressiveAmplitude
                                wavelength: DashMetrics.mediaSeekbarExpressiveWavelength
                                showHandle: !DesignSystem.tahoe
                                handleSize: DashMetrics.mediaSeekbarHandleSize
                                handleDragWidth: DashMetrics.mediaSeekbarHandleDragWidth
                                handleDragHeight: DashMetrics.mediaSeekbarHandleDragHeight
                                handleGap: DashMetrics.mediaSeekbarHandleGap
                            }

                            Item {
                                width: parent.width
                                height: elapsed.implicitHeight
                                opacity: root.hasSeekbar ? 1 : 0

                                MediaTimeLabel {
                                    id: elapsed
                                    anchors.left: parent.left
                                    horizontalAlignment: Text.AlignLeft
                                    text: Format.formatDuration(seekbar.value * (root.presentation?.length ?? 0), true)
                                    reserveText: duration.text
                                }

                                MediaTimeLabel {
                                    id: duration
                                    anchors.right: parent.right
                                    horizontalAlignment: Text.AlignRight
                                    text: Format.formatDuration(root.presentation?.length ?? 0, true)
                                }
                            }
                        }

                        MediaTransport {
                            id: transport
                            anchors.horizontalCenter: DesignSystem.tahoe ? parent.horizontalCenter : undefined
                            width: DesignSystem.tahoe ? implicitWidth : parent.width
                            player: root.player
                            presentation: root.presentation
                            buttonSize: root.transportSize
                            visible: hasControls
                        }

                        Row {
                            id: optionGroup

                            readonly property var segments: [lyricsButton, shuffleButton, repeatButton, volumeButton, outputButton]
                            readonly property var shownSegments: segments.filter(segment => segment.visible)
                            readonly property real segmentWidth: DesignSystem.tahoe ? Theme.buttonHeightS : Theme.buttonHeightM
                            readonly property real outerRadius: Theme.fullRadius(Theme.buttonHeightS, Theme.buttonHeightS)
                            readonly property real innerRadius: Math.min(Theme.innerRadius("s"), outerRadius)
                            readonly property real pressedInnerRadius: Math.min(Theme.innerRadius("xs"), outerRadius)

                            function joinRadius(segment) {
                                if (DesignSystem.tahoe)
                                    return outerRadius;
                                if (!Theme.shapeMorph)
                                    return innerRadius;
                                if (segment.pressed)
                                    return pressedInnerRadius;
                                return segment.checked ? outerRadius : innerRadius;
                            }

                            function leadingRadius(segment) {
                                return DesignSystem.tahoe || segment === shownSegments[0] ? outerRadius : joinRadius(segment);
                            }

                            function trailingRadius(segment) {
                                return DesignSystem.tahoe || segment === shownSegments[shownSegments.length - 1] ? outerRadius : joinRadius(segment);
                            }

                            anchors.horizontalCenter: parent.horizontalCenter
                            height: Theme.buttonHeightS
                            spacing: DesignSystem.tahoe ? Theme.spacingS : DesignSystem.groupedListGap
                            LayoutMirroring.enabled: false
                            LayoutMirroring.childrenInherit: true

                            Keys.onPressed: event => event.accepted = FocusNavigation.handleHorizontalKey(event, segments, false)

                            OptionButton {
                                id: lyricsButton

                                visible: root.player.lyricsEnabled
                                enabled: !!root.presentation
                                iconName: "lyrics"
                                checkable: true
                                checked: root.player.lyricsOpen
                                tooltipText: I18n.tr("Lyrics", "Media player lyrics button")
                                onClicked: root.player.toggleLyrics(lyricsButton)
                            }

                            DashTransportButton {
                                id: shuffleButton
                                player: root.player
                                mediaAction: "shuffle"
                                width: optionGroup.segmentWidth
                                variant: DesignSystem.tahoe ? "standard" : "tonal"
                                iconFilled: checked
                                containerColor: DesignSystem.tahoe ? (checked ? Theme.macGlassControlFillStrong : "transparent") : (checked ? MediaAccentService.accent : MediaAccentService.accentContainer)
                                contentColor: DesignSystem.tahoe ? (checked ? (DesignSystem.tahoeSemantic ? "#ff375f" : DesignSystem.accentColor) : DesignSystem.textMuted) : (checked ? MediaAccentService.onAccent : MediaAccentService.onAccentContainer)

                                MediaSegmentShape {
                                    group: optionGroup
                                }
                            }

                            DashTransportButton {
                                id: repeatButton
                                player: root.player
                                mediaAction: "repeat"
                                width: optionGroup.segmentWidth
                                variant: DesignSystem.tahoe ? "standard" : "tonal"
                                iconFilled: checked
                                containerColor: DesignSystem.tahoe ? (checked ? Theme.macGlassControlFillStrong : "transparent") : (checked ? MediaAccentService.accent : MediaAccentService.accentContainer)
                                contentColor: DesignSystem.tahoe ? (checked ? (DesignSystem.tahoeSemantic ? "#ff375f" : DesignSystem.accentColor) : DesignSystem.textMuted) : (checked ? MediaAccentService.onAccent : MediaAccentService.onAccentContainer)

                                MediaSegmentShape {
                                    group: optionGroup
                                }
                            }

                            OptionButton {
                                id: volumeButton

                                readonly property string panelId: "volume"
                                readonly property bool muted: root.player.usePlayerVolume ? root.player.currentVolume === 0 : AudioService.sinkSilent
                                readonly property real volumeRatio: root.player.maxVolumePercent > 0 ? root.player.currentVolume * 100 / root.player.maxVolumePercent : 0

                                enabled: root.player.volumeAvailable
                                iconName: root.player.getVolumeIcon()
                                iconSize: DesignSystem.tahoe ? Theme.iconSize : Theme.iconSizeSmall
                                tooltipText: (root.player.usePlayerVolume ? I18n.tr("Media volume") : I18n.tr("Volume")) + ": " + Math.round(root.player.currentVolume * 100) + "%"
                                onClicked: root.player.togglePanel(panelId, volumeButton)

                                DRingGauge {
                                    visible: !DesignSystem.tahoe
                                    anchors.centerIn: parent
                                    width: parent.height - Theme.spacingXS * 2
                                    height: width
                                    value: !root.player.volumeAvailable || volumeButton.muted ? 0 : volumeButton.volumeRatio
                                    startAngle: 135
                                    spanAngle: 270
                                    strokeWidth: Theme.outlineWidthFocused + Theme.dividerWidth
                                    trackGap: Theme.spacingXXS
                                    ringColor: MediaAccentService.accent
                                    trackColor: MediaAccentService.accentTrack
                                    animated: root.player.live
                                }

                                MediaVolumeWheel {
                                    player: root.player
                                    button: volumeButton
                                }
                            }

                            OptionButton {
                                id: outputButton

                                readonly property string panelId: "devices"

                                iconName: AudioService.sinkIcon(AudioService.sink)
                                tooltipText: I18n.tr("Devices", "Media player output device picker") + ": " + AudioService.displayName(AudioService.sink)
                                onClicked: root.player.togglePanel(panelId, outputButton)
                            }
                        }
                    }
                }
            }
        }

        // Takes the controls' place, so opening it never moves the deck or the artwork.
        MediaPlaybackSheet {
            id: playbackSheet
            anchors.fill: parent
            player: root.player
            returnFocusItem: root.buttonForPanel(shownPanel)
        }
    }

    component OptionButton: DIconButton {
        width: optionGroup.segmentWidth
        height: optionGroup.height
        focusRingColor: MediaAccentService.focusRing
        variant: DesignSystem.tahoe ? "standard" : "tonal"
        iconFilled: checked
        containerColor: DesignSystem.tahoe ? (checked ? Theme.macGlassControlFillStrong : "transparent") : (checked ? MediaAccentService.accent : MediaAccentService.accentContainer)
        contentColor: DesignSystem.tahoe ? (checked ? (DesignSystem.tahoeSemantic ? "#ff375f" : DesignSystem.accentColor) : DesignSystem.textMuted) : (checked ? MediaAccentService.onAccent : MediaAccentService.onAccentContainer)

        MediaSegmentShape {
            group: optionGroup
        }
    }
}
