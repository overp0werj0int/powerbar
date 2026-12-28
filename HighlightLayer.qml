import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQml.Models as Models
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The landing placeholder in an open drag gap: the dragged widget's own
// highlight, outlined, centred in the gap.
Item {
  id: layer
  property string zone: ""
  property Item island: null
  anchors.fill: parent
  Accessible.ignored: true
  // The window is known only once the layer is in the scene, so register
  // whenever it (or the island) arrives, not just on completion.
  readonly property var hostWindow: root.targetWindow(layer)
  function register() {
    var window = root.targetWindow(layer)
    if (window && typeof window.registerHighlight === "function") window.registerHighlight(zone, layer, island)
  }
  onHostWindowChanged: register()
  onIslandChanged: register()
  Component.onCompleted: Qt.callLater(register)
}
