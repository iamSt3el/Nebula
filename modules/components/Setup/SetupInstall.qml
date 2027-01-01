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

    property string phase: "start"
    property int at: 0
    property bool editing: false
    property bool small: false
    property bool details: false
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

    readonly property bool wantsKeyboard: root.phase === "start" && !root.browsing
    readonly property Item hit: backdrop.covering ? root : card
    readonly property bool working: root.phase !== "start"
    readonly property bool trouble: runner.waitingForAnswer || root.phase === "failed"
    readonly property var questions: ["picture", "shade"].concat(setup.asksKeys ? ["keys"] : [], setup.asksLogin ? ["login"] : [])
    readonly property bool answered: root.at >= root.questions.length
    readonly property string page: root.trouble ? "trouble" : root.details ? "details" : root.answered ? "recap" : root.questions[root.at]
    readonly property int unanswered: Math.max(0, root.questions.length - root.at)

    readonly property string assets: setup.shellDir + "/assets/wallpapers"
    readonly property var starters: [
        { name: "Clouds", path: root.assets + "/nebula-default.jpg" },
        { name: "Train", path: root.assets + "/nebula-train.jpg" }
    ]
    readonly property string picture: setup.wallpaper !== "" ? setup.wallpaper : root.starters[0].path
    readonly property var starterTints: {
        try {
            return JSON.parse(tintFile.text())
        } catch (e) {
            return {}
        }
    }
    readonly property var tints: root.picture.startsWith(root.assets + "/") ? root.starterTints[setup.fileName(root.picture)] ?? null
                                                                             : root.ownTints[root.picture] ?? null

    readonly property var numbers: ["no", "one", "two", "three", "four"]
    readonly property var steps: ({
        backup: "Backing up your config", sysupdate: "Updating your system", base: "Checking the basics", packages: "Checking packages",
        fonts: "Getting fonts", python: "Setting up Python", plugins: "Building the plugins", system: "Adding the nebula command",
        hypr: "Adding Nebula to Hyprland", terminal: "Setting up your terminal", login: "Setting up the login screen"
    })
    readonly property string step: {
        const g = runner.current
        if (g === "packages" && runner.pkgTotal > 0) {
            if (runner.pkgPlaced > 0)
                return "Installing packages, " + runner.pkgPlaced + " of " + runner.pkgTotal
            return "Getting packages, " + runner.pkgGot + " of " + runner.pkgTotal
        }
        return root.steps[g] ?? "Getting started"
    }
    readonly property string title: root.startError !== "" ? "Nebula didn't start"
        : runner.waitingForAnswer ? "One step failed"
        : root.phase === "failed" ? "Setup stopped"
        : root.phase === "ready" ? "Nebula is ready"
        : root.phase === "starting" || root.phase === "leaving" ? "Starting Nebula"
        : runner.asking ? (root.answered || root.editing ? "Ready to finish" : "Almost ready")
        : runner.replied ? "Finishing up"
        : root.timeLeft(root.secsLeft)
    readonly property string subtitle: root.startError !== "" ? "Everything is installed"
        : runner.waitingForAnswer ? (runner.current === "packages" ? "Installing packages" : root.steps[runner.current] ?? "")
        : root.phase === "failed" ? "What is already installed stays"
        : root.phase === "ready" ? "Installed in " + root.tookText(root.tookSecs)
        : root.phase === "starting" || root.phase === "leaving" ? "Your desktop is loading"
        : runner.asking ? (root.answered || root.editing ? "Check your answers first" : root.unanswered === 1 ? "One more question" : root.unanswered + " more questions")
        : root.step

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
        if (field.text !== "")
            sudo.check(field.text)
    }

    function begin(password) {
        field.text = ""
        root.phase = "work"
        root.began = Date.now()
        root.shown = 0
        runner.start(setup.firstGroups, setup.runArgs().concat(["--later"]), password)
        root.measure()
    }

    function measure() {
        let total = 0
        let done = 0
        let rest = 0
        for (const g of setup.runGroups) {
            const secs = setup.groupSecs[g] ?? 10
            const state = runner.states[g] ?? ""
            total += secs
            if (state === "done") {
                done += secs
            } else if (g === runner.current) {
                const t = (Date.now() - runner.since) / 1000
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
        } else if (root.picture === root.own && !mixer.running) {
            mixer.target = root.own
            mixer.running = true
        }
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

    Keys.onEscapePressed: if (root.phase === "start" && !sudo.checking) root.closed()

    Timer {
        interval: 500
        repeat: true
        running: runner.running && !runner.asking && !runner.waitingForAnswer
        onTriggered: root.measure()
    }

    SetupState {
        id: setup
        installMode: true
    }

    SetupSudo {
        id: sudo
        onAccepted: pw => root.begin(pw)
        onRefused: message => {
            root.error = message
            field.text = ""
            field.forceActiveFocus()
        }
    }

    SetupRunner {
        id: runner
        onAskingChanged: {
            if (!runner.asking)
                return
            if (root.answered)
                root.reply()
            else
                root.small = false
        }
        onWaitingForAnswerChanged: if (runner.waitingForAnswer) root.small = false
        onStatesChanged: {
            if (runner.states.python === "done" && root.own !== "" && !root.ownTints[root.own])
                root.paint()
        }
        onEnded: ok => {
            root.small = false
            root.tookSecs = Math.round((Date.now() - root.began) / 1000)
            if (ok) {
                root.shown = 1
                root.details = false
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
        onExited: starter.running = true
    }

    Process {
        id: starter

        command: [setup.cli, "start"]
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
        shown: !root.small && root.phase !== "leaving"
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

        readonly property int wantW: root.small ? 276 : root.working ? 640 : 520
        readonly property int wantH: Math.min(root.height - 32, root.small ? 76 : root.working ? 640 : 448)

        x: root.small ? root.width - card.wantW - 24 : Math.round((root.width - card.wantW) / 2)
        y: root.small ? root.height - card.wantH - 24 : Math.round((root.height - card.wantH) / 2)
        width: card.wantW
        height: card.wantH
        radius: root.small ? 38 : 44
        color: Colors.surfaceContainer
        opacity: root.phase === "leaving" ? 0 : 1
        clip: true

        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: M3Motion.scaled(260) } }
        Behavior on x { enabled: root.working; SpatialAnim { speed: "move" } }
        Behavior on y { enabled: root.working; SpatialAnim { speed: "move" } }
        Behavior on width { enabled: root.working; SpatialAnim { speed: "move" } }
        Behavior on height { enabled: root.working; SpatialAnim { speed: "move" } }
        Behavior on radius { enabled: root.working; SpatialAnim { speed: "move" } }

        Item {
            id: hello

            width: 520
            height: 448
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
            }

            Row {
                id: form

                anchors {
                    bottom: parent.bottom
                    bottomMargin: 58
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 10

                Rectangle {
                    visible: !setup.passwordless
                    width: 280
                    height: 56
                    radius: 28
                    color: Colors.surfaceContainerHighest
                    border.width: root.error !== "" || field.activeFocus ? 2 : 0
                    border.color: root.error !== "" ? Colors.error : Colors.primary

                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

                    MaterialIconSymbol {
                        id: lock

                        anchors {
                            left: parent.left
                            leftMargin: 20
                            verticalCenter: parent.verticalCenter
                        }
                        content: "lock"
                        iconSize: 22
                        customColor: Colors.surfaceVariantText
                    }

                    TextInput {
                        id: field

                        anchors {
                            left: lock.right
                            leftMargin: 12
                            right: parent.right
                            rightMargin: 20
                            top: parent.top
                            bottom: parent.bottom
                        }
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        font.family: "Rubik"
                        font.pixelSize: 16
                        color: Colors.surfaceText
                        selectionColor: Colors.primary
                        selectedTextColor: Colors.primaryText
                        enabled: root.phase === "start" && !sudo.checking
                        focus: true
                        clip: true
                        onTextEdited: root.error = ""
                        onAccepted: root.submit()

                        CustomText {
                            anchors.fill: parent
                            visible: field.text === ""
                            content: "Your password"
                            size: 16
                            weight: 400
                            customColor: Colors.surfaceVariantText
                        }
                    }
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
                    value: root.shown
                    highlightColor: root.trouble ? Colors.error : Colors.primary
                }

                NebulaLogo {
                    id: mark

                    anchors.centerIn: parent
                    width: 46
                    height: 46
                    tonal: true
                    working: (runner.running && !runner.asking && !runner.waitingForAnswer) || root.phase === "starting"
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
                    width: 44
                    height: 44
                    color: root.details ? Colors.secondaryContainer : "transparent"
                    icon: "terminal"
                    iconSize: 22
                    tip: root.details ? "Hide details" : "Details"
                    onClicked: root.details = !root.details
                }

                M3IconButton {
                    visible: root.phase === "work" && !root.trouble
                    width: 44
                    height: 44
                    color: "transparent"
                    icon: "close_fullscreen"
                    iconSize: 22
                    tip: "Hide this window"
                    onClicked: root.small = true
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
                        own: root.own !== "" ? root.own : setup.wallpaper !== "" && !root.starters.some(s => s.path === setup.wallpaper) ? setup.wallpaper : ""
                        chosen: root.chosen || setup.startWallpaper !== "" ? setup.wallpaper : ""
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

                    SetupAskKeys {
                        anchors.fill: parent
                        shown: root.page === "keys"
                        setup: setup
                        onPicked: on => {
                            setup.setKeys(on)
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
                        pictureName: {
                            const s = root.starters.find(w => w.path === root.picture)
                            return s ? "The " + s.name + " wallpaper" : setup.fileName(root.picture)
                        }
                        locked: runner.replied || root.phase !== "work"
                        ready: root.phase !== "work"
                        waiting: runner.asking
                        onEdit: what => root.edit(what)
                    }

                    SetupTrouble {
                        anchors.fill: parent
                        shown: root.page === "trouble"
                        runner: runner
                        home: setup.home
                        canRetry: runner.waitingForAnswer
                        headline: root.startError !== "" ? "Starting it didn't work"
                                : runner.waitingForAnswer ? "This command failed" : "The installer stopped"
                        reason: root.startError !== "" ? root.startError : runner.waitingForAnswer ? runner.failedCommand : runner.fatal
                        advice: root.startError !== "" ? "Run nebula start in a terminal to see what it says."
                              : runner.waitingForAnswer ? "Often it's the network. Try again, or skip it and carry on."
                              : "Run the install command again to carry on. It skips what is already there."
                        onClosing: root.closed()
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
                    content: root.trouble || root.details ? ""
                           : !root.answered ? (root.editing ? "" : "Question " + (root.at + 1) + " of " + root.questions.length)
                           : runner.warnings.length > 0 && root.phase === "ready"
                             ? (runner.warnings.length === 1 ? "One thing to look at in the details" : runner.warnings.length + " things to look at in the details") : ""
                    size: 15
                    weight: 400
                    customColor: root.answered ? Colors.tertiary : Colors.surfaceVariantText
                }

                M3Button {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.phase === "work" && !root.trouble && !root.details && !root.answered && !root.editing
                    variant: runner.asking ? "filled" : "text"
                    label: "Choose for me"
                    onClicked: root.chooseRest()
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
                    visible: root.phase === "ready" || root.startError !== ""
                    size: "medium"
                    label: root.startError !== "" ? "Try again" : "Start Nebula"
                    onClicked: root.launch()
                }
            }
        }
    }
}
