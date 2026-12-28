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
import "BarModel.js" as BarModel

PanelWindow {
  id: ghostWindow

  required property var ghostScreen
  readonly property bool screenMatches: root.barDragScreen === ghostScreen ||
    (root.barDragScreen && ghostScreen && root.barDragScreen.name && ghostScreen.name && root.barDragScreen.name === ghostScreen.name)
  readonly property bool active: (!!root.barDragSource || root.barDragSettling) && root.barDragScreen && screenMatches
  visible: active && String(root.barDragImageUrl) !== ""
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "omarchy-bar-drag-ghost"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  // Visual-only drag feedback. Keep the input region empty so the ghost can
  // sit under the cursor without stealing the MouseArea's active pointer grab.
  mask: Region {}

  // Over a group drawer the ghost takes that group's member style: its own
  // look, its name, or both, as a menu row would show it.
  readonly property var targetGroup: {
    var drop = root.barDragDrop
    if (!root.barDragSource || !drop) return null
    var id = drop.drawer && drop.drawer.groupId ? drop.drawer.groupId
      : drop.slot && drop.slot.drawerHost && drop.slot.memberGroup ? drop.slot.memberGroup.id : ""
    return id ? root.groups.find(function(g) { return g.id === id }) || null : null
  }
  readonly property string display: targetGroup ? targetGroup.memberDisplay : "native"
  readonly property string sourceTitle: {
    var source = root.barDragSource
    if (!source) return ""
    if (source.groupHeader && source.groupConfig) return source.groupConfig.label
    var metadata = root.barWidgetRegistry.metadataFor(root.canonicalWidgetId(source.moduleName)) || {}
    return BarModel.widgetName(metadata, source.moduleName)
  }
  // The name label is built on this screen's first drag, not at startup:
  // its text resolves the menu font, about 15 ms per screen.
  property bool labelWanted: false
  onActiveChanged: if (active) labelWanted = true
  Loader {
    active: ghostWindow.labelWanted
    sourceComponent: Component {
      BorderSurface {
        id: labelGhost
        visible: ghostWindow.visible && ghostWindow.display !== "native" && !root.barDragSettling
        x: Math.round(root.barDragScreenX - root.barDragOffsetX)
        y: Math.round(root.barDragScreenY - root.barDragOffsetY)
        width: labelRow.implicitWidth + Style.space(20)
        height: Math.max(root.barDragImageHeight, labelText.implicitHeight + Style.space(12))
        // A menu row's shape, bordered like the drop outline it lands in.
        radius: root.metrics.highlightRadius
        // Over windows, like a drawer.
        color: root.overlaySurfaceColor
        borderSpec: Border.flat(Qt.rgba(Commons.Color.menu.text.r, Commons.Color.menu.text.g, Commons.Color.menu.text.b, 0.45), 1)
        Row {
          id: labelRow
          anchors.verticalCenter: parent.verticalCenter
          x: Style.space(10)
          spacing: Style.space(8)
          Image {
            visible: ghostWindow.display === "both"
            source: root.barDragImageUrl
            width: visible ? root.barDragImageWidth : 0
            height: root.barDragImageHeight
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
          }
          Text {
            id: labelText
            // A captured menu row already shows the name.
            visible: !(root.barDragImageLabelled && ghostWindow.display === "both")
            text: ghostWindow.sourceTitle
            textFormat: Text.PlainText
            color: root.barForeground
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }
    }
  }
  Image {
    readonly property var settle: ghostWindow.active && root.barDragSettling ? root.dragSettleFrame(root.barDragSettleProgress) : null
    visible: ghostWindow.visible && status === Image.Ready && (ghostWindow.display === "native" || root.barDragSettling)
    x: Math.round(settle ? settle.x : root.barDragScreenX - root.barDragOffsetX)
    y: Math.round(settle ? settle.y : root.barDragScreenY - root.barDragOffsetY)
    opacity: settle ? settle.opacity : 1
    scale: settle ? settle.scale : 1
    width: root.barDragImageWidth
    height: root.barDragImageHeight
    source: root.barDragImageUrl
    fillMode: Image.PreserveAspectFit
    smooth: true
    onStatusChanged: if (status === Image.Ready && ghostWindow.active) root.barDragImageReady = true
  }

}
