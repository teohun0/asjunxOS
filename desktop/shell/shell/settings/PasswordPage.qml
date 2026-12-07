import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// atomOS: Settings › Security › Password, in place of passwd in a terminal.
// The new password twice, then Change: the password window asks for the
// current one (polkit, os.atomos.password) and says why, and
// atomos-password sets the new one from what it is handed on its input.
Item {
  id: page

  property var settings: null
  function t(key) { return Commons.I18n.t(key) }
  width: parent ? parent.width : 0
  height: column.height

  property string result: ""      // "", "done" or an error's words
  readonly property bool matches: first.text === second.text
  readonly property bool usable: first.text.length >= 4 && matches && !change.running

  Process {
    id: change
    stdinEnabled: true
    command: ["pkexec", "/usr/libexec/atomos-password"]
    stderr: StdioCollector { id: changeErr; waitForEnd: true }
    onStarted: { change.write(first.text + "\n"); change.stdinEnabled = false }
    onExited: function(code) {
      change.stdinEnabled = true
      // 126/127: the password window was cancelled or the current password refused.
      page.result = code === 0 ? "done" : (code === 126 || code === 127) ? "" : (String(changeErr.text).trim() || page.t("password.failed"))
      if (code === 0) { first.text = ""; second.text = "" }
    }
  }

  component Field: Rectangle {
    property alias text: input.text
    property string hint: ""
    width: parent.width
    height: page.settings ? page.settings.rowHeight + Style.space(6) : 48
    color: "transparent"
    TextInput {
      id: input
      anchors.fill: parent
      anchors.leftMargin: Style.space(14)
      anchors.rightMargin: Style.space(14)
      verticalAlignment: TextInput.AlignVCenter
      echoMode: TextInput.Password
      passwordCharacter: "•"
      color: page.settings ? page.settings.text : "white"
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      onTextChanged: page.result = ""
    }
    Text {
      anchors.fill: input
      verticalAlignment: Text.AlignVCenter
      visible: input.text === ""
      text: parent.hint
      color: page.settings ? page.settings.faint : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
    }
    TapHandler { onTapped: { input.forceActiveFocus(); Qt.inputMethod.hide(); Qt.inputMethod.show() } }
  }

  Column {
    id: column
    width: page.width
    spacing: Style.space(14)

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      text: page.t("password.detail")
      color: page.settings ? page.settings.dim : "gray"
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
    SettingsBox {
      settings: page.settings
      width: parent.width
      Field { id: first; hint: page.t("password.new") }
      Rectangle { width: parent.width; height: 1; color: page.settings ? page.settings.line : "gray" }
      Field { id: second; hint: page.t("password.confirm") }
    }
    Text {
      width: parent.width
      wrapMode: Text.Wrap
      visible: text !== ""
      text: page.result === "done" ? page.t("password.changed")
        : page.result !== "" ? page.result
        : second.text !== "" && !page.matches ? page.t("password.mismatch")
        : first.text !== "" && first.text.length < 4 ? page.t("password.short") : ""
      color: page.result === "done" ? (page.settings ? page.settings.text : "white") : Commons.Color.urgent
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
    Rectangle {
      width: changeText.implicitWidth + Style.space(40)
      height: Style.space(44)
      color: page.usable ? (page.settings ? page.settings.accent : "white") : "transparent"
      border.width: 2
      border.color: page.settings ? page.settings.text : "white"
      opacity: page.usable ? 1 : 0.45
      Text {
        id: changeText
        anchors.centerIn: parent
        text: page.t("password.change")
        color: page.usable ? Commons.Color.background : (page.settings ? page.settings.text : "white")
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.weight: Font.DemiBold
      }
      TapHandler { enabled: page.usable; onTapped: { page.result = ""; change.running = true } }
    }
  }
}
