pragma Singleton

import QtQuick

QtObject {
    id: root

    readonly property var variants: [
        { value: "veil",     label: "Veil", aim: 0.08, blurb: "Sharp wallpaper, clock and sign-in on a bottom scrim", backdrop: "veil", clear: true, bareWall: true, handoff: true, handoffFrom: "clock+music", flight: "arc", flyDelay: 260, flyIn: 950, flyOut: 760, shadeDelay: 640, handBack: 40, clearBack: 500 },
        { value: "window",   label: "Window", aim: 0.88, blurb: "Your wallpaper gathers into a Material cookie",        backdrop: "window", deskBlur: false, clear: true, handoff: true, handoffFrom: "clock+music", flight: "glide", flyDelay: 100, flyIn: 900, flyOut: 700, handBack: 0, clearBack: 440, deskFade: 700, deskBack: 0 },
        { value: "layers",   label: "Layers", aim: 0.78, blurb: "Wallpaper, windows and bar lift apart into a stack", backdrop: "flat", carry: true, deskBlur: false, deskFade: 300, deskBack: 500 },
        { value: "planet",   label: "Planet", aim: 0.92, blurb: "Your desktop curls into a planet lit by today's sun", backdrop: "planet", carry: true, deskBlur: false, deskFade: 300, deskBack: 500 },
        { value: "pins",     label: "Pin board", aim: 0.2, blurb: "Your wallpaper as a pin toy, near things stand taller", backdrop: "pins", carry: true, deskBlur: false, deskFade: 300, deskBack: 500 },
        { value: "words",    label: "Words", aim: 0.5, blurb: "The time in words, standing behind what's in your wallpaper", backdrop: "words", carry: true, deskBlur: false, clear: true, handoff: true, handoffFrom: "clock+music", flight: "sink", flyDelay: 60, flyIn: 900, flyOut: 700, deskBack: 120, handBack: 120, clearBack: 560 }
    ]

    readonly property string fallback: "veil"

    readonly property var _legacy: ({
        "aurora": "veil", "terminal": "veil", "marquee": "veil", "seijaku": "veil",
        "takeover": "layers", "quartet": "layers", "shelf": "layers",
        "deck": "veil", "ring": "window",
        "orbit": "veil", "darkroom": "veil", "tear": "veil", "gather": "layers", "playing": "layers",
        "snapshot": "layers", "folders": "layers", "charms": "veil", "bloom": "veil", "tessera": "veil",
        "yakou": "veil", "kaisatsu": "veil", "broadsheet": "veil",
        "centered": "veil", "sheet": "veil", "card": "veil", "split": "veil",
        "panel": "veil", "frosted": "veil", "minimal": "veil", "halo": "veil"
    })

    function normalize(value) {
        const legacy = root._legacy[value ?? ""]
        if (legacy !== undefined)
            return legacy
        for (let i = 0; i < root.variants.length; i++)
            if (root.variants[i].value === value)
                return value
        return root.fallback
    }

    function indexOf(value) {
        const v = root.normalize(value)
        for (let i = 0; i < root.variants.length; i++)
            if (root.variants[i].value === v)
                return i
        return 0
    }

    function entry(value) {
        return root.variants[root.indexOf(value)]
    }

    function backdropFor(value) {
        return root.entry(value).backdrop
    }
}
