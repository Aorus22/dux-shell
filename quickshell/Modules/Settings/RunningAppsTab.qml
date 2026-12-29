import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Settings.Widgets

Item {
    id: root

    SettingsPage {
        id: mainColumn

        SettingsDeferred {
            SettingsCard {
                width: parent.width
                iconName: "find_replace"
                title: I18n.tr("App ID substitutions")
                settingKey: "appIdSubstitutions"
                tags: ["app", "icon", "substitution", "replacement", "pattern", "window", "class", "regex"]

                headerActions: DActionButton {
                    iconName: "restart_alt"
                    tooltipText: I18n.tr("Reset to default")
                    visible: JSON.stringify(SettingsData.appIdSubstitutions) !== JSON.stringify(SettingsData.getDefaultAppIdSubstitutions())
                    iconColor: Theme.surfaceVariantText
                    onClicked: SettingsData.resetAppIdSubstitutions()
                }

                SettingsRow {
                    subtitle: I18n.tr("Map window class names to icon names for proper icon display")
                }

                Repeater {
                    model: SettingsData.appIdSubstitutions

                    delegate: SettingsRow {
                        id: substitutionRow
                        required property var modelData
                        required property int index

                        function save(pattern, replacement, type) {
                            SettingsData.updateAppIdSubstitution(index, pattern, replacement, type);
                        }

                        body: Row {
                            id: fields
                            readonly property real fieldWidth: (width - arrow.width - typePicker.width - removeButton.width - spacing * 4) / 2

                            width: parent.width
                            spacing: Theme.spacingS

                            DTextField {
                                id: patternField
                                width: fields.fieldWidth
                                anchors.verticalCenter: parent.verticalCenter
                                outlined: true
                                placeholderText: I18n.tr("Pattern", "noun, text field label for a match or filter pattern")
                                Accessible.name: placeholderText
                                text: substitutionRow.modelData.pattern
                                onEditingFinished: substitutionRow.save(text, replacementField.text, substitutionRow.modelData.type)
                            }

                            DIcon {
                                id: arrow
                                anchors.verticalCenter: parent.verticalCenter
                                name: "arrow_forward"
                                size: Theme.iconSizeMedium
                                color: SettingsMetrics.mutedTextColor
                                rotation: I18n.isRtl ? 180 : 0
                            }

                            DTextField {
                                id: replacementField
                                width: fields.fieldWidth
                                anchors.verticalCenter: parent.verticalCenter
                                outlined: true
                                placeholderText: I18n.tr("Replacement", "text field label, replacement for the matched app name pattern")
                                Accessible.name: placeholderText
                                text: substitutionRow.modelData.replacement
                                onEditingFinished: substitutionRow.save(patternField.text, text, substitutionRow.modelData.type)
                            }

                            DDropdown {
                                id: typePicker
                                anchors.verticalCenter: parent.verticalCenter
                                width: Theme.fontSizeMedium * 8
                                backgroundColor: SettingsMetrics.controlSurface
                                Accessible.name: I18n.tr("Type")
                                options: ["exact", "contains", "regex"]
                                currentValue: substitutionRow.modelData.type
                                onValueChanged: value => substitutionRow.save(substitutionRow.modelData.pattern, substitutionRow.modelData.replacement, value)
                            }

                            DActionButton {
                                id: removeButton
                                anchors.verticalCenter: parent.verticalCenter
                                iconName: "delete"
                                iconColor: Theme.error
                                Accessible.name: I18n.tr("Remove")
                                onClicked: SettingsData.removeAppIdSubstitution(substitutionRow.index)
                            }
                        }
                    }
                }
            }
        }

        SettingsFabBar {
            DFab {
                text: I18n.tr("Add substitution", "running apps settings button, adds an app name or icon substitution")
                iconName: "add"
                onClicked: SettingsData.addAppIdSubstitution("", "", "exact")
            }
        }
    }
}
