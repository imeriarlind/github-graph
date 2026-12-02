// GitHub contribution graph for the Quickshell lock screen.
// Loaded by a Loader in ~/.config/quickshell/ii/modules/ii/lock/LockSurface.qml.
// Read-only: shows the whole year, no moving, resizing or menu. Hovering a square still shows
// its tooltip. Colours follow the desktop widget's settings (GitHub / Automatic / Custom).
import QtQuick
import Quickshell
import Quickshell.Io
import "palette.js" as Palette

Item {
    id: root

    property real maxWidth: 1000                 // set by the lock screen
    readonly property int tipSpace: 56           // room above the panel for the hover tooltip

    readonly property string home: Quickshell.env("HOME")
    property var graph: ({})
    readonly property var theme: themeSource.colors
    Theme { id: themeSource }
    property string colorMode: "github"
    property string customColor: "#39d353"

    readonly property color surface: theme.surface_container || "#1f2020"
    readonly property string primary: theme.primary || "#58a6ff"

    implicitWidth: panel.panelW
    implicitHeight: panel.panelH + tipSpace

    GraphWidget {
        id: panel
        y: root.tipSpace
        levels: root.graph.levels || []
        counts: root.graph.counts || []
        startDate: root.graph.start || ""
        levelColors: Palette.levelColors(root.colorMode, root.customColor, root.primary)
        // No compositor blur on the lock screen, so a near-solid panel (like the lock's
        // password bar) instead of the desktop widget's glass.
        tint: Qt.rgba(root.surface.r, root.surface.g, root.surface.b, 0.85)
        emptyColor: Qt.rgba(1, 1, 1, 0.07)
        textColor: root.theme.on_surface || "#e4e2e3"
        subTextColor: root.theme.on_surface_variant || "#c4c7c5"
        tipColor: root.theme.inverse_surface || "#e4e2e3"
        tipTextColor: root.theme.inverse_on_surface || "#303031"
        locked: true
        weeks: 0
        // Square size that fits the whole year into maxWidth.
        cell: Math.floor((root.maxWidth - 2 * pad + gap) / weeksTotal) - gap
        boundsW: panelW
        boundsH: panelH + root.tipSpace
    }

    FileView {
        path: root.home + "/.cache/github-graph/data.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.graph = JSON.parse(text()) } catch (e) {} }
    }

    FileView {
        path: root.home + "/.config/github-graph/widget.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var s = JSON.parse(text())
                if (s.colorMode === "github" || s.colorMode === "auto" || s.colorMode === "custom")
                    root.colorMode = s.colorMode
                if (Palette.normalizeHex(s.customColor)) root.customColor = Palette.normalizeHex(s.customColor)
            } catch (e) {}
        }
    }
}
