import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import Qt.labs.platform as Platform
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root

    property string job: "install"
    property string phase: root.installing ? "start" : "review"
    property int at: 0
    property bool editing: false
    property bool small: false
    property bool details: false
    property bool listing: false
    property bool browsing: false
    property bool chosen: false
    property string own: ""
    property var ownTints: ({})
    property string startError: ""
    property string error: ""
    property real shown: 0
    property int secsLeft: setup.planSecs
    property double began: 0
    property int tookSecs: 0
    property string stage: ""
    property double stageSince: 0
    property bool pulled: false
    property bool settled: false
    property bool closing: false
    property string heldPassword: ""

    readonly property bool installing: root.job === "install"
    readonly property bool updating: root.job === "update"
    readonly property bool changing: root.job === "setup"
    readonly property bool wantsKeyboard: ((root.phase === "start" || root.phase === "plan") && !root.browsing) || password.open
    readonly property bool busy: root.phase === "work" || root.phase === "starting"
    readonly property bool dirty: setup.lookChanged || setup.placeChanged || setup.runGroups.length > 0
    readonly property Item hit: backdrop.covering ? root : card
    readonly property bool working: root.phase !== "start"
    readonly property bool trouble: runner.waitingForAnswer || root.phase === "failed"
    readonly property var questions: ["picture", "shade"].concat(setup.asksPlace ? ["place"] : [], setup.asksKeys ? ["keys"] : [], setup.asksLogin ? ["login"] : [])
    readonly property bool answered: (!root.installing && !root.editing) || root.at >= root.questions.length
    readonly property string page: root.trouble ? "trouble" : root.details ? "details" : root.listing ? "list" : root.updating ? "news" : !root.installing && !(setup.probed && setup.lookReady) ? "" : root.answered ? "recap" : root.questions[root.at]
    readonly property int unanswered: Math.max(0, root.questions.length - root.at)

    readonly property string assets: setup.shellDir + "/assets/wallpapers"
    readonly property var starters: [
        { name: "Clouds", path: root.assets + "/nebula-default.jpg" },
        { name: "Train", path: root.assets + "/nebula-train.jpg" }
    ]
    readonly property string picture: setup.wallpaper !== "" ? setup.wallpaper : root.starters[0].path
    readonly property var starterNow: root.starters.find(s => setup.fileName(s.path) === setup.fileName(root.picture)) ?? null
    readonly property var tailSteps: root.updating ? ["restart"] : root.changing ? ["look"] : []
    readonly property var allSteps: (root.updating && !setup.unfinished ? ["pull"] : []).concat(setup.runGroups, root.tailSteps)
    readonly property int allSecs: root.allSteps.reduce((a, g) => a + (setup.groupSecs[g] ?? 10), 0)
    readonly property var starterTints: {
        try {
            return JSON.parse(tintFile.text())
        } catch (e) {
            return {}
        }
    }
    readonly property var tints: root.picture.startsWith(root.assets + "/") ? root.starterTints[setup.fileName(root.picture)] ?? null
                                                                             : root.ownTints[root.picture] ?? null

    readonly property var numbers: ["no", "one", "two", "three", "four", "five"]
    readonly property var steps: ({
        backup: "Backing up your config", sysupdate: "Updating your system", base: "Checking the basics", packages: "Checking packages",
        fonts: "Getting fonts", python: "Setting up Python", plugins: "Building the plugins", system: "Adding the nebula command",
        hypr: "Adding Nebula to Hyprland", terminal: "Setting up your terminal", login: "Setting up the login screen",
        keys: "Adding the shortcuts", pull: "Getting the new version", restart: "Restarting Nebula", look: "Setting your wallpaper and colours"
    })
    readonly property string step: {
        const g = root.stage !== "" ? root.stage : runner.current
        if (g === "packages" && runner.pkgTotal > 0) {
            if (runner.pkgPlaced > 0)
                return "Installing packages, " + runner.pkgPlaced + " of " + runner.pkgTotal
            return "Getting packages, " + runner.pkgGot + " of " + runner.pkgTotal
        }
        return root.steps[g] ?? "Getting started"
    }
    readonly property string title: root.startError !== "" && !root.installing ? (root.updating ? "Update stopped" : "Setup stopped")
        : root.startError !== "" ? "Nebula didn't start"
        : runner.waitingForAnswer ? "One step failed"
        : root.phase === "failed" ? (root.updating ? "Update stopped" : "Setup stopped")
        : root.phase === "plan" ? "What it installs"
        : root.phase === "review" ? (root.updating ? "Update Nebula" : "Nebula setup")
        : root.phase === "ready" && !root.installing ? (root.updating ? "Nebula is up to date" : "All set")
        : root.phase === "work" && root.changing ? "Applying"
        : root.phase === "ready" ? "Nebula is ready"
        : root.phase === "starting" || root.phase === "leaving" ? "Starting Nebula"
        : runner.asking ? (root.answered || root.editing ? "Ready to finish" : "Almost ready")
        : runner.replied ? "Finishing up"
        : root.timeLeft(root.secsLeft)
    readonly property string subtitle: root.startError !== "" ? (root.updating ? "Your settings are safe" : root.changing ? "The rest stays as it was" : "Everything is installed")
        : runner.waitingForAnswer ? (runner.current === "packages" ? "Installing packages" : root.steps[runner.current] ?? "")
        : root.phase === "failed" ? (root.installing ? "What is already installed stays" : "What is already done stays")
        : root.phase === "plan" ? "About " + Math.max(1, Math.round(setup.planSecs / 60)) + " minutes. It starts when you press Install"
        : root.phase === "review" ? root.reviewText
        : root.phase === "ready" && root.updating ? "Done in " + root.tookText(root.tookSecs)
        : root.phase === "ready" && root.changing ? "Your changes are in place"
        : root.phase === "ready" ? "Installed in " + root.tookText(root.tookSecs)
        : root.phase === "starting" || root.phase === "leaving" ? "Your desktop is loading"
        : runner.asking ? (root.answered || root.editing ? "Check your answers first" : root.unanswered === 1 ? "One more question" : root.unanswered + " more questions")
        : root.step

    readonly property string reviewText: {
        if (root.changing)
            return root.dirty ? "Press Apply when you're done" : "Change what you like"
        if (!setup.updReady)
            return "Asking GitHub"
        if (!setup.canUpdate)
            return setup.behind > 0 || (setup.upd.error ?? "") !== "" || !setup.upd.repo ? (setup.upd.version ? "You have version " + setup.upd.version : "Not connected to GitHub") : "You have the latest version"
        const time = root.allSecs < 60 ? "under a minute" : "about " + Math.round(root.allSecs / 60) + " min"
        return (setup.unfinished ? "Takes " : setup.behind + (setup.behind === 1 ? " change, " : " changes, ")) + time
    }

    signal closed

    function timeLeft(secs) {
        return secs < 60 ? "Under a minute left" : "About " + Math.round(secs / 60) + " min left"
    }

    function tookText(secs) {
        return secs < 60 ? "under a minute" : secs < 90 ? "about a minute" : "about " + Math.round(secs / 60) + " minutes"
    }

    function submit() {
        if (!setup.ready || sudo.checking)
            return
        root.error = ""
        if (setup.passwordless) {
            root.begin("")
            return
        }
        const typed = root.phase === "plan" ? planField.text : field.text
        if (typed !== "")
            sudo.check(typed)
    }

    function showPlan(on) {
        const from = on ? field : planField
        const to = on ? planField : field
        to.text = from.text
        from.text = ""
        root.listing = on
        root.phase = on ? "plan" : "start"
    }

    function begin(password) {
        field.text = ""
        planField.text = ""
        root.phase = "work"
        root.began = Date.now()
        root.shown = 0
        runner.start(setup.firstGroups, setup.runArgs().concat(["--later"]), password)
        root.measure()
    }

    function apply() {
        if (setup.needsPassword && !setup.passwordless)
            password.show()
        else
            root.carryOut("")
    }

    function enter(stage) {
        root.stage = stage
        root.stageSince = Date.now()
        root.measure()
    }

    function carryOut(pw) {
        root.startError = ""
        root.details = false
        root.editing = false
        root.phase = "work"
        root.began = Date.now()
        root.shown = 0
        if (root.updating && !setup.unfinished && !root.pulled) {
            root.heldPassword = pw
            root.enter("pull")
            puller.running = true
            return
        }
        root.runSteps(pw)
    }

    function runSteps(pw) {
        root.stage = ""
        if (setup.runGroups.length === 0) {
            root.settle()
            return
        }
        runner.start(setup.runGroups, setup.runArgs(), pw)
        root.measure()
    }

    function settle() {
        if (root.updating) {
            root.enter("restart")
            restarter.running = true
            return
        }
        if (!setup.lookChanged) {
            if (setup.placeChanged)
                setup.save()
            root.complete()
            return
        }
        root.enter("look")
        setup.save()
        placer.running = true
    }

    function complete() {
        root.stage = ""
        root.small = false
        root.tookSecs = Math.round((Date.now() - root.began) / 1000)
        root.shown = 1
        root.phase = "ready"
        mark.playAfter("done")
    }

    function stopWith(message) {
        root.stage = ""
        root.small = false
        root.startError = message
        root.phase = "failed"
    }

    function dismiss() {
        root.closing = true
        goodbye.start()
    }

    function openSettings() {
        Quickshell.execDetached([setup.cli, "ipc", "settings", "open"])
        root.dismiss()
    }

    function measure() {
        let total = 0
        let done = 0
        let rest = 0
        for (const g of root.allSteps) {
            const secs = setup.groupSecs[g] ?? 10
            const state = g === "pull" && root.pulled ? "done" : runner.states[g] ?? ""
            total += secs
            if (state === "done") {
                done += secs
            } else if (g === (root.stage !== "" ? root.stage : runner.current)) {
                const t = (Date.now() - (root.stage !== "" ? root.stageSince : runner.since)) / 1000
                const byCount = g === "packages" && runner.pkgTotal > 0
                const f = byCount ? runner.pkgShare : Math.min(0.95, 1 - Math.exp(-1.6 * t / secs)) * (g === "packages" ? 0.05 : 1)
                done += secs * f
                rest += byCount && f > 0.08 ? Math.min(3600, t / f * (1 - f)) : Math.max(4, secs - t)
            } else {
                rest += secs
            }
        }
        root.shown = Math.max(root.shown, Math.min(0.99, total > 0 ? done / total : 0))
        root.secsLeft = Math.round(rest)
    }

    function next() {
        if (root.editing) {
            root.editing = false
            root.at = root.questions.length
        } else {
            root.at += 1
        }
    }

    function edit(what) {
        root.editing = true
        root.at = root.questions.indexOf(what)
    }

    function chooseRest() {
        const waiting = runner.asking
        root.editing = false
        root.pick(root.picture, false)
        root.at = root.questions.length
        if (waiting)
            root.reply()
    }

    function reply() {
        if (runner.asking)
            runner.reply(setup.answers())
    }

    function pick(path, advance) {
        setup.wallpaper = path
        backdrop.origin = Qt.rect(card.x, card.y, card.width, card.height)
        root.chosen = true
        root.paint()
        if (advance)
            root.next()
    }

    function paint() {
        const set = root.tints?.[setup.mode]
        if (set) {
            Colors.beginShift()
            WallpaperTheme._assign(set)
        } else if (root.picture === root.own) {
            root.mix()
        }
    }

    function mix() {
        if (mixer.running)
            return
        mixer.target = root.own
        mixer.running = true
    }

    function shade(mode) {
        setup.mode = mode
        root.paint()
        root.next()
    }

    function launch() {
        root.startError = ""
        root.details = false
        root.phase = "starting"
        setup.save()
        placer.running = true
    }

    onTintsChanged: if (root.chosen && root.tints) root.paint()

    Keys.onEscapePressed: {
        if (root.phase === "plan" && !sudo.checking)
            root.showPlan(false)
        else if (root.phase === "start" && !sudo.checking)
            root.closed()
        else if (!root.installing && !root.busy && !password.open)
            root.dismiss()
    }

    Component.onCompleted: Qt.callLater(() => root.settled = true)

    Timer {
        interval: 500
        repeat: true
        running: root.stage !== "" || (runner.running && !runner.asking && !runner.waitingForAnswer)
        onTriggered: root.measure()
    }

    SetupState {
        id: setup
        installMode: root.installing
        updateMode: root.updating
        onLookReadyChanged: {
            if (root.changing && setup.lookReady && setup.wallpaper !== "" && !root.starterNow) {
                root.own = setup.wallpaper
                root.mix()
            }
        }
    }

    SetupSudo {
        id: sudo
        onAccepted: pw => root.begin(pw)
        onRefused: message => {
            const pass = root.phase === "plan" ? planField : field
            root.error = message
            pass.text = ""
            pass.take()
        }
    }

    SetupRunner {
        id: runner
        onAskingChanged: {
            if (!runner.asking)
                return
            if (root.answered) {
                root.reply()
            } else {
                root.small = false
                root.listing = false
            }
        }
        onWaitingForAnswerChanged: if (runner.waitingForAnswer) root.small = false
        onStatesChanged: {
            if (runner.states.python === "done" && root.own !== "" && !root.ownTints[root.own])
                root.paint()
        }
        onEnded: ok => {
            if (ok && !root.installing) {
                root.settle()
                return
            }
            root.small = false
            root.tookSecs = Math.round((Date.now() - root.began) / 1000)
            if (ok) {
                root.shown = 1
                root.details = false
                root.listing = false
                root.at = root.questions.length
                root.phase = "ready"
                mark.playAfter("done")
            } else {
                root.phase = "failed"
            }
        }
    }

    FileView {
        id: tintFile
        path: root.assets + "/palettes.json"
        blockLoading: true
    }

    Process {
        id: mixer

        property string target: ""

        command: ["sh", "-c", 'for m in dark light; do "$1" wallpaper preview "$2" "$2" "$3" "$m" || exit 1; echo; done', "sh", setup.cli, mixer.target, setup.scheme]
        stdout: StdioCollector { id: mixed }
        onExited: code => {
            if (code !== 0)
                return
            try {
                const sets = mixed.text.split("\n").filter(l => l.trim() !== "").map(l => JSON.parse(l))
                const next = Object.assign({}, root.ownTints)
                next[mixer.target] = { dark: sets[0], light: sets[1] }
                root.ownTints = next
            } catch (e) {
                console.warn("Setup: could not read the colours of " + mixer.target)
            }
        }
    }

    Process {
        id: placer

        command: ["sh", "-c", 'case "$1" in "$3"/*) mkdir -p "$2" && cp -n "$1" "$2/"; t="$2/$(basename "$1")"; [ -f "$t" ] && echo "$t" || echo "$1";; *) echo "$1";; esac',
                  "sh", root.picture, Paths.expand(SettingsConfig.general.wallpaperDir || "~/wallpaper"), root.assets]
        stdout: StdioCollector { id: placed }
        onExited: {
            const at = placed.text.trim()
            painter.command = [setup.cli, "wallpaper", "set", at !== "" ? at : root.picture, "--scheme", setup.scheme, "--mode", setup.mode]
            painter.running = true
        }
    }

    Process {
        id: painter
        stderr: StdioCollector { id: paintSaid }
        onExited: code => {
            if (root.installing)
                starter.running = true
            else if (code === 0)
                root.complete()
            else
                root.stopWith(paintSaid.text.trim() !== "" ? paintSaid.text.trim() : "The wallpaper couldn't be set.")
        }
    }

    Process {
        id: puller

        command: [setup.cli, "update", "pull"]
        stderr: StdioCollector { id: pullSaid }
        onExited: code => {
            const pw = root.heldPassword
            root.heldPassword = ""
            if (code !== 0) {
                root.stopWith(pullSaid.text.trim() !== "" ? pullSaid.text.trim() : "Could not get the new version.")
                return
            }
            root.pulled = true
            root.runSteps(pw)
        }
    }

    Process {
        id: restarter

        command: [setup.cli, "restart"]
        environment: ({ NEBULA_SETUP_MODE: null })
        stderr: StdioCollector { id: restartSaid }
        onExited: code => {
            if (code === 0)
                root.complete()
            else
                root.stopWith(restartSaid.text.trim() !== "" ? restartSaid.text.trim() : "Nebula is updated but didn't restart.")
        }
    }

    Process {
        id: starter

        command: [setup.cli, "start"]
        environment: ({ NEBULA_SETUP_MODE: null })
        stderr: StdioCollector { id: startSaid }
        onExited: code => {
            if (code === 0) {
                arrival.running = true
                return
            }
            root.startError = startSaid.text.trim() !== "" ? startSaid.text.trim() : "nebula start stopped with code " + code + "."
            root.phase = "failed"
        }
    }

    Process {
        id: arrival
        command: ["sh", "-c", 'for i in $(seq 1 60); do hyprctl layers -j 2>/dev/null | grep -q "quickshell:wallpaper" && break; sleep 0.25; done; sleep 3']
        onExited: {
            root.phase = "leaving"
            goodbye.start()
        }
    }

    Timer {
        id: goodbye
        interval: M3Motion.scaled(480)
        onTriggered: root.closed()
    }

    Platform.FileDialog {
        id: chooser

        title: "Choose a wallpaper"
        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP)"]
        folder: Qt.resolvedUrl(Paths.expand(SettingsConfig.general.wallpaperDir || "~/wallpaper"))
        onAccepted: {
            root.browsing = false
            root.own = Paths.fromUrl(chooser.file)
            root.pick(root.own, true)
        }
        onRejected: root.browsing = false
    }

    SetupBackdrop {
        id: backdrop

        anchors.fill: parent
        picture: root.chosen ? root.picture : ""
        shown: !root.small && !root.closing && root.phase !== "leaving" && (root.installing || root.phase !== "ready")
    }

    RectangularShadow {
        anchors.fill: card
        radius: card.radius
        blur: root.small ? 24 : 64
        offset.y: root.small ? 6 : 20
        color: Qt.alpha(Colors.shadow, 0.38)
        opacity: card.opacity
    }

    Rectangle {
        id: card

        readonly property int rise: root.installing ? 24 : 80
        readonly property int wantW: root.small ? 276 : root.working ? 640 : 520
        readonly property int wantH: Math.min(root.height - 32, root.small ? 76 : root.working ? 640 : 500)

        x: root.small ? root.width - card.wantW - 24 : Math.round((root.width - card.wantW) / 2)
        y: root.small ? root.height - card.wantH - card.rise : Math.round((root.height - card.wantH) / 2)
        width: card.wantW
        height: card.wantH
        radius: root.small ? 38 : 44
        color: Colors.surfaceContainer
        opacity: root.phase === "leaving" || root.closing || !root.settled ? 0 : 1
        clip: true

        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: M3Motion.scaled(260) } }
        Behavior on x { enabled: root.working && root.settled; SpatialAnim { speed: "move" } }
        Behavior on y { enabled: root.working && root.settled; SpatialAnim { speed: "move" } }
        Behavior on width { enabled: root.working && root.settled; SpatialAnim { speed: "move" } }
        Behavior on height { enabled: root.working && root.settled; SpatialAnim { speed: "move" } }
        Behavior on radius { enabled: root.working && root.settled; SpatialAnim { speed: "move" } }

        Item {
            id: hello

            width: 520
            height: 500
            anchors.centerIn: parent
            opacity: root.phase === "start" ? 1 : 0
            visible: hello.opacity > 0

            Behavior on opacity { NumberAnimation { duration: M3Motion.scaled(120) } }

            M3IconButton {
                anchors {
                    right: parent.right
                    top: parent.top
                    margins: 18
                }
                width: 40
                height: 40
                color: "transparent"
                icon: "close"
                iconSize: 22
                enabledButton: !sudo.checking
                onClicked: root.closed()
            }

            Column {
                anchors {
                    top: parent.top
                    topMargin: 40
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 16

                NebulaLogo {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 96
                    height: 96
                    tonal: true
                }

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: 6
                    content: "Install Nebula"
                    family: SettingsConfig.general.displayFont ?? "Titan One"
                    renderType: Text.QtRendering
                    size: 42
                    weight: 400
                }

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 400
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    lineHeight: 1.2
                    content: "It takes about " + Math.max(1, Math.round(setup.planSecs / 60)) + " minutes and "
                        + (setup.ownConfig ? "keeps your Hyprland config." : setup.confOnly ? "backs up your Hyprland config before adding a Lua one." : "brings its own Hyprland config.")
                        + " While it works you can answer " + root.numbers[root.questions.length] + " questions, or ignore them."
                    size: 16
                    weight: 400
                    customColor: Colors.surfaceVariantText
                }

                M3Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    variant: "tonal"
                    icon: "checklist"
                    label: "What it installs"
                    enabledButton: !sudo.checking
                    onClicked: root.showPlan(true)
                }
            }

            Row {
                id: form

                anchors {
                    bottom: parent.bottom
                    bottomMargin: 58
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 10

                SetupField {
                    id: field

                    visible: !setup.passwordless
                    width: 280
                    height: 56
                    wanted: root.phase === "start"
                    editable: root.phase === "start" && !sudo.checking
                    wrong: root.error !== ""
                    onEdited: root.error = ""
                    onAccepted: root.submit()
                }

                M3Button {
                    size: "medium"
                    label: sudo.checking ? "Checking" : "Install"
                    enabledButton: setup.ready && !sudo.checking && (setup.passwordless || field.text !== "")
                    onClicked: root.submit()
                }
            }

            CustomText {
                anchors {
                    top: form.bottom
                    topMargin: 12
                    horizontalCenter: parent.horizontalCenter
                }
                content: root.error !== "" ? root.error : setup.passwordless ? "" : "It's used for this install only and deleted afterwards."
                size: 13
                weight: 400
                customColor: root.error !== "" ? Colors.error : Colors.surfaceVariantText
            }
        }

        Item {
            id: pill

            width: 276
            height: 76
            anchors.centerIn: parent
            opacity: root.small ? 1 : 0
            visible: pill.opacity > 0

            Behavior on opacity { NumberAnimation { duration: M3Motion.scaled(200) } }

            CustomCircularLoader {
                id: tiny

                anchors {
                    left: parent.left
                    leftMargin: 14
                    verticalCenter: parent.verticalCenter
                }
                size: 48
                trackWidth: 5
                waveAmplitude: 2
                wavelength: 16
                value: root.shown
            }

            Column {
                anchors {
                    left: tiny.right
                    leftMargin: 14
                    right: parent.right
                    rightMargin: 20
                    verticalCenter: parent.verticalCenter
                }
                spacing: 2

                CustomText {
                    width: parent.width
                    content: root.title
                    size: 16
                    weight: 600
                }

                CustomText {
                    width: parent.width
                    content: root.subtitle
                    size: 12
                    weight: 400
                    customColor: Colors.surfaceVariantText
                }
            }

            RippleEffect {
                anchors.fill: parent
                radius: 38
                enabled: root.small
                onClicked: root.small = false
            }
        }

        Item {
            id: work

            width: 640
            height: Math.min(root.height - 32, 640)
            anchors.centerIn: parent
            opacity: root.working && !root.small ? 1 : 0
            visible: work.opacity > 0
            enabled: root.working && !root.small

            Behavior on opacity { NumberAnimation { duration: M3Motion.scaled(240) } }

            Item {
                id: ring

                x: 32
                y: 32
                width: 96
                height: 96

                CustomCircularLoader {
                    anchors.fill: parent
                    size: 96
                    trackWidth: 8
                    waveAmplitude: 3
                    wavelength: 24
                    opacity: root.phase === "review" || root.phase === "plan" ? 0 : 1
                    value: root.shown
                    highlightColor: root.trouble ? Colors.error : Colors.primary

                    Behavior on opacity { NumberAnimation { duration: M3Motion.scaled(200) } }
                }

                NebulaLogo {
                    id: mark

                    anchors.centerIn: parent
                    width: root.phase === "review" || root.phase === "plan" ? 84 : 46
                    height: width
                    tonal: true
                    working: root.stage !== "" || (runner.running && !runner.asking && !runner.waitingForAnswer) || root.phase === "starting"

                    Behavior on width { enabled: root.settled; SpatialAnim { speed: "move" } }
                }
            }

            Column {
                anchors {
                    left: ring.right
                    leftMargin: 22
                    right: tools.left
                    rightMargin: 12
                    verticalCenter: ring.verticalCenter
                }
                spacing: 4

                CustomText {
                    width: parent.width
                    content: root.title
                    family: SettingsConfig.general.displayFont ?? "Titan One"
                    renderType: Text.QtRendering
                    size: 30
                    weight: 400
                }

                CustomText {
                    width: parent.width
                    content: root.subtitle
                    size: 15
                    weight: 400
                    customColor: Colors.surfaceVariantText
                }
            }

            Row {
                id: tools

                anchors {
                    right: parent.right
                    rightMargin: 28
                    verticalCenter: ring.verticalCenter
                }
                spacing: 4

                M3IconButton {
                    visible: root.installing && runner.started
                    width: 44
                    height: 44
                    color: root.listing && !root.details ? Colors.secondaryContainer : "transparent"
                    icon: "checklist"
                    iconSize: 22
                    tip: root.listing && !root.details ? "Hide the list" : "What it installs"
                    onClicked: {
                        root.listing = root.details || !root.listing
                        root.details = false
                    }
                }

                M3IconButton {
                    visible: runner.started
                    width: 44
                    height: 44
                    color: root.details ? Colors.secondaryContainer : "transparent"
                    icon: "terminal"
                    iconSize: 22
                    tip: root.details ? "Hide details" : "Details"
                    onClicked: root.details = !root.details
                }

                M3IconButton {
                    visible: root.phase === "work" && !root.trouble && !root.changing
                    width: 44
                    height: 44
                    color: "transparent"
                    icon: "close_fullscreen"
                    iconSize: 22
                    tip: "Hide this window"
                    onClicked: root.small = true
                }

                M3IconButton {
                    visible: !root.installing && !root.busy
                    width: 44
                    height: 44
                    color: "transparent"
                    icon: "close"
                    iconSize: 22
                    tip: "Close"
                    onClicked: root.dismiss()
                }
            }

            Rectangle {
                id: body

                anchors {
                    left: parent.left
                    right: parent.right
                    top: ring.bottom
                    bottom: foot.top
                    leftMargin: 32
                    rightMargin: 32
                    topMargin: 22
                    bottomMargin: 16
                }
                radius: 28
                color: Colors.surfaceContainerHigh

                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

                Item {
                    anchors.fill: parent
                    anchors.margins: 24

                    SetupAskPicture {
                        anchors.fill: parent
                        shown: root.working && root.page === "picture"
                        starters: root.starters
                        own: root.own !== "" ? root.own : setup.wallpaper !== "" && !root.starterNow ? setup.wallpaper : ""
                        chosen: !root.chosen && setup.startWallpaper === "" ? "" : root.starterNow?.path ?? setup.wallpaper
                        onPicked: path => root.pick(path, true)
                        onBrowse: {
                            root.browsing = true
                            chooser.open()
                        }
                    }

                    SetupAskShade {
                        anchors.fill: parent
                        shown: root.page === "shade"
                        picture: root.picture
                        tints: root.tints
                        chosen: setup.mode
                        onPicked: mode => root.shade(mode)
                    }

                    SetupAskPlace {
                        anchors.fill: parent
                        shown: root.page === "place"
                        setup: setup
                        onPicked: location => {
                            setup.place = location
                            root.next()
                        }
                    }

                    SetupAskKeys {
                        anchors.fill: parent
                        shown: root.page === "keys"
                        setup: setup
                        onPicked: mode => {
                            setup.setKeys(mode)
                            root.next()
                        }
                    }

                    SetupAskLogin {
                        anchors.fill: parent
                        shown: root.page === "login"
                        setup: setup
                        picture: root.picture
                        onPicked: on => {
                            setup.login = on
                            root.next()
                        }
                    }

                    SetupRecap {
                        anchors.fill: parent
                        shown: root.page === "recap"
                        setup: setup
                        asked: root.questions
                        pictureName: root.starterNow ? "The " + root.starterNow.name + " wallpaper" : setup.fileName(root.picture)
                        review: !root.installing
                        changed: root.dirty
                        applied: root.phase === "ready"
                        locked: root.installing ? runner.replied || root.phase !== "work" : root.phase !== "review"
                        ready: root.installing && root.phase !== "work"
                        waiting: runner.asking
                        onEdit: what => root.edit(what)
                    }

                    SetupNews {
                        anchors.fill: parent
                        shown: root.page === "news"
                        setup: setup
                        finished: root.phase === "ready"
                    }

                    SetupChecklist {
                        anchors.fill: parent
                        shown: root.page === "list"
                        runner: runner
                        load: root.installing
                    }

                    SetupTrouble {
                        anchors.fill: parent
                        shown: root.page === "trouble"
                        runner: runner
                        home: setup.home
                        canRetry: runner.waitingForAnswer
                        headline: root.startError !== "" ? (root.installing ? "Starting it didn't work" : "This didn't work")
                                : runner.waitingForAnswer ? "This command failed" : root.installing ? "The installer stopped" : "It stopped early"
                        reason: root.startError !== "" ? root.startError : runner.waitingForAnswer ? runner.failedCommand : runner.fatal
                        advice: root.startError !== "" ? (root.installing ? "Run nebula start in a terminal to see what it says." : "Check the message above, then try again.")
                              : runner.waitingForAnswer ? "Often it's the network. Try again, or skip it and carry on."
                              : root.installing ? "Run the install command again to carry on. It skips what is already there."
                              : "Open this window again to carry on. It only does what is left."
                        onClosing: root.installing ? root.closed() : root.dismiss()
                    }

                    SetupPage {
                        anchors.fill: parent
                        shown: root.page === "details"

                        Column {
                            id: notices

                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: runner.warnings.slice(-4)

                                CustomText {
                                    required property string modelData
                                    width: notices.width
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    content: modelData.split(setup.home).join("~")
                                    size: 13
                                    weight: 400
                                    customColor: Colors.tertiary
                                }
                            }
                        }

                        SetupLog {
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: notices.bottom
                                topMargin: runner.warnings.length > 0 ? 14 : 0
                                bottom: parent.bottom
                            }
                            runner: runner
                        }
                    }
                }
            }

            Item {
                id: foot

                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    leftMargin: 40
                    rightMargin: 32
                    bottomMargin: 28
                }
                height: 56

                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: content !== ""
                    content: root.trouble || root.details || root.listing || !root.installing ? ""
                           : !root.answered ? (root.editing ? "" : "Question " + (root.at + 1) + " of " + root.questions.length)
                           : runner.warnings.length > 0 && root.phase === "ready"
                             ? (runner.warnings.length === 1 ? "One thing to look at in the details" : runner.warnings.length + " things to look at in the details") : ""
                    size: 15
                    weight: 400
                    customColor: root.answered ? Colors.tertiary : Colors.surfaceVariantText
                }

                M3Button {
                    anchors {
                        left: parent.left
                        leftMargin: -12
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.editing && !root.trouble && !root.details && !root.listing
                    variant: "text"
                    icon: "arrow_back"
                    label: "Back"
                    onClicked: {
                        root.editing = false
                        root.at = root.questions.length
                    }
                }

                M3Button {
                    anchors {
                        left: parent.left
                        leftMargin: -12
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.changing && root.page === "recap" && !root.busy
                    variant: "text"
                    icon: "tune"
                    label: "More in Settings"
                    onClicked: root.openSettings()
                }

                M3Button {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.phase === "review" && !root.editing && !root.details && !(root.updating && setup.updReady && !setup.canUpdate)
                    size: "medium"
                    label: root.updating ? "Update" : "Apply"
                    enabledButton: root.updating ? setup.ready : root.page === "recap" && root.dirty
                    onClicked: root.apply()
                }

                M3Button {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: !root.installing && !root.details && (root.phase === "ready" || (root.updating && root.phase === "review" && setup.updReady && !setup.canUpdate))
                    size: "medium"
                    label: root.phase === "ready" ? "Done" : "Close"
                    onClicked: root.dismiss()
                }

                M3Button {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.phase === "work" && !root.trouble && !root.details && !root.listing && !root.answered && !root.editing
                    variant: runner.asking ? "filled" : "text"
                    label: "Choose for me"
                    onClicked: root.chooseRest()
                }

                M3Button {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.phase === "work" && !root.trouble && !root.details && root.listing && !root.answered
                    variant: "tonal"
                    label: root.unanswered === 1 ? "Answer one question" : "Answer " + root.numbers[root.unanswered] + " questions"
                    onClicked: root.listing = false
                }

                M3Button {
                    anchors {
                        left: parent.left
                        leftMargin: -12
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.phase === "plan"
                    variant: "text"
                    icon: "arrow_back"
                    label: "Back"
                    enabledButton: !sudo.checking
                    onClicked: root.showPlan(false)
                }

                Row {
                    id: planForm

                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.phase === "plan"
                    spacing: 10

                    SetupField {
                        id: planField

                        visible: !setup.passwordless
                        width: 250
                        height: 56
                        wanted: root.phase === "plan"
                        editable: root.phase === "plan" && !sudo.checking
                        wrong: root.error !== ""
                        onEdited: root.error = ""
                        onAccepted: root.submit()
                    }

                    M3Button {
                        size: "medium"
                        label: sudo.checking ? "Checking" : "Install"
                        enabledButton: setup.ready && !sudo.checking && (setup.passwordless || planField.text !== "")
                        onClicked: root.submit()
                    }
                }

                CustomText {
                    anchors {
                        top: planForm.bottom
                        topMargin: 5
                        right: parent.right
                        rightMargin: 4
                    }
                    visible: root.phase === "plan" && !setup.passwordless
                    content: root.error !== "" ? root.error : "It's used for this install only and deleted afterwards."
                    size: 12
                    weight: 400
                    customColor: root.error !== "" ? Colors.error : Colors.surfaceVariantText
                }

                M3Button {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.phase === "work" && !root.trouble && root.answered && runner.asking
                    size: "medium"
                    label: "Finish"
                    onClicked: root.reply()
                }

                M3Button {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: (root.installing && root.phase === "ready") || root.startError !== ""
                    size: "medium"
                    label: root.startError !== "" ? "Try again" : "Start Nebula"
                    onClicked: root.installing ? root.launch() : root.apply()
                }
            }
        }

        SetupPassword {
            id: password

            anchors.fill: parent
            radius: card.radius
            reason: root.updating ? "Nebula needs it to install what changed. It's used for this update only and deleted afterwards."
                                  : "Nebula needs it to set up the login screen. It's used once and deleted afterwards."
            onAccepted: pw => root.carryOut(pw)
        }
    }
}
