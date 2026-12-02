// GitHub contribution graph desktop widget for Hyprland (Quickshell).
//   Run: qs -p <install dir>/quickshell      (run-widget.sh does this and keeps it running)
// Visuals live in GraphWidget.qml and ContextMenu.qml; this file owns the state:
//   data      ~/.cache/github-graph/data.json        (written by github_graph.py)
//   theme     see Theme.qml                          (wallpaper colours for Automatic)
//   settings  ~/.config/github-graph/widget.json      (position, size, colours, lock)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "palette.js" as Palette

PanelWindow {
    id: win

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "github-graph"

    // Stay on top of the Bottom layer. Some shells draw their wallpaper on the same layer
    // (Quickshell "ii" does), and when it is re-created or moved back there (after a wallpaper
    // switch, or after unlocking) it stacks above us and hides the widget. Not every such change
    // sends an event, so check the stacking order shortly after layer/workspace events and every
    // few seconds, and remap ourselves on top if something is above us.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (/^(openlayer|closelayer|workspace|focusedmon|monitoradded)/.test(event.name))
                stackCheckSoon.restart()
        }
    }
    Timer { id: stackCheckSoon; interval: 700; onTriggered: win.checkStacking() }
    Timer { interval: 4000; running: true; repeat: true; onTriggered: win.checkStacking() }

    // Fade out while a fullscreen window is on this monitor's active workspace (many shells hide
    // the wallpaper then, and the widget would float behind see-through apps). Only the content
    // fades; the surface stays mapped, so nothing reloads when the app closes.
    readonly property var hyprMonitor: Hyprland.monitorFor(win.screen) || Hyprland.focusedMonitor
    readonly property bool fullscreenActive: {
        var ws = hyprMonitor ? hyprMonitor.activeWorkspace : null
        if (!ws || !ws.toplevels) return false
        return ws.toplevels.values.some(t => t.wayland && t.wayland.fullscreen)
    }

    function checkStacking() {
        if (!stackQuery.running && !widget.interacting && !menu.open) stackQuery.running = true
    }
    Process {
        id: stackQuery
        command: ["hyprctl", "layers", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var monitors = JSON.parse(text)
                    for (var m in monitors) {
                        var bottom = (monitors[m].levels || {})["1"] || []
                        var i = bottom.findIndex(l => l.namespace === "github-graph")
                        if (i >= 0 && i < bottom.length - 1) {
                            win.visible = false
                            showTimer.restart()
                            return
                        }
                    }
                } catch (e) {}
            }
        }
    }
    Timer { id: showTimer; interval: 50; onTriggered: win.visible = true }
    // Keyboard only while the menu is open (for the hex field and Escape).
    WlrLayershell.keyboardFocus: menu.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Mouse input normally covers just the widget (plus a margin for the resize edges), so the
    // rest of the desktop stays clickable. While dragging, resizing or with the menu open the
    // whole surface takes input, so a drag that leaves the widget keeps working.
    mask: (widget.interacting || menu.open) ? null : widgetRegion
    property Region widgetRegion: Region { item: inputArea }
    Item {
        id: inputArea
        x: widget.x - 8
        y: widget.y - 8
        width: widget.width + 16
        height: widget.height + 16
    }

    readonly property string home: Quickshell.env("HOME")
    // github_graph.py sits next to this quickshell/ folder.
    readonly property string scriptPath: Quickshell.shellDir.replace(/^file:\/\//, "") + "/../github_graph.py"

    // ---- data & theme ----
    property var graph: ({})
    readonly property var theme: themeSource.colors
    Theme { id: themeSource }
    readonly property color surface: theme.surface_container || "#1f2020"
    // Note: no "on"-prefixed names here (e.g. onSurface): QML reads those as signal handlers.
    readonly property color textCol: theme.on_surface || "#e4e2e3"
    readonly property color subTextCol: theme.on_surface_variant || "#c4c7c5"
    readonly property string primary: theme.primary || "#58a6ff"
    readonly property color tipCol: theme.inverse_surface || "#e4e2e3"
    readonly property color tipTextCol: theme.inverse_on_surface || "#303031"

    function glass(c, alpha) { return Qt.rgba(c.r, c.g, c.b, alpha) }

    // ---- settings ----
    property string colorMode: "github"
    property string customColor: "#39d353"
    property bool locked: false
    property bool settingsLoaded: false
    property bool hasPosition: false

    function placeDefault() {
        if (hasPosition || !settingsLoaded || win.width <= 0 || widget.levels.length === 0) return
        widget.x = Math.round((win.width - widget.panelW) / 2)
        widget.y = Math.round(win.height - widget.panelH - 48)
        hasPosition = true
    }
    onWidthChanged: { placeDefault(); widget.keepInBounds() }
    onHeightChanged: { placeDefault(); widget.keepInBounds() }

    function resetLayout() {
        widget.cell = 12
        widget.weeks = 0
        glideX.to = Math.round((win.width - widget.panelW) / 2)
        glideY.to = Math.round(win.height - widget.panelH - 48)
        glide.restart()
    }
    ParallelAnimation {
        id: glide
        NumberAnimation { id: glideX; target: widget; property: "x"; duration: 320; easing.type: Easing.OutCubic }
        NumberAnimation { id: glideY; target: widget; property: "y"; duration: 320; easing.type: Easing.OutCubic }
        onFinished: win.saveSettings(false)
    }

    // Save shortly after the last change. The lock screen (LockGraph.qml) watches this file.
    function saveSettings(colorsChanged) {
        saveTimer.restart()
    }
    Timer {
        id: saveTimer
        interval: 300
        onTriggered: {
            settingsFile.setText(JSON.stringify({
                x: Math.round(widget.x),
                y: Math.round(widget.y),
                cell: widget.cellSize,
                weeks: widget.shownWeeks >= widget.weeksTotal ? 0 : widget.shownWeeks,
                colorMode: win.colorMode,
                customColor: win.customColor,
                locked: win.locked
            }, null, 2))
        }
    }

    function openMenu(px, py) {
        menu.anchorPoint = Qt.point(px + 4, py + 4)
        menu.open = true
    }

    // ---------------------------------------------------------------- UI

    GraphWidget {
        id: widget
        hidden: win.fullscreenActive
        levels: win.graph.levels || []
        counts: win.graph.counts || []
        startDate: win.graph.start || ""
        levelColors: Palette.levelColors(win.colorMode, win.customColor, win.primary)
        tint: win.glass(win.surface, 0.38)
        textColor: win.textCol
        tipColor: win.tipCol
        tipTextColor: win.tipTextCol
        subTextColor: win.subTextCol
        locked: win.locked
        boundsW: win.width
        boundsH: win.height
        onContextMenuRequested: (px, py) => win.openMenu(px, py)
        onLayoutCommitted: win.saveSettings(false)
    }

    // Click anywhere outside the menu to close it.
    MouseArea {
        anchors.fill: parent
        enabled: menu.open
        acceptedButtons: Qt.AllButtons
        onPressed: menu.open = false
    }

    ContextMenu {
        id: menu
        property point anchorPoint
        x: Math.max(8, Math.min(anchorPoint.x, win.width - width - 8))
        y: Math.max(8, Math.min(anchorPoint.y, win.height - height - 8))

        colorMode: win.colorMode
        customColor: win.customColor
        autoColor: win.primary
        locked: win.locked
        refreshing: refresher.running
        picking: picker.running
        username: win.graph.username || ""
        total: win.graph.total !== undefined ? win.graph.total : -1

        tint: win.glass(win.surface, 0.55)
        textColor: win.textCol
        subTextColor: win.subTextCol
        accent: win.primary
        errorColor: win.theme.error || "#ffb4ab"

        onColorModeSelected: (mode) => { win.colorMode = mode; win.saveSettings(true) }
        onCustomColorPicked: (hex) => { win.customColor = hex; win.colorMode = "custom"; win.saveSettings(true) }
        onPickFromScreen: picker.running = true
        onRefreshRequested: if (!refresher.running) refresher.running = true
        onResetRequested: { menu.open = false; win.resetLayout() }
        onLockToggled: { win.locked = !win.locked; win.saveSettings(false) }
        onCloseRequested: menu.open = false
    }

    // ---------------------------------------------------------------- files

    FileView {
        path: win.home + "/.cache/github-graph/data.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                win.graph = JSON.parse(text())
                Qt.callLater(win.placeDefault)
            } catch (e) {
                console.log("github-graph: bad data.json: " + e)
            }
        }
    }

    FileView {
        id: settingsFile
        path: win.home + "/.config/github-graph/widget.json"
        blockWrites: false
        atomicWrites: true
        onLoaded: {
            if (win.settingsLoaded) return   // only apply on startup
            try {
                var s = JSON.parse(text())
                if (s.cell) {
                    widget.cell = s.cell
                    widget.weeks = s.weeks || 0
                } else if (s.width && s.height) {
                    // Settings from the older free-resize version: keep roughly the same size.
                    widget.cell = Math.round((s.height - 2 * widget.pad + widget.gap) / 7) - widget.gap
                    widget.weeks = Math.floor((s.width - 2 * widget.pad + widget.gap) / (widget.cellSize + widget.gap))
                }
                if (s.colorMode === "github" || s.colorMode === "auto" || s.colorMode === "custom")
                    win.colorMode = s.colorMode
                if (Palette.normalizeHex(s.customColor)) win.customColor = Palette.normalizeHex(s.customColor)
                win.locked = !!s.locked
                if (s.x !== undefined && s.y !== undefined) {
                    widget.x = s.x
                    widget.y = s.y
                    win.hasPosition = true
                    Qt.callLater(widget.keepInBounds)
                }
            } catch (e) {
                console.log("github-graph: bad widget.json: " + e)
            }
            win.settingsLoaded = true
            Qt.callLater(win.placeDefault)
        }
        onLoadFailed: {
            win.settingsLoaded = true
            Qt.callLater(win.placeDefault)
        }
    }

    // ---------------------------------------------------------------- processes

    Process {
        id: refresher
        command: ["python3", win.scriptPath]
    }

    Process {
        id: picker
        command: ["hyprpicker", "--format=hex", "--lowercase-hex", "--no-fancy", "--quiet"]
        stdout: StdioCollector {
            id: pickerOut
            onStreamFinished: {
                var match = pickerOut.text.match(/#?[0-9a-fA-F]{6}/)
                var hex = match ? Palette.normalizeHex(match[0]) : ""
                if (hex) {
                    win.customColor = hex
                    win.colorMode = "custom"
                    win.saveSettings(true)
                }
            }
        }
    }
}
