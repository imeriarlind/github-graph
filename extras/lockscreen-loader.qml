// Paste this inside your Quickshell lock screen's surface item (the Item/MouseArea that
// fills the WlSessionLockSurface), next to your password field. It draws the full-year graph
// above the item you anchor it to. If github-graph is not installed the Loader stays empty
// and your lock screen works as normal.
//
// For end-4's "ii" dots that file is
//   ~/.config/quickshell/ii/modules/ii/lock/LockSurface.qml
// paste it before "// Left toolbar"; `mainIsland` is the password bar and `root` the surface.
// Other lock screens: change `mainIsland`/`root` to your own ids.

    Loader {
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: mainIsland.top
            bottomMargin: 16
        }
        source: "file://" + Quickshell.env("HOME") + "/.local/share/github-graph/quickshell/LockGraph.qml"
        onLoaded: item.maxWidth = Qt.binding(() => Math.min(root.width * 0.6, 1100))
    }
