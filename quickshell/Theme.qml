// Wallpaper colours for the "Automatic" colour mode and the panel tint.
// Uses the first source that exists, and follows it live when it is rewritten:
//   1. ~/.cache/github-graph/theme.json   written by the matugen template in extras/ (any setup)
//   2. ~/.local/state/quickshell/user/generated/material_colors.scss   (end-4 "ii" dots)
//   3. ~/.cache/wal/colors.json            pywal / wallust
// With none of them, `colors` stays empty and callers fall back to their defaults.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // Keys: primary, surface_container, on_surface, on_surface_variant,
    //       inverse_surface, inverse_on_surface, error
    readonly property var colors: matugen.c.primary ? matugen.c
                                : ii.c.primary ? ii.c
                                : wal.c.primary ? wal.c
                                : ({})

    readonly property string home: Quickshell.env("HOME")
    readonly property var hexRe: /^#[0-9a-fA-F]{6}$/

    function pick(obj, keys) {
        var out = {}
        for (var i = 0; i < keys.length; i++)
            if (typeof obj[keys[i]] === "string" && hexRe.test(obj[keys[i]])) out[keys[i]] = obj[keys[i]]
        return out
    }
    readonly property var keys: ["primary", "surface_container", "on_surface", "on_surface_variant",
                                 "inverse_surface", "inverse_on_surface", "error"]

    // Writers often truncate the file before writing it, so a read without a primary colour is
    // ignored and the previous colours are kept.
    component Source: FileView {
        property var c: ({})
        function parse(text) { return ({}) }
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            var t = {}
            try { t = parse(text()) } catch (e) {}
            if (t.primary && JSON.stringify(t) !== JSON.stringify(c)) c = t
        }
    }

    Source {
        id: matugen
        path: root.home + "/.cache/github-graph/theme.json"
        function parse(text) { return root.pick(JSON.parse(text), root.keys) }
    }

    Source {
        id: ii
        path: root.home + "/.local/state/quickshell/user/generated/material_colors.scss"
        // Lines look like "$surfaceContainer: #1E1F25;" -> surface_container
        function parse(text) {
            var t = {}, re = /^\$([A-Za-z_]+):\s*(#[0-9A-Fa-f]{6})\s*;/gm, m
            while ((m = re.exec(text)) !== null)
                t[m[1].replace(/([A-Z])/g, "_$1").toLowerCase()] = m[2]
            return root.pick(t, root.keys)
        }
    }

    Source {
        id: wal
        path: root.home + "/.cache/wal/colors.json"
        function parse(text) {
            var w = JSON.parse(text), sp = w.special || {}, c = w.colors || {}
            return root.pick({
                primary: c.color4,
                surface_container: sp.background,
                on_surface: sp.foreground,
                on_surface_variant: c.color7,
                inverse_surface: sp.foreground,
                inverse_on_surface: sp.background
            }, root.keys)
        }
    }
}
