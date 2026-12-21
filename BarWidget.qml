import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Sang in the bar. The icon is Sang's mark (lit when it runs, a globe on it
// when Funnel has it on the internet) and, beside it, how many people are in.
// A click opens the card on its "Now" tab: Sang on or off, on the internet or
// not, who's in, and each room's link. The rest sits in tabs: Rooms (who's
// where, and kicking someone out), Settings (tailnet, the password that covers
// everything, the switches every room follows, restart) and Library (folders
// and conversions).
// There's no play or pause here: that belongs to the people watching.
//
// Everything is done by Sang's own `sang` command (bin/sang in the Sang
// repo), the same one a terminal uses; commands run as argument lists,
// never through a shell.
BarWidget {
  id: root
  moduleName: "hardik88t.sang"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // ---- Settings (shell.json) ----
  // command: where `sang` is; count: show the people count beside the icon.
  readonly property string command: {
    var c = settings ? settings.command : undefined
    return typeof c === "string" && /^\/[\w.\/-]+$/.test(c) ? c : Quickshell.env("HOME") + "/.local/bin/sang"
  }
  readonly property bool showCount: !(settings && settings.count === false)

  // ---- Theme ----
  readonly property color cardText: Commons.Color.popups.text
  readonly property color cardDim: Qt.darker(cardText, 1.6)
  readonly property color accent: Commons.Color.accent
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  // ---- What Sang says ----
  property bool serverOn: false
  property bool tailscaleOn: false
  property bool tailnetOn: false
  property bool funnel: false
  property bool hasPassword: false
  property int people: 0
  property string shareUrl: ""
  property var switches: ({})
  property var folders: []
  property var rooms: []
  property var jobs: []
  property bool missing: false

  // ---- What the card is doing ----
  property bool busy: false
  property string lastError: ""
  property bool confirmFunnel: false
  property bool confirmRestart: false
  property bool confirmClearPw: false
  property string kickArmed: ""      // "room/id" of the Kick button that asks again
  property string removeFolderArmed: ""
  property string copiedId: ""
  Timer { id: copiedTimer; interval: 1500; onTriggered: root.copiedId = "" }
  // The card's tabs: "now" (what's looked at all the time), "rooms", "settings", "library".
  // It always opens on "now".
  property string tab: "now"
  // Everyone in, across the rooms.
  readonly property var connected: {
    var out = []
    for (var i = 0; i < root.rooms.length; i++)
      for (var p = 0; p < root.rooms[i].people.length; p++) {
        var q = root.rooms[i].people[p]
        out.push({ name: q.name, from: q.from, call: q.call, voice: q.voice, room: root.rooms[i].name })
      }
    return out
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function plain(s, max) { return String(s || "").replace(/[<>&\u0000-\u001f]/g, "").slice(0, max) }
  readonly property var switchKeys: ["videoCalls", "voiceChat", "chat", "uploads", "guests", "trustTailnet"]

  function accept(text) {
    var s
    try { s = JSON.parse(String(text).trim()) } catch (e) { return }
    if (!s || typeof s !== "object") return
    root.serverOn = s.server === true
    root.tailscaleOn = s.tailscale === true
    root.tailnetOn = s.tailnet === true
    root.funnel = s.funnel === true
    root.hasPassword = s.password === true
    root.people = Math.max(0, Math.min(999, Number(s.people) || 0))
    root.shareUrl = typeof s.url === "string" && /^https:\/\/[\w.-]+(:\d+)?$/.test(s.url) ? s.url : ""
    if (!root.serverOn) { root.rooms = []; root.folders = []; root.jobs = []; return }

    var sw = {}
    var set = s.settings && typeof s.settings === "object" ? s.settings : {}
    for (var k = 0; k < switchKeys.length; k++) sw[switchKeys[k]] = set[switchKeys[k]] === true
    sw.maxPeople = Math.max(2, Math.min(50, Number(set.maxPeople) || 8))
    sw.callMax = Math.max(2, Math.min(8, Number(set.callMax) || 4))
    root.switches = sw

    var fs = []
    var fl = Array.isArray(s.folders) ? s.folders : []
    for (var f = 0; f < fl.length && f < 30; f++) {
      var x = fl[f]
      if (!x || typeof x.dir !== "string") continue
      fs.push({ id: /^[a-z0-9-]{0,40}$/.test(String(x.id)) ? String(x.id) : "", name: plain(x.name, 40), dir: plain(x.dir, 200), kind: x.kind === "added" ? "added" : x.kind === "converted" ? "converted" : "main" })
    }
    root.folders = fs

    var rs = []
    var rl = Array.isArray(s.rooms) ? s.rooms : []
    for (var i = 0; i < rl.length && i < 20; i++) {
      var r = rl[i]
      if (!r || typeof r.id !== "string" || !/^[a-z0-9-]{1,40}$/.test(r.id)) continue
      var ps = []
      var pl = Array.isArray(r.people) ? r.people : []
      for (var p = 0; p < pl.length && p < 50; p++) {
        var q = pl[p]
        if (!q || !Number.isInteger(q.id)) continue
        ps.push({ id: q.id, name: plain(q.name, 24) || strings.t("room.someone"), from: ["pc", "tailnet", "internet", "network"].indexOf(q.from) >= 0 ? q.from : "network", call: q.call === true, voice: q.voice === true })
      }
      rs.push({ id: r.id, name: plain(r.name, 40) || r.id, locked: r.locked === true, watching: plain(r.watching, 80), playing: r.playing === true, people: ps })
    }
    root.rooms = rs
  }
  function acceptJobs(text) {
    var s
    try { s = JSON.parse(String(text).trim()) } catch (e) { return }
    if (!s || !Array.isArray(s.jobs)) return
    var out = []
    for (var i = 0; i < s.jobs.length && i < 20; i++) {
      var j = s.jobs[i]
      if (!j || typeof j.path !== "string") continue
      out.push({ name: plain(j.path.split("/").pop().replace(/\.[A-Za-z0-9]{2,4}$/, ""), 60), running: j.state === "running", pct: Math.max(0, Math.min(100, Number(j.pct) || 0)) })
    }
    root.jobs = out
  }

  function refresh() {
    if (!poller.running) poller.running = true
    if (root.serverOn && root.popupOpen && !jobsPoll.running) jobsPoll.running = true
  }
  Process {
    id: poller
    command: [root.command, "status", "--full"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.accept(text) }
    onExited: function(exitCode) { root.missing = exitCode === 127 }
  }
  Process {
    id: jobsPoll
    command: [root.command, "convert"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.acceptJobs(text) }
  }
  // Every 15 s in the background (a terminal or a reboot can change things),
  // every 2 s while the card is open.
  Timer { interval: 15000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
  Timer { interval: 2000; running: root.popupOpen; repeat: true; onTriggered: root.refresh() }

  // One change at a time, then look again.
  Process {
    id: changer
    stderr: StdioCollector { id: changeErr; waitForEnd: true }
    onExited: function(exitCode) {
      root.busy = false
      root.lastError = exitCode === 0 ? "" : root.plain(String(changeErr.text).trim().replace(/^sang: /, ""), 200)
      root.refresh()
    }
  }
  function change(args) {
    if (root.busy || changer.running) return
    root.busy = true
    root.lastError = ""
    root.confirmFunnel = false
    root.confirmRestart = false
    root.confirmClearPw = false
    root.kickArmed = ""
    root.removeFolderArmed = ""
    changer.command = [root.command].concat(args)
    changer.running = true
  }
  Process { id: runner }
  function run(args) { if (!runner.running) { runner.command = args; runner.running = true } }

  function setServer(on) { change([on ? "on" : "off"]) }
  function setTailnet(on) { change(["tailnet", on ? "on" : "off"]) }
  function setFunnel(on) {
    if (on && !root.confirmFunnel) { root.confirmFunnel = true; return }
    change(["funnel", on ? "on" : "off"])
  }
  function setSwitch(key, value) { change(["settings", key + "=" + value]) }
  function restartServer() {
    if (root.jobs.some(function(j) { return j.running }) && !root.confirmRestart) { root.confirmRestart = true; return }
    change(["restart"])
  }
  function kick(room, person) {
    var key = room + "/" + person.id
    if (root.kickArmed !== key) { root.kickArmed = key; return }
    change(["kick", room, String(person.id), "10"])
  }
  // Typed in a terminal: a bar card can't always take keys, and it never echoes there.
  function setPassword() {
    run(["omarchy-launch-floating-terminal-with-presentation", root.command + " password --prompt"])
    close()
  }
  function pickFolder() { change(["folder", "pick"]) }
  function removeFolder(id) {
    if (root.removeFolderArmed !== id) { root.removeFolderArmed = id; return }
    change(["folder", "remove", id])
  }
  function clearPassword() {
    if (!root.confirmClearPw) { root.confirmClearPw = true; return }
    change(["password", "--clear"])
  }
  function openSang(room) { run(room ? [root.command, "open", room] : [root.command, "open"]); close() }
  function openMpv(room) { run([root.command, "mpv", "--room", room]); close() }
  function openLogs() { run(["omarchy-launch-floating-terminal-with-presentation", root.command + " logs"]); close() }
  function copyLink(room) {
    run(room ? [root.command, "copy", room] : [root.command, "copy"])
    root.copiedId = room || "__root__"
    copiedTimer.restart()
  }
  function roomUrl(id) { return root.tailnetOn && root.shareUrl ? "/r/" + id : strings.t("now.thisPc") }

  function fromGlyph(from) { return from === "pc" ? "\u{F0379}" : from === "tailnet" ? "\u{F0318}" : from === "internet" ? "\u{F01E7}" : "\u{F06F3}" }

  // ---- Bar ----
  property bool popupOpen: false
  // The shell's IPC opens and closes the card too (a keybinding can call
  // `omarchy-shell shell toggle hardik88t.sang`).
  readonly property bool opened: popupOpen
  function open() { popupOpen = true; refresh() }
  function clearArmed() { confirmFunnel = false; confirmRestart = false; confirmClearPw = false; kickArmed = ""; removeFolderArmed = "" }
  function close() { popupOpen = false; clearArmed(); tab = "now" }
  readonly property string barLabel: root.serverOn && root.showCount && root.people > 0 ? Commons.I18n.formatNumber(root.people) : ""
  readonly property string markGap: "  "

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    hasVisualContent: true
    text: root.barLabel ? root.markGap + root.barLabel : ""
    fixedWidth: root.barLabel ? -1 : Style.bar.iconSlot
    dimmed: !root.serverOn && !root.busy
    active: root.funnel
    SangMark {
      id: mark
      size: Style.bar.iconSize + 5
      x: root.barLabel ? (button.width - labelWidth.width) / 2 + (gapWidth.width - width) / 2 : (button.width - width) / 2
      y: (button.height - height) / 2
      brand: root.serverOn
      color: button.foreground
      scale: button.pressScale
      SequentialAnimation on opacity {
        running: root.busy
        loops: Animation.Infinite
        onRunningChanged: if (!running) mark.opacity = 1
        NumberAnimation { to: 0.35; duration: Style.duration(500); easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: Style.duration(500); easing.type: Easing.InOutSine }
      }
    }
    // On the internet: a globe on the mark, in the alert color.
    Rectangle {
      visible: root.funnel
      width: Math.round(mark.size * 0.62)
      height: width
      radius: width / 2
      x: mark.x + mark.width - width * 0.7
      y: mark.y + mark.height - height * 0.75
      color: Commons.Color.background
      PlainLabel {
        anchors.centerIn: parent
        text: "\u{F01E7}"
        color: Commons.Color.urgent
        font.family: root.fontFamily
        font.pixelSize: Math.round(parent.width * 1.0)
        elide: Text.ElideNone
      }
    }
    TextMetrics { id: labelWidth; font.family: button.fontFamily; font.pixelSize: button.fontSize; text: button.text }
    TextMetrics { id: gapWidth; font.family: button.fontFamily; font.pixelSize: button.fontSize; text: root.markGap }
    tooltipText: {
      if (root.popupOpen) return ""
      var t = root.busy ? strings.t("tooltip.busy")
        : root.missing ? strings.t("tooltip.missing").arg(root.plain(root.command, 200))
        : !root.serverOn ? strings.t("tooltip.off")
        : root.funnel ? strings.t("tooltip.internet")
        : root.tailnetOn ? strings.t("tooltip.tailnet")
        : strings.t("tooltip.pc")
      if (root.serverOn) t += "\n" + (root.people ? strings.tn("tooltip.people", root.people).arg(root.people) : strings.t("tooltip.nobody"))
      t += "\n" + strings.t("tooltip.mouse")
      return root.lastError && !root.busy ? t + "\n" + strings.t("tooltip.error").arg(root.lastError) : t
    }
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) { if (root.serverOn) root.copyLink(root.rooms.length ? root.rooms[0].id : ""); return }
      root.popupOpen = !root.popupOpen
      if (root.popupOpen) root.refresh()
      else root.close()
    }
  }

  // ---- Card ----
  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(360))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    Flickable {
      anchors.fill: parent
      contentHeight: card.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

    Column {
      id: card
      width: parent.width
      spacing: Style.space(8)

      // Where Sang is, in one line, with a quick Open button when running.
      Item {
        width: parent.width
        implicitHeight: Math.max(headTitle.implicitHeight, headOpen.implicitHeight)
        PlainLabel {
          id: headTitle
          anchors.left: parent.left
          anchors.right: headOpen.visible ? headOpen.left : parent.right
          anchors.rightMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          leftPadding: Style.space(4)
          text: root.missing ? strings.t("card.missing") : !root.serverOn ? strings.t("card.off")
            : root.funnel ? strings.t("card.internet") : root.tailnetOn ? strings.t("card.tailnet") : strings.t("card.pc")
          color: root.funnel ? Commons.Color.urgent : root.cardText
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Btn {
          id: headOpen
          visible: root.serverOn
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          w: root
          icon: "\u{F03CC}"
          hint: strings.t("card.open")
          onClicked: root.openSang("")
        }
      }
      Row {
        id: tabs
        visible: root.serverOn
        width: parent.width
        spacing: Style.space(4)
        Repeater {
          model: [
            { key: "now", label: strings.t("tab.now") },
            { key: "rooms", label: root.connected.length ? strings.t("tab.roomsCount").arg(Commons.I18n.formatNumber(root.connected.length)) : strings.t("tab.rooms") },
            { key: "settings", label: strings.t("tab.settings") },
            { key: "library", label: root.jobs.length ? strings.t("tab.libraryBusy") : strings.t("tab.library") }
          ]
          delegate: Rectangle {
            id: tabBtn
            required property var modelData
            readonly property bool current: root.tab === modelData.key
            width: (tabs.width - tabs.spacing * 3) / 4
            height: tabLabel.implicitHeight + Style.space(10)
            radius: Style.space(7)
            color: current ? Util.alpha(root.accent, 0.2) : tabMouse.containsMouse ? Util.alpha(root.cardText, 0.1) : Util.alpha(root.cardText, 0.04)
            Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            PlainLabel {
              id: tabLabel
              anchors.centerIn: parent
              width: parent.width - Style.space(6)
              horizontalAlignment: Text.AlignHCenter
              text: tabBtn.modelData.label
              color: tabBtn.current ? root.accent : root.cardText
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: tabBtn.current
            }
            MouseArea {
              id: tabMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: { root.tab = tabBtn.modelData.key; root.clearArmed() }
            }
          }
        }
      }

      // ================================================================ Now
      Column {
        width: parent.width
        spacing: Style.space(8)
        visible: root.tab === "now" || !root.serverOn

        Column {
          width: parent.width
          spacing: Style.space(2)
          SwitchRow {
            w: root
            icon: "\u{F0425}"
            title: strings.t("now.live")
            sub: root.serverOn ? (root.people ? strings.tn("tooltip.people", root.people).arg(root.people) : strings.t("tooltip.nobody")) : strings.t("now.liveOff")
            on: root.serverOn
            enabledState: !root.busy && !root.missing
            onToggled: root.setServer(!root.serverOn)
          }
          SwitchRow {
            w: root
            visible: root.serverOn
            icon: "\u{F01E7}"
            title: strings.t("layer.funnel")
            sub: !root.tailscaleOn ? strings.t("layer.tailscaleOff") : root.funnel ? strings.t("now.funnelOn") : root.hasPassword ? strings.t("now.funnelOff") : strings.t("layer.funnelNeedsPw")
            on: root.funnel || root.confirmFunnel
            warn: true
            enabledState: !root.busy && root.tailscaleOn && (root.funnel || root.hasPassword) && !root.missing
            onToggled: root.confirmFunnel ? (root.confirmFunnel = false) : root.setFunnel(!root.funnel)
          }
          Btn {
            visible: root.serverOn && root.tailscaleOn && !root.hasPassword
            anchors.right: parent.right
            anchors.rightMargin: Style.space(4)
            w: root
            icon: "\u{F030B}"
            label: strings.t("pw.set")
            lit: true
            onClicked: root.setPassword()
          }
          // Before Funnel goes on: what it means.
          Column {
            width: parent.width
            visible: root.confirmFunnel
            spacing: Style.space(6)
            PlainLabel {
              width: parent.width
              leftPadding: Style.space(8)
              text: strings.t("funnel.warn")
              color: root.cardText
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.Wrap
              elide: Text.ElideNone
            }
            Row {
              anchors.right: parent.right
              spacing: Style.space(6)
              Btn { w: root; label: strings.t("common.cancel"); onClicked: root.confirmFunnel = false }
              Btn { w: root; icon: "\u{F01E7}"; label: strings.t("funnel.confirm"); lit: true; enabledState: !root.busy; onClicked: root.setFunnel(true) }
            }
          }
        }

        // Who's in.
        Column {
          width: parent.width
          spacing: Style.space(3)
          visible: root.serverOn
          PlainLabel { leftPadding: Style.space(8); text: strings.t("now.who"); color: root.cardDim; font.pixelSize: Style.font.bodySmall }
          PlainLabel {
            visible: root.connected.length === 0
            leftPadding: Style.space(8)
            text: strings.t("tooltip.nobody")
            color: root.cardDim
            font.pixelSize: Style.font.bodySmall
          }
          Repeater {
            model: root.connected.slice(0, 6)
            delegate: PlainLabel {
              required property var modelData
              width: card.width
              leftPadding: Style.space(8)
              text: root.fromGlyph(modelData.from) + "  " + modelData.name
                + (modelData.call ? "  \u{F0567}" : "") + (modelData.voice ? "  \u{F036C}" : "")
                + (root.rooms.length > 1 ? "   ·  " + modelData.room : "")
              color: root.cardText
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }
          PlainLabel {
            visible: root.connected.length > 6
            leftPadding: Style.space(8)
            text: strings.t("now.more").arg(Commons.I18n.formatNumber(root.connected.length - 6))
            color: root.accent
            font.pixelSize: Style.font.bodySmall
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tab = "rooms" }
          }
        }

        // Each room's link: copy it, or open it here.
        Column {
          width: parent.width
          spacing: Style.space(4)
          visible: root.serverOn
          PlainLabel { leftPadding: Style.space(8); text: strings.t("now.links"); color: root.cardDim; font.pixelSize: Style.font.bodySmall }
          Repeater {
            model: root.rooms.slice(0, 4)
            delegate: Item {
              id: linkRow
              required property var modelData
              width: card.width
              implicitHeight: Math.max(linkText.implicitHeight, linkBtns.implicitHeight)
              Column {
                id: linkText
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                anchors.right: linkBtns.left
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                PlainLabel {
                  width: parent.width
                  text: linkRow.modelData.name + (linkRow.modelData.people.length ? "  ·  " + Commons.I18n.formatNumber(linkRow.modelData.people.length) : "")
                  color: root.cardText
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                }
                PlainLabel {
                  width: parent.width
                  text: root.roomUrl(linkRow.modelData.id) + (linkRow.modelData.watching ? "  ·  " + linkRow.modelData.watching : "")
                  color: root.cardDim
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                }
              }
              Row {
                id: linkBtns
                anchors.right: parent.right
                anchors.rightMargin: Style.space(4)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)
                Btn {
                  w: root
                  icon: root.copiedId === linkRow.modelData.id ? "\u{F012C}" : "\u{F018F}"
                  label: root.copiedId === linkRow.modelData.id ? strings.t("now.copied") : strings.t("now.copy")
                  lit: root.copiedId === linkRow.modelData.id
                  onClicked: root.copyLink(linkRow.modelData.id)
                }
                Btn { w: root; icon: "\u{F03CC}"; hint: strings.t("card.open"); onClicked: root.openSang(linkRow.modelData.id) }
              }
            }
          }
          PlainLabel {
            visible: root.rooms.length > 4
            leftPadding: Style.space(8)
            text: strings.t("now.more").arg(Commons.I18n.formatNumber(root.rooms.length - 4))
            color: root.accent
            font.pixelSize: Style.font.bodySmall
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tab = "rooms" }
          }
          Row {
            visible: root.rooms.length === 0
            anchors.right: parent.right
            anchors.rightMargin: Style.space(4)
            spacing: Style.space(4)
            Btn { w: root; icon: "\u{F018F}"; label: strings.t("card.copy"); onClicked: root.copyLink("") }
            Btn { w: root; icon: "\u{F03CC}"; label: strings.t("card.open"); onClicked: root.openSang("") }
          }
        }
      }

      // ============================================================== Rooms
      Column {
        width: parent.width
        spacing: Style.space(4)
        visible: root.serverOn && root.tab === "rooms"
        PlainLabel {
          visible: root.rooms.length === 0
          leftPadding: Style.space(8)
          text: strings.t("card.noRooms")
          color: root.cardDim
          font.pixelSize: Style.font.bodySmall
        }
        Repeater {
          model: root.rooms
          delegate: Rectangle {
            id: roomBox
            required property var modelData
            width: card.width
            implicitHeight: roomCol.implicitHeight + Style.space(12)
            radius: Style.space(8)
            color: Util.alpha(root.cardText, 0.05)
            Column {
              id: roomCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(8)
              spacing: Style.space(2)
              Item {
                width: parent.width
                implicitHeight: Math.max(roomTitle.implicitHeight, roomActs.implicitHeight)
                PlainLabel {
                  id: roomTitle
                  anchors.left: parent.left
                  anchors.right: roomActs.left
                  anchors.rightMargin: Style.space(6)
                  anchors.verticalCenter: parent.verticalCenter
                  text: roomBox.modelData.name + (roomBox.modelData.locked ? "  \u{F033E}" : "")
                  color: root.cardText
                  font.family: root.fontFamily
                  font.bold: true
                }
                Row {
                  id: roomActs
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(4)
                  Btn { w: root; icon: root.copiedId === roomBox.modelData.id ? "\u{F012C}" : "\u{F018F}"; lit: root.copiedId === roomBox.modelData.id; hint: strings.t("now.copy"); onClicked: root.copyLink(roomBox.modelData.id) }
                  Btn { w: root; label: strings.t("room.mpv"); hint: "Watch in mpv"; onClicked: root.openMpv(roomBox.modelData.id) }
                  Btn { w: root; icon: "\u{F03CC}"; hint: strings.t("card.open"); onClicked: root.openSang(roomBox.modelData.id) }
                }
              }
              PlainLabel {
                width: parent.width
                text: roomBox.modelData.watching ? (roomBox.modelData.playing ? "\u{F040A}  " : "\u{F03E4}  ") + roomBox.modelData.watching : strings.t("room.nothing")
                color: root.cardDim
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Repeater {
                model: roomBox.modelData.people
                delegate: Item {
                  id: personRow
                  required property var modelData
                  readonly property bool armed: root.kickArmed === roomBox.modelData.id + "/" + modelData.id
                  width: roomCol.width
                  implicitHeight: Math.max(personName.implicitHeight, kickBtn.implicitHeight)
                  PlainLabel {
                    id: personName
                    anchors.left: parent.left
                    anchors.right: kickBtn.left
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.fromGlyph(personRow.modelData.from) + "  " + personRow.modelData.name
                      + (personRow.modelData.call ? "  \u{F0567}" : "") + (personRow.modelData.voice ? "  \u{F036C}" : "")
                    color: root.cardText
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                  Btn {
                    id: kickBtn
                    w: root
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: personRow.modelData.from !== "pc"
                    label: personRow.armed ? strings.t("room.kickSure") : strings.t("room.kick")
                    lit: personRow.armed
                    enabledState: !root.busy
                    onClicked: root.kick(roomBox.modelData.id, personRow.modelData)
                  }
                }
              }
            }
          }
        }
      }

      // =========================================================== Settings
      Column {
        width: parent.width
        spacing: Style.space(8)
        visible: root.serverOn && root.tab === "settings"
        SwitchRow {
          w: root
          icon: "\u{F0318}"
          title: strings.t("layer.tailnet")
          sub: root.tailscaleOn ? strings.t("layer.tailnetSub") : strings.t("layer.tailscaleOff")
          on: root.tailnetOn
          enabledState: !root.busy && root.tailscaleOn && !root.missing
          onToggled: root.setTailnet(!root.tailnetOn)
        }
        // The one password, over everything but this PC.
        Item {
          width: parent.width
          implicitHeight: Math.max(pwText.implicitHeight, pwBtns.implicitHeight)
          Column {
            id: pwText
            anchors.left: parent.left
            anchors.right: pwBtns.left
            anchors.leftMargin: Style.space(8)
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            PlainLabel {
              width: parent.width
              leftPadding: Style.space(28)
              text: root.hasPassword ? strings.t("pw.on") : strings.t("pw.off")
              color: root.hasPassword ? root.cardText : Commons.Color.urgent
              PlainLabel { text: root.hasPassword ? "\u{F033E}" : "\u{F0FC6}"; color: root.hasPassword ? root.accent : Commons.Color.urgent; font.family: root.fontFamily; elide: Text.ElideNone }
            }
            PlainLabel {
              width: parent.width
              leftPadding: Style.space(28)
              text: root.hasPassword ? (root.switches.trustTailnet ? strings.t("pw.onSubTrusted") : strings.t("pw.onSub")) : strings.t("pw.offSub")
              color: root.cardDim
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.Wrap
              elide: Text.ElideNone
            }
          }
          Row {
            id: pwBtns
            anchors.right: parent.right
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)
            Btn { w: root; icon: "\u{F030B}"; label: root.hasPassword ? strings.t("pw.change") : strings.t("pw.set"); lit: !root.hasPassword; onClicked: root.setPassword() }
            Btn { w: root; visible: root.hasPassword && !root.funnel; label: root.confirmClearPw ? strings.t("common.sure") : strings.t("pw.remove"); lit: root.confirmClearPw; enabledState: !root.busy; onClicked: root.clearPassword() }
          }
        }
        Rectangle { width: parent.width; height: 1; color: Util.alpha(root.cardText, 0.12) }
        // What every room may do. People turn their own camera and mic on and
        // off in Sang; these say whether they can at all.
        Column {
          width: parent.width
          spacing: Style.space(2)
          PlainLabel { leftPadding: Style.space(8); text: strings.t("card.switches"); color: root.cardDim; font.pixelSize: Style.font.bodySmall }
          Repeater {
            model: [
              { key: "videoCalls", icon: "\u{F0567}" },
              { key: "voiceChat", icon: "\u{F036C}" },
              { key: "chat", icon: "\u{F0369}" },
              { key: "uploads", icon: "\u{F0552}" },
              { key: "guests", icon: "\u{F01E7}" },
              { key: "trustTailnet", icon: "\u{F0318}" }
            ]
            delegate: SwitchRow {
              required property var modelData
              w: root
              icon: modelData.icon
              title: strings.t("sw." + modelData.key)
              on: root.switches[modelData.key] === true
              enabledState: !root.busy
              onToggled: root.setSwitch(modelData.key, !(root.switches[modelData.key] === true))
            }
          }
          // Numbers: room size and how many can be on camera.
          Repeater {
            model: [
              { key: "maxPeople", icon: "\u{F0849}", min: 2, max: 50 },
              { key: "callMax", icon: "\u{F0567}", min: 2, max: 8 }
            ]
            delegate: Item {
              id: numRow
              required property var modelData
              readonly property int value: root.switches[modelData.key] || modelData.min
              width: card.width
              implicitHeight: Math.max(numText.implicitHeight, numBtns.implicitHeight) + Style.space(8)
              PlainLabel {
                id: numText
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                anchors.right: numBtns.left
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: Style.space(28)
                text: strings.t("num." + numRow.modelData.key)
                color: root.cardText
                PlainLabel { text: numRow.modelData.icon; color: root.cardDim; font.family: root.fontFamily; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone }
              }
              Row {
                id: numBtns
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(6)
                Btn { w: root; icon: "\u{F0374}"; enabledState: !root.busy && numRow.value > numRow.modelData.min; onClicked: root.setSwitch(numRow.modelData.key, numRow.value - 1) }
                PlainLabel {
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.space(24)
                  horizontalAlignment: Text.AlignHCenter
                  text: Commons.I18n.formatNumber(numRow.value)
                  color: root.cardText
                  font.bold: true
                }
                Btn { w: root; icon: "\u{F0415}"; enabledState: !root.busy && numRow.value < numRow.modelData.max; onClicked: root.setSwitch(numRow.modelData.key, numRow.value + 1) }
              }
            }
          }
        }
        PlainLabel {
          width: parent.width
          visible: root.confirmRestart
          text: strings.t("card.restartWarn")
          color: Commons.Color.urgent
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.Wrap
          elide: Text.ElideNone
        }
        Btn {
          anchors.right: parent.right
          anchors.rightMargin: Style.space(8)
          w: root
          icon: "\u{F0709}"
          label: root.confirmRestart ? strings.t("card.restartSure") : strings.t("card.restart")
          lit: root.confirmRestart
          enabledState: !root.busy
          onClicked: root.restartServer()
        }
      }

      // ============================================================ Library
      Column {
        width: parent.width
        spacing: Style.space(8)
        visible: root.serverOn && root.tab === "library"
        // The library: only folders chosen here are ever served.
        Column {
          width: parent.width
          spacing: Style.space(2)
          PlainLabel { leftPadding: Style.space(8); text: strings.t("card.folders"); color: root.cardDim; font.pixelSize: Style.font.bodySmall }
          Repeater {
            model: root.folders
            delegate: Item {
              id: folderRow
              required property var modelData
              width: card.width
              implicitHeight: Math.max(folderText.implicitHeight, folderBtn.implicitHeight) + Style.space(4)
              Column {
                id: folderText
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                anchors.right: folderBtn.left
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                PlainLabel {
                  width: parent.width
                  text: "\u{F024B}  " + folderRow.modelData.name + (folderRow.modelData.kind === "main" ? "  ·  " + strings.t("folder.main") : folderRow.modelData.kind === "converted" ? "  ·  " + strings.t("folder.converted") : "")
                  color: root.cardText
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
                PlainLabel {
                  width: parent.width
                  text: folderRow.modelData.dir
                  color: root.cardDim
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideMiddle
                }
              }
              Btn {
                id: folderBtn
                w: root
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: folderRow.modelData.kind === "added"
                icon: root.removeFolderArmed === folderRow.modelData.id ? "" : "\u{F0156}"
                label: root.removeFolderArmed === folderRow.modelData.id ? strings.t("common.sure") : ""
                lit: root.removeFolderArmed === folderRow.modelData.id
                hint: strings.t("pw.remove")
                enabledState: !root.busy
                onClicked: root.removeFolder(folderRow.modelData.id)
              }
            }
          }
          Btn {
            anchors.right: parent.right
            anchors.rightMargin: Style.space(8)
            w: root
            icon: "\u{F0257}"
            label: strings.t("folder.add")
            enabledState: !root.busy
            onClicked: root.pickFolder()
          }
        }
        // Conversions, running first.
        Column {
          width: parent.width
          spacing: Style.space(4)
          visible: root.jobs.length > 0
          Repeater {
            model: root.jobs.slice(0, 3)
            delegate: Column {
              required property var modelData
              width: card.width
              spacing: Style.space(3)
              PlainLabel {
                width: parent.width
                leftPadding: Style.space(8)
                text: "\u{F04E6}  " + (modelData.running ? strings.t("convert.running").arg(modelData.name).arg(Commons.I18n.formatNumber(Math.floor(modelData.pct)))
                  : strings.t("convert.waiting").arg(modelData.name))
                color: modelData.running ? root.cardText : root.cardDim
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Rectangle {
                visible: modelData.running
                x: Style.space(8)
                width: parent.width - Style.space(16)
                height: 3
                radius: 2
                color: Util.alpha(root.cardText, 0.14)
                Rectangle {
                  width: parent.width * Math.max(0.03, Math.min(1, modelData.pct / 100))
                  height: parent.height
                  radius: 2
                  color: root.accent
                }
              }
            }
          }
          PlainLabel {
            visible: root.jobs.length > 3
            leftPadding: Style.space(8)
            text: strings.t("convert.more").arg(Commons.I18n.formatNumber(root.jobs.length - 3))
            color: root.cardDim
            font.pixelSize: Style.font.bodySmall
          }
        }
      }

      Column {
        width: parent.width
        visible: root.lastError !== ""
        spacing: Style.space(4)
        PlainLabel {
          width: parent.width
          leftPadding: Style.space(8)
          text: root.lastError
          color: Commons.Color.urgent
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.Wrap
          elide: Text.ElideNone
        }
        Row {
          anchors.right: parent.right
          anchors.rightMargin: Style.space(8)
          spacing: Style.space(6)
          Btn { w: root; label: strings.t("common.logs"); onClicked: root.openLogs() }
          Btn { w: root; label: strings.t("common.dismiss"); onClicked: root.lastError = "" }
        }
      }
    }
    }
  }
}
