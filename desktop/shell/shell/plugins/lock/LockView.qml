import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../status" as Status

Item {
  id: root

  property string backgroundPath: ""
  property string videoPosterPath: ""
  property int backgroundVersion: 0
  property bool fingerprintConfigured: false
  property bool fingerprintUnavailable: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property int failedAttempts: 0
  property bool inputEnabled: true
  property bool loadBackground: true
  property string passwordText: ""
  // Stay Awake, for the status cluster (the shell's idle service knows it).
  property bool stayAwake: false
  property bool focusMode: false
  property bool syncingPasswordText: false

  readonly property bool touchPin: Quickshell.env("OMARCHY_TOUCH_MODE") === "1"
  readonly property string placeholderText: Commons.I18n.t("lock.enterPassword")
  readonly property int fieldWidth: Math.min(Style.space(phone ? 306 : 372), Math.max(1, width - 48))
  readonly property int fieldHeight: touchPin ? 0 : Style.space(phone ? 52 : 60)
  readonly property int outlineThickness: 3
  readonly property int fieldFontSize: Style.space(phone ? 16 : 18)
  readonly property int passwordDotFontSize: Math.round(Style.font.heading * 1.33)
  readonly property int passwordDotLetterSpacing: Math.round(Style.font.heading * 0.19)
  // Space to keep clear on each side of the field for the fingerprint icon
  // (icon width plus a gap) so the centered dots never run under it.
  readonly property real fingerprintReserve: fingerprintConfigured ? Math.round(fingerprintIcon.implicitWidth + 12) : 0
  // Shrink the dots to fit once the password outgrows the field, so every
  // keystroke stays visible — otherwise long passwords clip with no feedback.
  readonly property real passwordDotScale: dotMetrics.advanceWidth > 0
    ? Math.min(1, (passwordInput.width - 4) / dotMetrics.advanceWidth)
    : 1
  readonly property bool showPasswordCursor: inputEnabled && !authenticatingPassword && failureMessage.length === 0
  readonly property bool errorState: failureMessage.length > 0
  readonly property var inputBorderSpec: errorState
    ? Border.surfaceSpec("lock", "border-error", Commons.Color.lock.borderError, root.outlineThickness, "border-alpha")
    : Border.surfaceSpec("lock", "border-active", Commons.Color.lock.borderActive, root.outlineThickness, "border-alpha")

  // Layout (expose.pen, "Lock — PIN"): the clock above the PIN, or beside
  // it in landscape; a phone's own sizes. Points, scaled like the shell.
  readonly property bool phone: Math.min(width, height) < 600
  readonly property bool landscape: width > height
  // A tall phone held upright (twice as tall as wide or more: the notched
  // iPhones) has height to spare: slightly larger keys, a wider gap above
  // them, and the PIN lower, within the thumb's reach, while the clock keeps
  // its place ("Lock — PIN (iPhone XR)"). Shorter phones keep their layout.
  readonly property bool tallPhone: phone && !landscape && height >= 2 * width
  readonly property var metrics: tallPhone
    ? { lockIcon: 14, time: 60, date: 13, slot: 12, slotGap: 14, slotRow: 24, message: 28, gap: 12,
        keyWidth: 76, keyHeight: 52, keyGap: 8, keyColumnGap: 16, digit: 25, backspace: 23, failure: 13, between: 68, stack: 48, lower: 68 }
    : phone
    ? { lockIcon: 14, time: 60, date: 13, slot: 12, slotGap: 14, slotRow: 24, message: 28, gap: 12,
        keyWidth: 72, keyHeight: landscape ? 44 : 48, keyGap: 8, keyColumnGap: 16, digit: 24, backspace: 22, failure: 13, between: landscape ? 48 : 32, stack: landscape ? 24 : 32, lower: 0 }
    : { lockIcon: 16, time: landscape ? 90 : 96, date: 16, slot: 12, slotGap: 14, slotRow: 24, message: 40, gap: 16,
        keyWidth: 80, keyHeight: 56, keyGap: 10, keyColumnGap: 20, digit: 26, backspace: 24, failure: 15, between: landscape ? 160 : 48, stack: 48, lower: 0 }
  function pt(name) { return Style.space(root.metrics[name]) }
  readonly property bool pinBusy: !root.inputEnabled || root.authenticatingPassword
  // atomOS: unlocking looks like Tokyo Night's unlock screen, in atomOS's
  // name: a navy card with the name in green pixel letters, the keys and
  // slots in Tokyo Night's lavender, whatever the theme (Settings ›
  // Appearance no longer offers other unlock looks).
  readonly property color tnNavy: "#1a1b26"
  readonly property color tnText: "#c0caf5"
  readonly property color tnLavender: "#a9b1d6"
  readonly property color tnGreen: "#9ece6a"
  readonly property color tnRed: "#f7768e"
  // "atomOS" in 5 x 7 pixel letters, drawn square by square ("1" = lit).
  readonly property var wordmark: [
    "00000 00000 00000 00000 01110 01111",
    "00000 01000 00000 00000 10001 10000",
    "01110 11110 01110 11010 10001 10000",
    "00001 01000 10001 10101 10001 01110",
    "01111 01000 10001 10101 10001 00001",
    "10001 01001 10001 10101 10001 00001",
    "01111 00110 01110 10101 01110 11110"
  ]
  // A wrong PIN is drawn in red (Tokyo Night's, as the unlock card is).
  readonly property color failureColor: tnRed
  // A soft shadow in the theme's background under the clock, the slots and
  // the failure: readable on any wallpaper without darkening all of it. The
  // GPU draws it; software rendering goes without.
  readonly property bool gpu: Quickshell.env("QT_QUICK_BACKEND") !== "software"
  // A soft dark shadow (the theme background at 80 %, about 8 px of blur,
  // 1 px down): text stays readable over busy parts of the wallpaper.
  component Shade: MultiEffect {
    shadowEnabled: true
    shadowColor: Commons.Color.background
    shadowOpacity: 0.8
    shadowBlur: 1.0
    blurMax: Style.space(8)
    shadowHorizontalOffset: 0
    shadowVerticalOffset: Style.space(1)
    autoPaddingEnabled: true
  }

  property date now: new Date()
  readonly property bool clockShowsSeconds: TimeFormat.time.indexOf("s") >= 0
  Timer {
    interval: root.clockShowsSeconds ? 1000 : Math.max(1000, 60050 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()))
    repeat: true
    running: root.visible
    triggeredOnStart: true
    onTriggered: root.now = new Date()
  }

  // A video wallpaper shows its still poster: nothing plays behind the lock.
  readonly property bool video: Util.isVideoPath(root.backgroundPath)
  // Orchard: lets the greeter appear with its wallpaper drawn (greeter/shell.qml).
  readonly property bool backgroundDrawn: !root.loadBackground || wallpaper.ready || wallpaper.failed

  signal submitPassword(string password)
  signal passwordTextEdited(string password)
  signal clearFailureRequested()
  signal wakeRequested()

  function forcePasswordFocus() {
    passwordInput.forceActiveFocus()
  }

  function clearPassword() {
    passwordTextEdited("")
  }

  // Only the surface receiving user input submits. Mirrored lock surfaces
  // share passwordText, but must not each submit when that binding changes.
  function editPin(value) {
    if (!inputEnabled || authenticatingPassword) return
    var pin = String(value).replace(/[^0-9]/g, "").slice(0, 6)
    passwordTextEdited(pin)
    syncPasswordText()
    if (pin.length === 6) {
      passwordTextEdited("")
      submitPassword(pin)
    }
  }

  // Waking a DPMS-blanked display can stall the compositor for seconds while
  // the monitor modesets, so the wake key's release arrives late and client-side
  // key repeat floods the field with that character. A held key has no business
  // typing a password; only holding Backspace/Delete to clear stays useful.
  function dropsAutoRepeat(key) {
    return key !== Qt.Key_Backspace && key !== Qt.Key_Delete
  }

  function syncPasswordText() {
    if (passwordInput.text === passwordText) return
    syncingPasswordText = true
    passwordInput.text = passwordText
    syncingPasswordText = false
  }

  // The field loses focus while a password is checked (it is disabled then),
  // and forcing focus onto it would not stick until the check ends.
  function restorePasswordFocus() {
    if (inputEnabled && passwordInput.enabled && !passwordInput.activeFocus) forcePasswordFocus()
  }

  onPasswordTextChanged: syncPasswordText()
  onInputEnabledChanged: {
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  // A VT switch, which the NVIDIA driver forces around every suspend, takes the
  // keyboard away and Qt drops the field's focus with it. Nothing gives it back
  // when the keyboard returns, so typing went nowhere until the field was clicked.
  Window.onActiveFocusItemChanged: Qt.callLater(restorePasswordFocus)
  Component.onCompleted: {
    syncPasswordText()
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  // Measures the masked password at full size; passwordDotScale compares this
  // against the field width to decide how far the dots must shrink to fit.
  TextMetrics {
    id: dotMetrics
    font.family: Style.font.family
    font.pixelSize: root.passwordDotFontSize
    font.letterSpacing: root.passwordDotLetterSpacing
    text: "●".repeat(passwordInput.text.length)
  }

  Rectangle {
    anchors.fill: parent
    color: Commons.Color.background

    BackgroundMedia {
      id: wallpaper
      objectName: "lockWallpaper"
      anchors.fill: parent
      path: root.loadBackground ? (root.video ? root.videoPosterPath : root.backgroundPath) : ""
      version: root.backgroundVersion
      // Decode only once sized, at the lock's own size: an unsized first
      // request decoded the file at its native resolution, then again once
      // sized. That size is what the lock service keeps decoded ahead of the
      // lock, so the first frame has the wallpaper.
      cached: true
      constrainDecode: true
      decodeSize: Qt.size(width, height)
    }

    // atomOS: the lock-screen website. asjunx-web renders it off screen
    // into $XDG_RUNTIME_DIR/asjunx/lock.png (once a second while this view is
    // up, every 20 s otherwise; /usr/libexec/asjunx-web). Two images take
    // turns: the next frame decodes in the hidden one and only replaces the
    // shown one once ready, so the page never flickers back to the theme
    // wallpaper between frames. With no frames (offline, turned off) the
    // theme wallpaper above stays.
    Item {
      id: webLock
      anchors.fill: parent
      readonly property string framePath: Quickshell.env("XDG_RUNTIME_DIR") + "/asjunx/lock.png"
      readonly property bool wanted: root.loadBackground && root.visible
      property int frame: 0
      property int front: 0
      readonly property bool showing: (front === 0 ? webFrameA : webFrameB).status === Image.Ready

      function nextFrame() {
        frame += 1
        var back = front === 0 ? webFrameB : webFrameA
        back.source = "file://" + framePath + "?f=" + frame
      }
      function swapIfReady(image, index) {
        if (image.status === Image.Ready && index !== front) front = index
      }

      Image {
        id: webFrameA
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: webLock.front === 0 && status === Image.Ready
        onStatusChanged: webLock.swapIfReady(webFrameA, 0)
      }
      Image {
        id: webFrameB
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: webLock.front === 1 && status === Image.Ready
        onStatusChanged: webLock.swapIfReady(webFrameB, 1)
      }
      Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: webLock.wanted
        onTriggered: webLock.nextFrame()
      }
      // Tells asjunx-web to render at full rate while the lock is up.
      Process {
        id: webLockMarker
        command: ["sh", "-c", webLock.wanted
          ? 'mkdir -p "$XDG_RUNTIME_DIR/asjunx" && touch "$XDG_RUNTIME_DIR/asjunx/lock-active"'
          : 'rm -f "$XDG_RUNTIME_DIR/asjunx/lock-active"']
      }
      onWantedChanged: webLockMarker.running = true
      Component.onCompleted: if (wanted) webLockMarker.running = true
      Component.onDestruction: Quickshell.execDetached(["sh", "-c", 'rm -f "$XDG_RUNTIME_DIR/asjunx/lock-active"'])
    }

    // One even scrim over the whole wallpaper: the theme's lock.scrim (its
    // background at 70 %). A gradient was tried and rejected. On a dark
    // theme the colour is taken almost to black: it darkens the wallpaper
    // and keeps its colours, where the background itself (Tokyo Night's
    // navy, say) turned warm wallpapers a muddy grey-purple.
    Rectangle {
      anchors.fill: parent
      readonly property color scrim: Commons.Color.lock.scrim
      readonly property bool darkTheme: (0.2126 * scrim.r + 0.7152 * scrim.g + 0.0722 * scrim.b) < 0.5
      color: darkTheme ? Qt.rgba(scrim.r * 0.42, scrim.g * 0.42, scrim.b * 0.42, scrim.a) : scrim
      // atomOS: lighter over a website, which is the point of the lock;
      // the clock and PIN keep their shadows for contrast.
      opacity: webLock.showing ? 0.6 : 1
    }

    // The status bar's right-hand cluster only: no logo (the launcher is not
    // reachable while locked) and no clock (the big one shows the time).
    Status.StatusCluster {
      // Centred in the status bar's 24-point band.
      y: Math.round((Style.space(24) - height) / 2)
      anchors.right: parent.right
      anchors.rightMargin: Style.space(root.phone ? 12 : 16)
      stayAwake: root.stayAwake
      focusMode: root.focusMode
      color: Commons.Color.lock.text
    }

    MouseArea {
      anchors.fill: parent
      // Creating a lock surface can synthesize a pointer movement. On a tablet
      // that is not a wake gesture and must not undo Power's immediate blank.
      hoverEnabled: !root.touchPin
      onClicked: { root.wakeRequested(); root.forcePasswordFocus() }
      onPositionChanged: if (!root.touchPin) root.wakeRequested()
    }

    // Below the status bar's height, the clock and the PIN, centred; scaled
    // down only where a screen is too small for them (a phone on its side).
    Item {
      id: content
      anchors.fill: parent
      // `lower` moves the centred group down by half its value.
      anchors.topMargin: Style.space(24) + root.pt("lower")
      anchors.bottomMargin: Style.space(root.phone ? 16 : 24)
      anchors.leftMargin: Style.space(root.phone ? 16 : 24)
      anchors.rightMargin: anchors.leftMargin

      Grid {
        id: layout
        anchors.centerIn: parent
        columns: root.landscape && clockBlock.visible ? 2 : 1
        rowSpacing: root.pt("between")
        columnSpacing: root.pt("between")
        verticalItemAlignment: Grid.AlignVCenter
        horizontalItemAlignment: root.landscape ? Grid.AlignLeft : Grid.AlignHCenter
        scale: Math.min(1, content.width / Math.max(1, implicitWidth), content.height / Math.max(1, implicitHeight))

        // ------------------------------------------------------ clock
        Column {
          id: clockBlock
          // atomOS: over a website the page shows the time itself, so the
          // lock shows only the PIN.
          visible: !webLock.showing
          layer.enabled: root.gpu
          layer.effect: Shade {}
          spacing: Style.space(6)
          // x, not an anchor: an anchor let go on rotation keeps its place.

          Text {
            x: root.landscape ? 0 : (parent.width - width) / 2
            text: "󰍁"
            color: Commons.Color.lock.text
            font.family: Style.font.family
            font.pixelSize: root.pt("lockIcon")
          }
          Text {
            id: clockTime
            x: root.landscape ? 0 : (parent.width - width) / 2
            textFormat: Text.PlainText
            text: Qt.formatTime(root.now, TimeFormat.time)
            color: Commons.Color.lock.text
            font.family: Style.font.family
            font.pixelSize: root.pt("time")
            font.bold: true
            lineHeight: 0.92
          }
          Text {
            x: root.landscape ? 0 : (parent.width - width) / 2
            textFormat: Text.PlainText
            text: Qt.locale().toString(root.now, "dddd, d MMMM")
            color: Commons.Color.lock.text
            font.family: Style.font.family
            font.pixelSize: root.pt("date")
          }
        }

        // -------------------------------------------------------- PIN
        // The unlock card: Tokyo Night's navy behind the name and the PIN.
        Item {
          id: unlockCard
          width: pinBlock.width + root.pt("gap") * 4
          height: unlockColumn.height + root.pt("gap") * 3
          Rectangle {
            anchors.fill: parent
            radius: Style.cornerRadius
            color: Qt.rgba(root.tnNavy.r, root.tnNavy.g, root.tnNavy.b, 0.94)
            border.width: Math.max(1, Style.space(2))
            border.color: root.tnLavender
          }
          Column {
            id: unlockColumn
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.pt("gap") * 1.5
            spacing: root.pt("gap")

            // atomOS in green pixel letters.
            Column {
              id: mark
              anchors.horizontalCenter: parent.horizontalCenter
              readonly property real px: Math.max(3, Math.round(pinBlock.width / 46))
              Repeater {
                model: root.wordmark
                Row {
                  required property string modelData
                  Repeater {
                    model: parent.modelData.split("")
                    Rectangle {
                      required property string modelData
                      width: mark.px; height: mark.px
                      color: modelData === "1" ? root.tnGreen : "transparent"
                    }
                  }
                }
              }
            }

          Column {
            id: pinBlock
            width: root.touchPin ? keypad.width : root.fieldWidth
            // With the keypad, the failure line is the space between slots and
            // keys; the field in password mode keeps its gap.
            spacing: root.touchPin ? 0 : root.pt("gap")

            // The slots and failure (entry, below).
            Item {
              id: pinEntry
              width: parent.width
              height: entry.height
            }

            // Password mode: the field, restyled to the keys' surface.
            BorderSurface {
              id: inputField
              width: root.fieldWidth
              height: root.fieldHeight
              anchors.horizontalCenter: parent.horizontalCenter
              color: root.touchPin ? "transparent" : Commons.Color.lock.background
              borderSpec: root.touchPin ? Border.none() : root.inputBorderSpec
              radius: Style.cornerRadius
              clip: true
              opacity: root.touchPin ? 0 : 1

              TextInput {
                id: passwordInput
                anchors.fill: parent
                anchors.topMargin: inputField.borderTop
                // Reserve the fingerprint icon's width on both sides so the centered
                // dots stay symmetric and never slide under the icon as they grow.
                anchors.rightMargin: inputField.borderRight + 18 + root.fingerprintReserve
                anchors.bottomMargin: inputField.borderBottom
                anchors.leftMargin: inputField.borderLeft + 18 + root.fingerprintReserve
                verticalAlignment: TextInput.AlignVCenter
                horizontalAlignment: TextInput.AlignHCenter
                activeFocusOnPress: true
                clip: true
                enabled: root.inputEnabled && !root.authenticatingPassword
                readOnly: root.authenticatingPassword
                maximumLength: root.touchPin ? 6 : 32767
                inputMethodHints: root.touchPin ? Qt.ImhDigitsOnly | Qt.ImhNoPredictiveText | Qt.ImhSensitiveData : Qt.ImhSensitiveData
                echoMode: TextInput.Password
                passwordCharacter: "●"
                passwordMaskDelay: 0
                color: Commons.Color.lock.text
                selectionColor: Commons.Color.lock.selection
                selectedTextColor: Commons.Color.lock.text
                font.family: Style.font.family
                font.pixelSize: text.length > 0 ? Math.max(1, Math.floor(root.passwordDotFontSize * root.passwordDotScale)) : root.fieldFontSize
                font.letterSpacing: text.length > 0 ? root.passwordDotLetterSpacing * root.passwordDotScale : 0
                cursorVisible: activeFocus && root.showPasswordCursor && text.length > 0
                cursorDelegate: Rectangle {
                  width: 2
                  color: Commons.Color.accent
                  visible: passwordInput.cursorVisible
                }

                onTextChanged: {
                  if (!root.syncingPasswordText) {
                    if (root.touchPin) root.editPin(text)
                    else root.passwordTextEdited(text)
                  }
                  if (text.length > 0) {
                    root.wakeRequested()
                  }
                  if (text.length > 0 && root.failureMessage.length > 0) root.clearFailureRequested()
                }

                onAccepted: {
                  if (root.touchPin) return
                  var submitted = root.passwordText
                  root.passwordTextEdited("")
                  if (submitted.length > 0) root.submitPassword(submitted)
                }

                Keys.onPressed: function(event) {
                  // A held key is one press. Its repeats are not new activity: a key
                  // whose release went missing would otherwise keep the screen awake
                  // and the shell busy until something moved keyboard focus.
                  if (!event.isAutoRepeat) root.wakeRequested()
                  if (event.isAutoRepeat && root.dropsAutoRepeat(event.key)) {
                    event.accepted = true
                    return
                  }
                  if (event.key === Qt.Key_Escape || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_U)) {
                    root.passwordTextEdited("")
                    event.accepted = true
                  }
                }
              }

              Text {
                textFormat: Text.PlainText
                anchors.fill: passwordInput
                text: root.authenticatingPassword ? Commons.I18n.t("lock.checking") : root.placeholderText
                visible: !root.touchPin && passwordInput.text.length === 0
                color: Commons.Color.lock.placeholder
                font.family: Style.font.family
                font.pixelSize: root.fieldFontSize
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
              }

              // Fingerprint hint pinned inside the field's right edge when a sensor is
              // enrolled, so the user knows they can touch to unlock instead of typing.
              // Matches hyprlock, which draws its fingerprint icon in the same spot.
              // A reader the shell cannot reach crosses out rather than disappears, so
              // it stops inviting touches that can never unlock.
              Text {
                id: fingerprintIcon
                objectName: "fingerprintIndicator"
                textFormat: Text.PlainText
                anchors.right: parent.right
                anchors.rightMargin: inputField.borderRight + 18
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.touchPin && root.fingerprintConfigured
                text: root.fingerprintUnavailable ? "󰺱" : "󰈷"
                color: root.fingerprintUnavailable ? Commons.Color.lock.textError : Commons.Color.lock.placeholder
                font.family: Style.font.family
                font.pixelSize: Math.round(root.fieldFontSize * 1.1)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
              }
            }

            // The shell's own keypad: the on-screen keyboard is not used here.
            Grid {
              id: keypad
              visible: root.touchPin
              layer.enabled: root.gpu
              layer.effect: Shade {}
              columns: 3
              rowSpacing: root.pt("keyGap")
              columnSpacing: root.pt("keyColumnGap")
              Repeater {
                model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"]
                // A bare digit in a full cell, nothing drawn around it at rest;
                // pressed, a faint square behind it. Backspace the same.
                Item {
                  id: pinKey
                  required property string modelData
                  readonly property bool backspaceKey: modelData === "⌫"
                  width: root.pt("keyWidth")
                  height: root.pt("keyHeight")
                  opacity: modelData === "" ? 0 : (root.pinBusy ? 0.55 : 1)

                  Rectangle {
                    anchors.fill: parent
                    radius: Style.cornerRadius
                    visible: pinMouse.pressed
                    color: Util.alpha(root.tnText, 0.12)
                  }
                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: pinKey.backspaceKey ? "󰭜" : pinKey.modelData
                    color: Commons.Color.lock.text
                    font.family: Style.font.family
                    font.pixelSize: pinKey.backspaceKey ? root.pt("backspace") : root.pt("digit")
                  }
                  MouseArea {
                    id: pinMouse
                    anchors.fill: parent
                    enabled: pinKey.modelData !== "" && !root.pinBusy
                    onClicked: {
                      root.wakeRequested()
                      if (pinKey.backspaceKey) root.editPin(root.passwordText.slice(0, -1))
                      else if (root.passwordText.length < 6) {
                        root.clearFailureRequested()
                        root.editPin(root.passwordText + pinKey.modelData)
                      }
                      root.forcePasswordFocus()
                    }
                  }
                }
              }
            }
          }
          }
        }
      }

      // Slots and failure, above the keys.
      Column {
        id: entry
        parent: pinEntry
        width: pinBlock.width

        // Six slots, filled as digits come; outlined in red after a miss.
        Item {
          visible: root.touchPin
          width: parent.width
          height: root.pt("slotRow")
          layer.enabled: root.gpu
          layer.effect: Shade {}
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.pt("slotGap")
            Repeater {
              model: 6
              Rectangle {
                required property int index
                // The PIN itself is cleared on submit; its slots stay filled
                // until the check finishes.
                readonly property bool filled: !root.errorState && (root.authenticatingPassword || index < root.passwordText.length)
                width: root.pt("slot")
                height: width
                radius: Math.min(Style.cornerRadius, width / 2)
                // Empty: a faint dark fill behind the outline, for busy wallpapers.
                color: filled ? root.tnLavender : "transparent"
                border.width: filled ? 0 : Math.max(1, Style.space(1.5))
                border.color: root.errorState ? root.failureColor : root.tnLavender
              }
            }
          }
        }

        // The failure, between the slots and the keys (above the field in
        // password mode). Its space is kept when empty, so nothing moves.
        Text {
          id: failureLine
          objectName: "lockFailure"
          layer.enabled: root.gpu && text.length > 0
          layer.effect: Shade {}
          width: parent.width
          // Above the keys, the line is the gap to them: as wide as the one
          // from the date to the slots, so the screen is balanced without a
          // failure, and one appears inside it without moving anything.
          height: root.touchPin ? root.pt("stack") : root.pt("message")
          textFormat: Text.PlainText
          text: root.errorState ? root.failureMessage
            : (root.fingerprintConfigured && root.fingerprintUnavailable && !root.touchPin ? Commons.I18n.t("lock.fingerprintUnavailable") : "")
          color: root.failureColor
          font.family: Style.font.family
          font.pixelSize: root.pt("failure")
          font.bold: true
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
          wrapMode: Text.Wrap
          maximumLineCount: 2
          elide: Text.ElideRight
        }
      }
    }
  }
}
