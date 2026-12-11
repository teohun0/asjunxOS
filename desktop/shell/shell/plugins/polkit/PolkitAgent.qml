import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "PolkitModel.js" as PolkitModel

Item {
  id: root

  property string fontFamily: Style.font.menuFamily
  // Bound to the central [polkit] section in shell.toml via Commons.Color.qml.
  property color accent: Commons.Color.polkit.accent
  property color background: Commons.Color.polkit.background
  property color foreground: Commons.Color.polkit.text
  property color border: Commons.Color.polkit.border
  property color borderError: Commons.Color.polkit.borderError
  property var borderSpec: Border.surfaceSpec("polkit", errorFlash ? "border-error" : "border", errorFlash ? borderError : border, Math.max(1, Style.space(2)), "border-alpha")
  property color scrim: Commons.Color.polkit.scrim
  readonly property int cornerRadius: Style.cornerRadius
  property int contentMargin: Style.spacing.panelPadding
  property int fieldHeight: Math.max(Style.space(42), Style.spacing.controlHeight)

  property bool closing: false
  property bool submitted: false
  // atomOS: the window says what asks and why (title and explanation from
  // the action, PolkitModel.explain), as an iPad does, with Cancel and OK.
  // `sudo` in a window of Invoke asks here too (atomos-askpass): the shell's
  // `atom.auth ask` hands over a pipe the password is written into.
  property string currentActionId: ""
  property string askPipe: ""
  property string askCommand: ""
  readonly property bool asking: askPipe !== ""
  // A sudo that atomOS itself starts names its action (ATOMOS_AUTH_COMMAND,
  // as os.atomos.update.install for Software Update), and the window says
  // what that is, as it would for polkit.
  readonly property var explanation: PolkitModel.explain(asking ? (askCommand.indexOf("os.atomos.") === 0 ? askCommand : "atomos.sudo")
                                                         : currentActionId, currentMessage, askCommand, I18n.t)
  property string currentMessage: ""
  property string currentPrompt: ""
  property string currentSupplementary: ""
  property bool responseRequired: false
  property bool responseVisible: false
  property bool failed: false
  property bool errorFlash: false
  // pam_fprintd appears in the polkit PAM stack (a sensor is enrolled).
  property bool fingerprintConfigured: false
  // Lid shut right now — the reader is physically unreachable, so we fall back
  // to the password even when a sensor is enrolled. Refreshed per request.
  property bool laptopClosed: false
  property int shakeOffset: 0

  readonly property bool dialogVisible: polkitAgent.isActive || asking || closing
  // The window takes the on-screen keyboard along when it goes (cancelled,
  // answered or timed out), whoever brought it up, as a notification reply
  // does when it is done: nothing is left to type into.
  onDialogVisibleChanged: if (!dialogVisible) Util.execArgv(["omarchy-keyboard", "hide"])
  // We show one method at a time. Fingerprint owns the dialog while PAM is
  // waiting on the reader (lid open, sensor enrolled); the moment PAM asks for
  // a password — including immediately when the lid is shut and the clamshell
  // gate skips pam_fprintd — we switch to the password field instead.
  readonly property bool fingerprintMode: fingerprintConfigured && !laptopClosed && dialogVisible && !responseRequired && !submitted && !errorFlash
  readonly property int cardWidth: Math.min(Style.space(440), Math.max(Style.space(280), panel.width - Style.gapsOut * 2))

  function authorizationLabel(message) {
    return message ? PolkitModel.authorizationLabel(message, I18n.t) : I18n.t("polkit.authenticationNeeded")
  }

  function loadPamConfig(raw) {
    fingerprintConfigured = PolkitModel.fingerprintConfiguredFromPamConfig(raw)
  }

  function refreshLidState() {
    if (!laptopClosedProc.running) laptopClosedProc.running = true
  }

  function resetSnapshot() {
    currentActionId = ""
    askPipe = ""
    askCommand = ""
    currentMessage = ""
    currentPrompt = ""
    currentSupplementary = ""
    responseRequired = false
    responseVisible = false
    failed = false
    errorFlash = false
    submitted = false
    passwordInput.text = ""
  }

  function syncFromFlow() {
    var flow = polkitAgent.flow
    if (!flow) return

    currentMessage = String(flow.message || "")
    currentActionId = String(flow.actionId || "")
    currentPrompt = String(flow.inputPrompt || "")
    currentSupplementary = String(flow.supplementaryMessage || "")
    responseRequired = !!flow.isResponseRequired
    responseVisible = !!flow.responseVisible
    failed = !!flow.failed

    if (responseRequired) submitted = false
  }

  function beginFlow() {
    closeTimer.stop()
    closing = false
    submitted = false
    passwordInput.text = ""
    refreshLidState()
    syncFromFlow()
    Qt.callLater(refocus)
  }

  function refocus() {
    if (!dialogVisible) return
    // In fingerprint mode there is no field to type into — park focus on the
    // key catcher so Escape still cancels; otherwise focus the password field.
    if (fingerprintMode) keyCatcher.forceActiveFocus()
    else passwordInput.forceActiveFocus()
  }

  function submitResponse() {
    if (root.asking) {
      if (passwordInput.text === "") return
      askAnswer.answer(root.askPipe, passwordInput.text)
      passwordInput.text = ""
      root.closing = true
      closeTimer.restart()
      return
    }
    var flow = polkitAgent.flow
    if (!flow || !flow.isResponseRequired) return
    submitted = true
    errorFlash = false
    flow.submit(passwordInput.text)
    passwordInput.text = ""
    keyCatcher.forceActiveFocus()
  }

  function cancelRequest() {
    if (root.asking) askAnswer.answer(root.askPipe, "")
    var flow = polkitAgent.flow
    passwordInput.text = ""
    submitted = false
    closing = true
    closeTimer.restart()
    if (flow) flow.cancelAuthenticationRequest()
  }

  function triggerFailureFeedback() {
    submitted = false
    errorFlash = true
    passwordInput.text = ""
    errorTimer.restart()
    shakeAnimation.restart()
    Qt.callLater(refocus)
  }

  Timer {
    id: closeTimer
    interval: 300
    repeat: false
    onTriggered: {
      closing = false
      resetSnapshot()
    }
  }

  Timer {
    id: errorTimer
    interval: 1200
    repeat: false
    onTriggered: root.errorFlash = false
  }

  SequentialAnimation {
    id: shakeAnimation
    NumberAnimation { target: root; property: "shakeOffset"; to: -8; duration: Style.duration(35); easing.type: Easing.OutQuad }
    NumberAnimation { target: root; property: "shakeOffset"; to: 8; duration: Style.duration(50); easing.type: Easing.InOutQuad }
    NumberAnimation { target: root; property: "shakeOffset"; to: 0; duration: Style.duration(55); easing.type: Easing.OutQuad }
  }
  // The answer to a sudo prompt goes into its pipe (an empty one cancels);
  // the password is never on a command line or on disk.
  Process {
    id: askAnswer
    stdinEnabled: true
    property string pending: ""
    function answer(pipe, text) {
      askAnswer.pending = text
      askAnswer.command = ["sh", "-c", "[ -p \"$1\" ] && cat > \"$1\"", "atomos-askpass-answer", pipe]
      askAnswer.running = true
    }
    onStarted: {
      if (askAnswer.pending !== "") askAnswer.write(askAnswer.pending + "\n")
      askAnswer.pending = ""
      askAnswer.stdinEnabled = false
    }
    onExited: askAnswer.stdinEnabled = true
  }
  ShellIpc {
    target: "atom.auth"
    // atomos-askpass PIPE COMMAND: one prompt at a time; a second waits its turn
    // in the caller (which tries again), never over the first.
    function ask(pipe: string, command: string): bool {
      if (root.dialogVisible || pipe === "") return false
      closeTimer.stop()
      root.closing = false
      root.resetSnapshot()
      root.askPipe = pipe
      root.askCommand = command
      root.responseRequired = true
      Qt.callLater(root.refocus)
      return true
    }
  }

  FileView {
    path: "/etc/pam.d/polkit-1"
    watchChanges: true
    printErrors: false
    onLoaded: root.loadPamConfig(text())
    onLoadFailed: root.fingerprintConfigured = false
    onFileChanged: reload()
  }

  Process {
    id: laptopClosedProc
    command: ["bash", "-c", "omarchy-hw-laptop-closed && echo closed || echo open"]
    stdout: StdioCollector { id: laptopClosedOut; waitForEnd: true }
    onExited: root.laptopClosed = String(laptopClosedOut.text || "").trim() === "closed"
  }

  PolkitAgent {
    id: polkitAgent
    path: "/org/omarchy/PolkitAgent"

    onAuthenticationRequestStarted: root.beginFlow()
    onIsActiveChanged: {
      if (isActive) root.syncFromFlow()
      else if (!root.closing) root.resetSnapshot()
    }
    onIsRegisteredChanged: {
      if (isRegistered) console.log("omarchy polkit agent registered")
      else console.warn("omarchy polkit agent is not registered; another agent may be running")
    }
  }

  Connections {
    target: polkitAgent.flow

    function onIsResponseRequiredChanged() {
      root.syncFromFlow()
      if (!polkitAgent.flow || !polkitAgent.flow.isResponseRequired) passwordInput.text = ""
      Qt.callLater(root.refocus)
    }

    function onInputPromptChanged() { root.syncFromFlow() }
    function onResponseVisibleChanged() { root.syncFromFlow() }
    function onSupplementaryMessageChanged() { root.syncFromFlow() }
    function onFailedChanged() { root.syncFromFlow() }

    function onAuthenticationFailed() {
      root.syncFromFlow()
      root.triggerFailureFeedback()
    }

    function onAuthenticationSucceeded() {
      root.closing = true
      closeTimer.restart()
    }

    function onAuthenticationRequestCancelled() {
      root.closing = true
      closeTimer.restart()
    }
  }

  PanelWindow {
    id: panel
    // Right-to-left languages read this window mirrored.
    Binding { target: panel.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
    Binding { target: panel.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }

    visible: root.dialogVisible
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    // A tap beside the card cancels, as Escape does (a tap on the card keeps
    // the field).
    MouseArea {
      anchors.fill: parent
      onClicked: root.cancelRequest()
    }

    // The window: what asks, why, the password, Cancel and OK, in the
    // theme's hard outlines. A tap beside it cancels, as Escape does.
    BorderSurface {
      id: card
      width: root.cardWidth
      height: cardColumn.implicitHeight + card.contentTopInset + card.contentBottomInset
      radius: root.cornerRadius
      anchors.centerIn: parent
      anchors.verticalCenterOffset: -Math.min(Style.space(80), panel.height / 8)
      anchors.horizontalCenterOffset: root.shakeOffset
      color: root.background
      borderSpec: root.borderSpec
      padding: Style.space(24)

      MouseArea { anchors.fill: parent; onClicked: root.refocus() }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            root.cancelRequest()
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.responseRequired) root.submitResponse()
            event.accepted = true
          }
        }
      }

      Column {
        id: cardColumn
        x: card.contentLeftInset
        y: card.contentTopInset
        width: card.width - card.contentLeftInset - card.contentRightInset
        spacing: Style.space(14)

        // The padlock (or the reader, while a finger is asked for).
        Rectangle {
          width: Style.space(52); height: width
          radius: Style.space(12)
          color: root.errorFlash ? Commons.Color.polkit.textError : root.accent
          OpticalGlyph {
            anchors.centerIn: parent
            width: Style.space(30); height: width
            text: root.fingerprintMode ? "󰈷" : ""
            fontFamily: root.fontFamily
            fontSize: Style.space(28)
            color: root.background
          }
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          text: root.explanation.title
          color: root.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.title + 2
          font.weight: Font.DemiBold
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          visible: text !== ""
          text: root.explanation.body
          color: root.foreground
          opacity: 0.8
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          lineHeight: 1.15
        }

        // The field: hard outline, the password as dots.
        Rectangle {
          id: field
          visible: !root.fingerprintMode
          width: parent.width
          height: root.fieldHeight
          color: "transparent"
          border.width: Math.max(1, Style.space(2))
          border.color: root.errorFlash ? Commons.Color.polkit.textError : root.foreground

          TextInput {
            id: passwordInput
            anchors.fill: parent
            anchors.leftMargin: Style.space(12)
            anchors.rightMargin: Style.space(12)
            verticalAlignment: TextInput.AlignVCenter
            activeFocusOnPress: true
            clip: true
            selectionColor: Util.alpha(root.accent, 0.45)
            selectedTextColor: root.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            echoMode: root.responseVisible ? TextInput.Normal : TextInput.Password
            passwordCharacter: "•"
            color: root.foreground
            cursorVisible: activeFocus && !root.submitted && !root.errorFlash
            readOnly: root.submitted || root.errorFlash
            enabled: root.dialogVisible
            onAccepted: root.submitResponse()
            Keys.onPressed: function(event) {
              if (event.key === Qt.Key_Escape) {
                root.cancelRequest()
                event.accepted = true
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.fill: passwordInput
            verticalAlignment: Text.AlignVCenter
            text: root.submitted ? I18n.t("polkit.checking") : (root.currentPrompt && !/^password:?$/i.test(root.currentPrompt.trim()) ? root.currentPrompt : I18n.t("polkit.enterPassword"))
            color: root.foreground
            opacity: 0.4
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            elide: Text.ElideRight
            visible: passwordInput.text.length === 0
          }

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            // A tap on the field asks for the on-screen keyboard, also after the
            // person put it away, as the shell's other fields do (Ui/FilterInput):
            // Qt asks only when it thinks the keyboard is hidden and is not told
            // of a swipe, so hide first; the keyboard policy decides.
            onClicked: {
              passwordInput.forceActiveFocus()
              Qt.inputMethod.hide()
              Qt.inputMethod.show()
            }
          }
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          visible: root.errorFlash || (root.currentSupplementary !== "" && !root.submitted)
          text: root.errorFlash ? I18n.t("polkit.wrongTryAgain") : root.currentSupplementary
          color: root.errorFlash ? Commons.Color.polkit.textError : root.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        // Cancel, and OK: the one main button.
        Row {
          anchors.right: parent.right
          spacing: Style.space(10)
          Repeater {
            model: [{ id: "cancel", label: I18n.t("polkit.cancel") }, { id: "ok", label: I18n.t("polkit.ok") }]
            Rectangle {
              required property var modelData
              readonly property bool main: modelData.id === "ok"
              readonly property bool usable: !main || (root.responseRequired && passwordInput.text.length > 0 && !root.submitted)
              visible: !(main && root.fingerprintMode)
              width: Math.max(Style.space(96), label.implicitWidth + Style.space(32))
              height: Style.space(44)
              radius: Style.space(6)
              color: main ? root.accent : "transparent"
              border.width: Math.max(1, Style.space(2))
              border.color: root.foreground
              opacity: usable ? 1 : 0.45
              Text {
                id: label
                anchors.centerIn: parent
                text: parent.modelData.label
                color: parent.main ? root.background : root.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.weight: Font.DemiBold
              }
              TapHandler {
                enabled: parent.usable
                onTapped: parent.main ? root.submitResponse() : root.cancelRequest()
              }
            }
          }
        }
      }
    }
  }
}
