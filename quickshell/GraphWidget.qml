// The glass panel with the contribution grid. Plain QtQuick, so it can be previewed offscreen.
// The parent owns the position (x, y); this item owns its size.
//
//  - Left-drag anywhere: move.            - Right-click: contextMenuRequested().
//  - Right edge: width only. Changes how many weeks show; narrower drops the oldest weeks
//    (they slide out on the left). Square size stays the same.
//  - Bottom-right corner: scales width and height together (bigger or smaller squares).
// Squares are always square.
import QtQuick
import "palette.js" as Palette

Item {
    id: root

    // ---- data ----
    property var levels: []            // weeks x 7 levels (0-4), Sunday first
    property var counts: []            // weeks x 7 counts; -1 = day outside the range
    property string startDate: ""      // ISO date of the first column's Sunday
    property var levelColors: Palette.GITHUB_GREENS   // colours for levels 1-4

    // ---- theme ----
    property color tint: Qt.rgba(0.12, 0.12, 0.13, 0.3)
    property color textColor: "#e4e2e3"
    property color subTextColor: "#c4c7c5"
    // Tooltip: solid and inverted (light pill, dark text) so it reads over any wallpaper.
    property color tipColor: "#e4e2e3"
    property color tipTextColor: "#1b1b1c"
    property color emptyColor: Qt.rgba(1, 1, 1, 0.09)
    property string fontFamily: "Rubik"

    // ---- layout ----
    property int cell: 12              // square size in px
    property int weeks: 0              // newest weeks to show; 0 = all
    property bool locked: false
    property real boundsW: parent ? parent.width : 0
    property real boundsH: parent ? parent.height : 0

    // ---- state ----
    property bool resizing: false
    readonly property bool interacting: moveArea.dragging || resizing
    property int hoveredIndex: -1      // week * 7 + day
    readonly property bool hovered: moveArea.containsMouse || rightArea.containsMouse
                                    || cornerArea.containsMouse || interacting

    signal contextMenuRequested(real px, real py)   // in parent coordinates
    signal layoutCommitted()                        // after a move or resize ends

    // ---- metrics ----
    readonly property int pad: 18
    readonly property int gap: 3
    readonly property int radius: 20
    readonly property int baseCell: 12
    readonly property int minWeeks: 8
    readonly property int minCell: 6
    readonly property int maxCell: 48

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    readonly property int weeksTotal: levels.length > 0 ? levels.length : 53
    readonly property int cellSize: clamp(cell, minCell, maxCell)
    readonly property int shownWeeks: clamp(weeks > 0 ? weeks : weeksTotal,
                                            Math.min(minWeeks, weeksTotal), weeksTotal)
    readonly property int firstWeek: weeksTotal - shownWeeks

    function widthFor(n, c) { return n * (c + gap) - gap + 2 * pad }
    function heightFor(c) { return 7 * (c + gap) - gap + 2 * pad }
    readonly property int panelW: widthFor(shownWeeks, cellSize)
    readonly property int panelH: heightFor(cellSize)

    // Animated values: everything below follows these, so size changes glide.
    property real cellAnim: cellSize
    Behavior on cellAnim { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    width: panelW
    height: panelH
    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    property bool hidden: false        // fade out without unmapping (e.g. under fullscreen apps)
    opacity: levels.length > 0 && !hidden ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

    function keepInBounds() {
        if (boundsW <= 0 || boundsH <= 0) return
        x = clamp(x, 0, Math.max(0, boundsW - panelW))
        y = clamp(y, 0, Math.max(0, boundsH - panelH))
    }
    onPanelWChanged: keepInBounds()
    onPanelHChanged: keepInBounds()

    // Which cell is under (px, py) in this item's coordinates; -1 if none.
    function cellAt(px, py) {
        var p = root.mapToItem(grid, px, py)
        var col = Math.floor(p.x / (cellAnim + gap))
        var row = Math.floor(p.y / (cellAnim + gap))
        if (col < firstWeek || col >= levels.length || row < 0 || row > 6) return -1
        var c = (counts[col] || [])[row]
        return (c !== undefined && c < 0) ? -1 : col * 7 + row
    }

    function tooltipText(index) {
        if (index < 0) return ""
        var week = Math.floor(index / 7), day = index % 7
        var c = (counts[week] || [])[day]
        var countText = c === undefined ? "Level " + ((levels[week] || [])[day] || 0)
                      : c === 0 ? "No contributions"
                      : c === 1 ? "1 contribution" : c + " contributions"
        var dateText = ""
        var parts = startDate.split("-")
        if (parts.length === 3) {
            var d = new Date(+parts[0], +parts[1] - 1, +parts[2] + week * 7 + day)
            dateText = Qt.formatDate(d, "ddd, MMM d, yyyy")
        }
        return "<b>" + countText + "</b>" + (dateText ? "&nbsp;&nbsp;·&nbsp;&nbsp;" + dateText : "")
    }

    // ---------------------------------------------------------------- visuals

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        Behavior on color { ColorAnimation { duration: 300 } }
    }

    // A faint sheen on the upper half: reads as glass without needing a border.
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }

    // The grid is right-aligned inside a clipping viewport, so narrowing the panel
    // slides the oldest weeks out of view on the left.
    Item {
        id: viewport
        readonly property int slack: 3      // room for the hover scale-up at the edges
        x: root.pad - slack
        y: root.pad - slack
        width: root.width - 2 * root.pad + 2 * slack
        height: root.height - 2 * root.pad + 2 * slack
        clip: true

        Grid {
            id: grid
            anchors.right: parent.right
            anchors.rightMargin: viewport.slack
            y: viewport.slack
            rows: 7
            flow: Grid.TopToBottom
            spacing: root.gap

            Repeater {
                model: root.levels.length * 7

                Rectangle {
                    required property int index
                    readonly property int week: Math.floor(index / 7)
                    readonly property int day: index % 7
                    readonly property int level: (root.levels[week] || [])[day] || 0
                    readonly property var count: (root.counts[week] || [])[day]
                    readonly property bool isHovered: root.hoveredIndex === index

                    width: root.cellAnim
                    height: root.cellAnim
                    radius: Math.min(width, height) * 0.3
                    visible: count === undefined || count >= 0
                    color: level > 0 ? root.levelColors[level - 1]
                         : (isHovered ? Qt.rgba(1, 1, 1, 0.2) : root.emptyColor)
                    scale: isHovered ? 1.25 : 1
                    z: isHovered ? 1 : 0

                    Behavior on color { ColorAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                }
            }
        }
    }

    // ---------------------------------------------------------------- tooltip

    Rectangle {
        id: tip
        property int shownIndex: -1
        readonly property bool active: root.hoveredIndex >= 0 && !root.interacting
        readonly property int week: Math.floor(shownIndex / 7)
        readonly property int day: shownIndex % 7
        readonly property real cellCenterX: viewport.x + grid.x + week * (root.cellAnim + root.gap) + root.cellAnim / 2
        readonly property bool below: root.y < height + 12

        // Keep the last cell while fading out, so the text doesn't blank mid-fade.
        Connections {
            target: root
            function onHoveredIndexChanged() { if (root.hoveredIndex >= 0) tip.shownIndex = root.hoveredIndex }
        }

        width: tipText.implicitWidth + 28
        height: tipText.implicitHeight + 16
        radius: height / 2
        color: root.tipColor
        x: root.clamp(cellCenterX - width / 2, -root.x + 4, root.boundsW - root.x - width - 4)
        y: below ? root.height + 8 : -height - 8
        opacity: active ? 1 : 0
        scale: active ? 1 : 0.92
        visible: opacity > 0.01

        Behavior on x { enabled: tip.opacity > 0.5; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Text {
            id: tipText
            anchors.centerIn: parent
            text: root.tooltipText(tip.shownIndex)
            textFormat: Text.StyledText
            color: root.tipTextColor
            font.family: root.fontFamily
            font.pixelSize: 13
            font.weight: Font.Medium
        }
    }

    // ---------------------------------------------------------------- input

    MouseArea {
        id: moveArea
        property bool dragging: false
        property point grab

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: dragging ? Qt.ClosedHandCursor : (root.locked ? Qt.ArrowCursor : Qt.OpenHandCursor)

        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                var p = mapToItem(root.parent, mouse.x, mouse.y)
                root.contextMenuRequested(p.x, p.y)
                return
            }
            if (root.locked) return
            grab = Qt.point(mouse.x, mouse.y)
            dragging = true
            root.hoveredIndex = -1
        }
        onPositionChanged: (mouse) => {
            if (dragging) {
                // Parent coordinates don't move with us, so there is no feedback loop.
                var p = mapToItem(root.parent, mouse.x, mouse.y)
                root.x = root.clamp(p.x - grab.x, 0, Math.max(0, root.boundsW - root.panelW))
                root.y = root.clamp(p.y - grab.y, 0, Math.max(0, root.boundsH - root.panelH))
            } else {
                root.hoveredIndex = root.cellAt(mouse.x, mouse.y)
            }
        }
        onReleased: {
            if (dragging) {
                dragging = false
                root.layoutCommitted()
            }
        }
        onCanceled: dragging = false
        onExited: root.hoveredIndex = -1
    }

    // Resize grips: an invisible strip on the right edge and a corner square;
    // a small pill / arc fades in on hover.
    component Grip: MouseArea {
        property string mode: "weeks"   // "weeks": width only; "scale": both, squares grow/shrink
        property Item target
        property point start
        property int startCell
        property int startWeeks

        hoverEnabled: true
        enabled: target ? !target.locked : false
        onPressed: (mouse) => {
            start = mapToItem(null, mouse.x, mouse.y)
            startCell = target.cellSize
            startWeeks = target.shownWeeks
            target.resizing = true
            target.hoveredIndex = -1
        }
        onPositionChanged: (mouse) => {
            if (!pressed) return
            var p = mapToItem(null, mouse.x, mouse.y)
            var dx = p.x - start.x, dy = p.y - start.y
            var g = target.gap, pad = target.pad
            if (mode === "weeks") {
                var w = Math.min(target.widthFor(startWeeks, startCell) + dx, target.boundsW - target.x)
                var n = Math.floor((w - 2 * pad + g) / (startCell + g))
                target.weeks = target.clamp(n, Math.min(target.minWeeks, target.weeksTotal), target.weeksTotal)
            } else {
                // Project the drag onto the panel's diagonal so width and height scale together.
                var w0 = target.widthFor(startWeeks, startCell), h0 = target.heightFor(startCell)
                var t = (dx * w0 + dy * h0) / (w0 * w0 + h0 * h0)
                var c = Math.round((h0 * (1 + t) - 2 * pad + g) / 7) - g
                var fitW = Math.floor((target.boundsW - target.x - 2 * pad + g) / startWeeks) - g
                var fitH = Math.floor((target.boundsH - target.y - 2 * pad + g) / 7) - g
                target.cell = target.clamp(c, target.minCell, Math.min(target.maxCell, fitW, fitH))
            }
        }
        onReleased: { target.resizing = false; target.layoutCommitted() }
        onCanceled: target.resizing = false
    }

    Grip {
        id: rightArea
        target: root
        mode: "weeks"
        x: root.width - 8; y: root.radius
        width: 14; height: Math.max(0, root.height - 2 * root.radius)
        cursorShape: Qt.SizeHorCursor
    }
    Grip {
        id: cornerArea
        target: root
        mode: "scale"
        x: root.width - 20; y: root.height - 20
        width: 26; height: 26
        cursorShape: Qt.SizeFDiagCursor
    }

    component Pill: Rectangle {
        property bool active: false
        property bool show: false
        property bool locked: false
        radius: Math.min(width, height) / 2
        opacity: locked ? 0 : active ? 0.75 : show ? 0.22 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }

    Pill {
        width: 4; height: Math.min(28, root.height * 0.3)
        x: root.width - 7; anchors.verticalCenter: parent.verticalCenter
        color: root.textColor; locked: root.locked
        show: root.hovered
        active: rightArea.containsMouse || rightArea.pressed
    }
    // Corner: a short arc that follows the rounded corner.
    Canvas {
        id: cornerArc
        width: 2 * root.radius; height: 2 * root.radius
        x: root.width - width; y: root.height - height
        property real strength: root.locked ? 0 : (cornerArea.containsMouse || cornerArea.pressed) ? 0.75
                                : root.hovered ? 0.22 : 0
        opacity: strength
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = root.textColor
            ctx.lineWidth = 3
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.arc(root.radius, root.radius, root.radius - 6, Math.PI * 0.12, Math.PI * 0.38)
            ctx.stroke()
        }
        Connections {
            target: root
            function onTextColorChanged() { cornerArc.requestPaint() }
        }
    }
}
