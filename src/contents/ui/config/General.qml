import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import QtQuick.Dialogs as QtDialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.mpris as Mpris


KCM.SimpleKCM {
    id: generalConfigPage

    property alias cfg_choosePlayerAutomatically: choosePlayerAutomatically.checked
    property var cfg_preferredPlayerIdentity
    property alias cfg_useCustomFont: customFontCheckbox.checked
    property alias cfg_customFont: fontDialog.fontChosen
    property alias cfg_volumeStep: volumeStepSpinbox.value
    property alias cfg_noMediaText: noMediaText.text
    property alias cfg_showWhenNoMedia: showWhenNoMedia.checked

    property var preferredIdentities: {
        return cfg_preferredPlayerIdentity ? cfg_preferredPlayerIdentity.split(',').filter(x => x) : []
    }

    function shellQuote(str) {
        return "'" + str.replace(/'/g, "'\\''") + "'"
    }

    function urlToPath(url) {
        return decodeURIComponent(url.toString().replace(/^file:\/\//, ""))
    }

    function isFont(value) {
        return value !== null && typeof value === "object" && "family" in value
    }

    function showMessage(type, text) {
        transferMessage.type = type
        transferMessage.text = text
        transferMessage.visible = true
    }

    // the configuration also exposes read-only "<key>Default" entries, skip those
    function settingKeys() {
        const keys = Plasmoid.configuration.keys()
        return keys.filter(key => !(key.endsWith("Default") && keys.includes(key.slice(0, -"Default".length))))
    }

    function exportConfig(path) {
        const settings = {}
        settingKeys().forEach(key => {
            // prefer the values shown on this page so unapplied changes are exported too
            const value = ("cfg_" + key) in generalConfigPage ? generalConfigPage["cfg_" + key] : Plasmoid.configuration[key]
            settings[key] = isFont(value) ? {
                family: value.family,
                styleName: value.styleName,
                pointSize: value.pointSize,
                weight: value.weight,
                italic: value.italic,
                underline: value.underline,
                strikeout: value.strikeout,
            } : value
        })
        const json = JSON.stringify({ plugin: Plasmoid.pluginName, config: settings }, null, 4)
        fileIO.run("printf '%s\\n' " + shellQuote(json) + " > " + shellQuote(path), i18n("Could not write %1", path), () => {
            showMessage(Kirigami.MessageType.Positive, i18n("Configuration exported to %1", path))
        })
    }

    function importConfig(path) {
        fileIO.run("cat -- " + shellQuote(path), i18n("Could not read %1", path), stdout => {
            let settings
            try {
                settings = JSON.parse(stdout).config
            } catch (e) {}
            if (!settings || typeof settings !== "object") {
                showMessage(Kirigami.MessageType.Error, i18n("%1 is not a valid PlasMusic Toolbar configuration file.", path))
                return
            }
            const config = Plasmoid.configuration
            settingKeys().forEach(key => {
                let value = settings[key]
                if (isFont(config[key]) && isFont(value)) {
                    value = Qt.font(value)
                } else if (value === undefined || typeof value !== typeof config[key]) {
                    // unknown or mismatching entries are left untouched
                    return
                }
                config[key] = value
                // keep this page in sync, otherwise applying it would revert the imported values
                if (("cfg_" + key) in generalConfigPage) {
                    generalConfigPage["cfg_" + key] = value
                }
            })
            config.writeConfig()
            showMessage(Kirigami.MessageType.Positive, i18n("Configuration imported from %1", path))
        })
    }

    header: Kirigami.InlineMessage {
        id: transferMessage
        visible: false
        showCloseButton: true
    }

    Kirigami.FormLayout {
        id: form

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Playback source")
        }

        ButtonGroup {
            id: playerSourceRadio
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Player:")
            RadioButton {
                id: choosePlayerAutomatically
                text: i18n("Choose automatically")
                ButtonGroup.group: playerSourceRadio
            }
            Kirigami.ContextualHelpButton {
                toolTipText: i18n(
                    "The player will be chosen automatically based on the currently playing song. If two or more players are playing at the same time, the widget will choose the one that started playing first."
                )
            }
        }

        RowLayout {
            RadioButton {
                id: selectPreferredPlayer
                text: i18n("Always:")
                checked: !choosePlayerAutomatically.checked
                ButtonGroup.group: playerSourceRadio
            }

            ComboBox {
                enabled: selectPreferredPlayer.checked
                id: playerComboBox
                model: sources

                displayText: {
                    const selectedPlayersCount = preferredIdentities.length
                    if (selectedPlayersCount === 0) {
                        return i18n("None selected")
                    }
                    if (selectedPlayersCount === 1) {
                        return preferredIdentities[0]
                    }
                    return i18n("%1 players selected", selectedPlayersCount)
                }

                delegate: CheckDelegate {
                    id: playerCheckBox
                    width: parent.width
                    text: model.text
                    checked: preferredIdentities.includes(model.text)

                    onToggled: {
                        let identities = [...preferredIdentities]
                        if (checked) {
                            if (!identities.includes(model.text)) {
                                identities.push(model.text)
                            }
                        } else {
                            const index = identities.indexOf(model.text)
                            if (index !== -1) {
                                identities.splice(index, 1)
                            }
                        }
                        cfg_preferredPlayerIdentity = identities.join(',')
                    }
                }
            }

            Button {
                enabled: selectPreferredPlayer.checked
                icon.name: 'refreshstructure'
                onClicked: {
                    sources.reload(preferredIdentities)
                }
            }

            Kirigami.ContextualHelpButton {
                toolTipText: i18n(
                    "Always display information from the selected player, if it's not running the widget will be hidden. In the dropdown you can choose between all the players that are currently running, if you can't find the one you want, open the player application and reload the list with reload button."
                )
            }
        }


        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Font customization")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Custom font:")

            CheckBox {
                id: customFontCheckbox
            }

            Button {
                text: i18n("Choose…")
                icon.name: "settings-configure"
                enabled: customFontCheckbox.checked
                onClicked: {
                    fontDialog.open()
                }
            }
        }

        Label {
            visible: customFontCheckbox.checked && fontDialog.fontChosen.family && fontDialog.fontChosen.pointSize
            text: i18n("%1pt %2", fontDialog.fontChosen.pointSize, fontDialog.fontChosen.family)
            textFormat: Text.PlainText
            font: fontDialog.fontChosen
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("No media found behavior")
        }

        CheckBox {
            id:showWhenNoMedia
            Kirigami.FormData.label: i18n("Show widget when no media found")
        }

        TextField {
            id: noMediaText
            Kirigami.FormData.label: i18n("Text displayed when no media found:")
            enabled: showWhenNoMedia.checked
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Controls behaviour")
        }

        SpinBox {
            id: volumeStepSpinbox
            Kirigami.FormData.label: i18n("Volume step:")
            from: 1
            to: 100
            textFromValue: function(text) { return text + "%"; }
            valueFromText: function(value) { return parseInt(value); }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Configuration")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Settings file:")

            Button {
                icon.name: "document-export"
                text: i18n("Export…")
                onClicked: exportDialog.open()
                ToolTip.visible: hovered
                ToolTip.text: i18n("Save all settings of this widget to a file")
            }

            Button {
                icon.name: "document-import"
                text: i18n("Import…")
                onClicked: importDialog.open()
                ToolTip.visible: hovered
                ToolTip.text: i18n("Load settings from a file and apply them immediately")
            }
        }
    }

    Plasma5Support.DataSource {
        id: fileIO
        engine: "executable"
        connectedSources: []

        property var pending: ({})

        function run(cmd, errorText, callback) {
            pending[cmd] = { errorText, callback }
            connectSource(cmd)
        }

        onNewData: (sourceName, data) => {
            const job = pending[sourceName]
            delete pending[sourceName]
            disconnectSource(sourceName)
            if (data["exit code"] !== 0) {
                showMessage(Kirigami.MessageType.Error, job.errorText)
            } else {
                job.callback(data.stdout)
            }
        }
    }

    QtDialogs.FileDialog {
        id: exportDialog
        title: i18n("Export Configuration")
        fileMode: QtDialogs.FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: [i18n("JSON files (*.json)"), i18n("All files (*)")]
        onAccepted: exportConfig(urlToPath(selectedFile))
    }

    QtDialogs.FileDialog {
        id: importDialog
        title: i18n("Import Configuration")
        fileMode: QtDialogs.FileDialog.OpenFile
        nameFilters: [i18n("JSON files (*.json)"), i18n("All files (*)")]
        onAccepted: importConfig(urlToPath(selectedFile))
    }

    QtDialogs.FontDialog {
        id: fontDialog
        title: i18n("Choose a Font")
        modality: Qt.WindowModal
        parentWindow: generalConfigPage.Window.window
        property font fontChosen: Qt.font()
        onAccepted: {
            fontChosen = selectedFont
        }
    }

    ListModel {
        property var mpris2Model: Mpris.Mpris2Model {}

        id: sources
        function reload(predefinedSources) {
            sources.clear()
            for (let i = 0; i < predefinedSources.length; i++) {
                sources.append({ "text": predefinedSources[i] })
            }

            const CONTAINER_ROLE = Qt.UserRole + 1
            for (var i = 1; i < mpris2Model.rowCount(); i++) {
                const player = mpris2Model.data(mpris2Model.index(i, 0), CONTAINER_ROLE)
                if (!predefinedSources.includes(player.identity)) {
                    sources.append({ "text": player.identity })
                }
            }
        }
        Component.onCompleted: reload(preferredIdentities)
    }
}
