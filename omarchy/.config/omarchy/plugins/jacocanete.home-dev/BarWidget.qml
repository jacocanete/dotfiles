import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "jacocanete.home-dev"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // up, off, unreachable, or checking before the first answer
  property string vmStatus: "checking"

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // One TCP connection attempt; it never signs in, so 1Password never asks.
  Process {
    id: check
    command: ["sh", "-c", "exec \"$HOME/.local/bin/home-dev\" status"]
    stdout: StdioCollector {
      onStreamFinished: {
        const answer = text.trim()
        root.vmStatus = ["up", "off"].includes(answer) ? answer : "unreachable"
      }
    }
  }

  Timer {
    interval: root.vmStatus === "up" ? 60000 : 15000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: check.running = true
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vmStatus === "up" ? "󰒋" : "󰒎"
    opacity: root.vmStatus === "up" ? 1 : 0.5
    tooltipText: strings.t(root.vmStatus)
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.bar.run("omarchy menu summon home-dev")
      else if (root.vmStatus === "off") root.bar.run("$HOME/.local/bin/home-dev start")
      else root.bar.run("$HOME/.local/bin/home-dev pick")
    }
  }
}
