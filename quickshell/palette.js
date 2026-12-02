.pragma library
// Cell colours for the contribution graph.
// Shared by the desktop widget (shell.qml) and the lock screen (LockGraph.qml).

var GITHUB_GREENS = ["#0e4429", "#006d32", "#26a641", "#39d353"];
var RAMP_BASE = [23, 23, 28];
var RAMP_STEPS = [0.32, 0.54, 0.77, 1.0];
var PRESETS = ["#39d353", "#58a6ff", "#bc8cff", "#ff7b72", "#ffa657", "#f2cc60", "#56d4dd", "#ff9bce"];

// "#abc", "abc", "#aabbcc" or "aabbcc" -> "#aabbcc"; anything else -> "".
function normalizeHex(value) {
    var s = String(value || "").trim().replace(/^#/, "");
    if (/^[0-9a-fA-F]{3}$/.test(s))
        s = s[0] + s[0] + s[1] + s[1] + s[2] + s[2];
    return /^[0-9a-fA-F]{6}$/.test(s) ? "#" + s.toLowerCase() : "";
}

function toRgb(hex) {
    var h = normalizeHex(hex).slice(1);
    return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)];
}

function toHex(rgb) {
    return "#" + rgb.map(function (c) {
        var s = Math.round(c).toString(16);
        return s.length < 2 ? "0" + s : s;
    }).join("");
}

// Four levels from dark to the full accent colour.
function ramp(accentHex) {
    var a = toRgb(accentHex);
    return RAMP_STEPS.map(function (t) {
        return toHex([0, 1, 2].map(function (i) { return RAMP_BASE[i] + (a[i] - RAMP_BASE[i]) * t; }));
    });
}

// Colours for levels 1-4. mode: "github" | "auto" | "custom".
function levelColors(mode, customHex, autoHex) {
    if (mode === "custom" && normalizeHex(customHex))
        return ramp(customHex);
    if (mode === "auto" && normalizeHex(autoHex))
        return ramp(autoHex);
    return GITHUB_GREENS.slice();
}
