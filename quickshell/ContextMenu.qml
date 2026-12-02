// Right-click menu: colour mode (GitHub / Automatic / Custom with hex input, presets and
// screen picker), refresh, reset layout and lock. Plain QtQuick; it only emits signals.
import QtQuick
import "palette.js" as Palette

FocusScope {
    id: menu

    property bool open: false

    // ---- state shown ----
    property string colorMode: "github"
    property string customColor: "#39d353"
    property string autoColor: "#58a6ff"
    property bool locked: false
    property bool refreshing: false
    property bool picking: false
    property string username: ""
    property int total: -1

    // ---- theme ----
    property color tint: Qt.rgba(0.12, 0.12, 0.13, 0.6)
    property color textColor: "#e4e2e3"
    property color subTextColor: "#c4c7c5"
    property color accent: "#58a6ff"
    property color errorColor: "#ffb4ab"
    property string fontFamily: "Rubik"
    readonly property string iconFont: "Material Symbols Rounded"
    // Without the icon font, fall back to plain symbols so the menu never shows icon names.
    readonly property bool hasIconFont: Qt.fontFamilies().indexOf(iconFont) >= 0
    readonly property var iconFallback: ({ check: "✓", colorize: "✎", refresh: "↻",
                                           fit_screen: "⤢", lock: "🔒︎", lock_open: "🔓︎" })
    function glyph(name) { return hasIconFont ? name : (iconFallback[name] || "•") }

    signal colorModeSelected(string mode)
    signal customColorPicked(string hex)
    signal pickFromScreen()
    signal refreshRequested()
    signal resetRequested()
    signal lockToggled()
    signal closeRequested()

    width: 280
    height: content.implicitHeight + 16
    visible: opacity > 0.01
    enabled: open
    opacity: open ? 1 : 0
    scale: open ? 1 : 0.94
    transformOrigin: Item.TopLeft
    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

    Keys.onEscapePressed: menu.closeRequested()

    onOpenChanged: {
        if (open) {
            hexInput.text = customColor.replace("#", "")
            forceActiveFocus()
        }
    }
    onCustomColorChanged: if (!hexInput.activeFocus) hexInput.text = customColor.replace("#", "")

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: menu.tint
    }
    Rectangle {
        anchors.fill: parent
        radius: 18
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.06) }
            GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }

    // Swallow clicks on the menu's background so they don't fall through.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: menu.forceActiveFocus()
    }

    Column {
        id: content
        x: 8
        y: 8
        width: parent.width - 16
        spacing: 2

        // ---- header ----
        Item {
            width: parent.width
            height: 50
            Column {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    text: menu.username || "GitHub"
                    color: menu.textColor
                    font.family: menu.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }
                Text {
                    text: menu.total >= 0
                          ? Number(menu.total).toLocaleString(Qt.locale(), "f", 0) + " contributions in the last year"
                          : "Loading contributions…"
                    color: menu.subTextColor
                    font.family: menu.fontFamily
                    font.pixelSize: 12
                }
            }
        }

        SectionLabel { ctx: menu; text: "Colour" }

        OptionRow {
            ctx: menu; mode: "github"
            title: "GitHub green"; subtitle: "The classic look"
            swatches: Palette.GITHUB_GREENS
        }
        OptionRow {
            ctx: menu; mode: "auto"
            title: "Automatic"; subtitle: "Follows your wallpaper"
            swatches: Palette.ramp(menu.autoColor)
        }
        OptionRow {
            ctx: menu; mode: "custom"
            title: "Custom"; subtitle: "Any colour you like"
            swatches: Palette.ramp(menu.customColor)
        }

        // ---- custom colour editor (slides open in custom mode) ----
        Item {
            id: editor
            readonly property bool shown: menu.colorMode === "custom"
            width: parent.width
            height: shown ? editorContent.implicitHeight + 14 : 0
            clip: true
            opacity: shown ? 1 : 0
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Column {
                id: editorContent
                x: 12
                y: 6
                width: parent.width - 24
                spacing: 10

                Row {
                    spacing: 8

                    // Hex field
                    Rectangle {
                        id: field
                        readonly property bool invalid: hexInput.text.length > 0 && !Palette.normalizeHex(hexInput.text)
                        width: editorContent.width - 2 * (34 + 8)
                        height: 34
                        radius: 11
                        color: invalid ? Qt.rgba(menu.errorColor.r, menu.errorColor.g, menu.errorColor.b, 0.18)
                                       : Qt.rgba(1, 1, 1, hexInput.activeFocus ? 0.13 : 0.07)
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            id: hash
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "#"
                            color: menu.subTextColor
                            font.family: menu.fontFamily
                            font.pixelSize: 14
                        }
                        TextInput {
                            id: hexInput
                            anchors.left: hash.right
                            anchors.leftMargin: 4
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: menu.textColor
                            selectionColor: menu.accent
                            selectedTextColor: "#000000"
                            font.family: menu.fontFamily
                            font.pixelSize: 14
                            font.capitalization: Font.AllLowercase
                            maximumLength: 6
                            selectByMouse: true
                            validator: RegularExpressionValidator { regularExpression: /[0-9a-fA-F]{0,6}/ }
                            onTextEdited: {
                                var hex = Palette.normalizeHex(text)
                                if (hex && text.length === 6) menu.customColorPicked(hex)
                            }
                            onAccepted: {
                                var hex = Palette.normalizeHex(text)
                                if (hex) menu.customColorPicked(hex)
                            }
                            Keys.onEscapePressed: menu.closeRequested()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: hexInput.text.length === 0
                                text: "rrggbb"
                                color: menu.subTextColor
                                opacity: 0.5
                                font: hexInput.font
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.IBeamCursor
                            onPressed: (mouse) => {
                                hexInput.forceActiveFocus()
                                mouse.accepted = false
                            }
                        }
                    }

                    // Preview swatch
                    Rectangle {
                        width: 34
                        height: 34
                        radius: 11
                        color: Palette.normalizeHex(hexInput.text) || menu.customColor
                        Behavior on color { ColorAnimation { duration: 160 } }
                    }

                    // Pick from screen (hyprpicker)
                    IconButton {
                        ctx: menu
                        icon: "colorize"
                        busy: menu.picking
                        onClicked: menu.pickFromScreen()
                    }
                }

                // Presets
                Row {
                    id: presets
                    readonly property int dot: 22
                    spacing: (editorContent.width - Palette.PRESETS.length * dot) / (Palette.PRESETS.length - 1)

                    Repeater {
                        model: Palette.PRESETS

                        Rectangle {
                            id: preset
                            required property string modelData
                            readonly property bool selected: menu.customColor === modelData
                            width: presets.dot
                            height: presets.dot
                            radius: presets.dot / 2
                            color: modelData
                            scale: presetArea.pressed ? 0.9 : presetArea.containsMouse ? 1.15 : 1
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                            Rectangle {
                                anchors.centerIn: parent
                                width: preset.selected ? 8 : 0
                                height: width
                                radius: width / 2
                                color: "#ffffff"
                                opacity: 0.95
                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            }
                            MouseArea {
                                id: presetArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hexInput.text = preset.modelData.replace("#", "")
                                    menu.customColorPicked(preset.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        SectionLabel { ctx: menu; text: "Widget" }

        ActionRow {
            ctx: menu
            icon: "refresh"
            title: menu.refreshing ? "Refreshing…" : "Refresh now"
            spinning: menu.refreshing
            onClicked: menu.refreshRequested()
        }
        ActionRow {
            ctx: menu
            icon: "fit_screen"
            title: "Reset size and position"
            onClicked: menu.resetRequested()
        }
        ActionRow {
            ctx: menu
            icon: menu.locked ? "lock" : "lock_open"
            title: menu.locked ? "Unlock layout" : "Lock layout"
            subtitle: menu.locked ? "Moving and resizing are off" : ""
            onClicked: menu.lockToggled()
        }
    }

    // ---------------------------------------------------------------- building blocks
    // Inline components can't see this file's ids, so each takes the menu as `ctx`.

    component SectionLabel: Text {
        property Item ctx
        leftPadding: 12
        topPadding: 10
        bottomPadding: 4
        color: ctx ? ctx.subTextColor : "white"
        opacity: 0.75
        font.family: ctx ? ctx.fontFamily : ""
        font.pixelSize: 11
        font.weight: Font.Medium
        font.letterSpacing: 0.8
        font.capitalization: Font.AllUppercase
    }

    component OptionRow: Rectangle {
        id: row
        property Item ctx
        property string mode
        property string title
        property string subtitle
        property var swatches: []
        readonly property bool selected: ctx ? ctx.colorMode === mode : false

        width: parent ? parent.width : 0
        height: 52
        radius: 13
        color: Qt.rgba(1, 1, 1, area.pressed ? 0.13 : area.containsMouse ? 0.08 : selected ? 0.05 : 0)
        Behavior on color { ColorAnimation { duration: 130 } }

        // Mini 2x2 graph preview
        Grid {
            id: swatchGrid
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            columns: 2
            spacing: 3
            Repeater {
                model: row.swatches
                Rectangle {
                    required property string modelData
                    width: 11
                    height: 11
                    radius: 3.5
                    color: modelData
                    Behavior on color { ColorAnimation { duration: 260 } }
                }
            }
        }
        Column {
            anchors.left: swatchGrid.right
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                text: row.title
                color: row.ctx ? row.ctx.textColor : "white"
                font.family: row.ctx ? row.ctx.fontFamily : ""
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Text {
                text: row.subtitle
                color: row.ctx ? row.ctx.subTextColor : "white"
                font.family: row.ctx ? row.ctx.fontFamily : ""
                font.pixelSize: 11
            }
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: row.ctx ? row.ctx.glyph("check") : ""
            color: row.ctx ? row.ctx.accent : "white"
            font.family: row.ctx && row.ctx.hasIconFont ? row.ctx.iconFont : ""
            font.pixelSize: 20
            opacity: row.selected ? 1 : 0
            scale: row.selected ? 1 : 0.5
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (row.ctx) row.ctx.colorModeSelected(row.mode)
        }
    }

    component ActionRow: Rectangle {
        id: arow
        property Item ctx
        property string icon
        property string title
        property string subtitle: ""
        property bool spinning: false
        signal clicked()

        width: parent ? parent.width : 0
        height: subtitle ? 48 : 40
        radius: 12
        color: Qt.rgba(1, 1, 1, aarea.pressed ? 0.13 : aarea.containsMouse ? 0.08 : 0)
        Behavior on color { ColorAnimation { duration: 130 } }
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Text {
            id: glyph
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            text: arow.ctx ? arow.ctx.glyph(arow.icon) : ""
            color: arow.ctx ? arow.ctx.textColor : "white"
            font.family: arow.ctx && arow.ctx.hasIconFont ? arow.ctx.iconFont : ""
            font.pixelSize: 19
            RotationAnimator on rotation {
                running: arow.spinning
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
            }
        }
        onSpinningChanged: if (!spinning) glyph.rotation = 0

        Column {
            x: 46
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                text: arow.title
                color: arow.ctx ? arow.ctx.textColor : "white"
                font.family: arow.ctx ? arow.ctx.fontFamily : ""
                font.pixelSize: 13
            }
            Text {
                visible: arow.subtitle.length > 0
                text: arow.subtitle
                color: arow.ctx ? arow.ctx.subTextColor : "white"
                font.family: arow.ctx ? arow.ctx.fontFamily : ""
                font.pixelSize: 11
            }
        }
        MouseArea {
            id: aarea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: arow.clicked()
        }
    }

    component IconButton: Rectangle {
        id: btn
        property Item ctx
        property string icon
        property bool busy: false
        signal clicked()

        width: 34
        height: 34
        radius: 11
        color: Qt.rgba(1, 1, 1, barea.pressed ? 0.16 : barea.containsMouse ? 0.12 : 0.07)
        Behavior on color { ColorAnimation { duration: 130 } }

        Text {
            anchors.centerIn: parent
            text: btn.ctx ? btn.ctx.glyph(btn.icon) : ""
            color: btn.ctx ? btn.ctx.textColor : "white"
            font.family: btn.ctx && btn.ctx.hasIconFont ? btn.ctx.iconFont : ""
            font.pixelSize: 18
            opacity: btn.busy ? 0.4 : 1
        }
        MouseArea {
            id: barea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: !btn.busy
            onClicked: btn.clicked()
        }
    }
}
