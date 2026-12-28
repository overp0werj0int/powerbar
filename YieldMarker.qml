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
import "CellModel.js" as CellModel

// Where widgets yield to a moment: the same dots as the drawer handle, quiet
// and not interactive, with the count of widgets out of view (docs/behavior/layout-zones.md).
Item {
  id: yieldMarker
  property var homeWindow: null
  property string zone: ""
  property int count: 0
  readonly property bool shown: count > 0
  readonly property var cellPlace: CellModel.place(root.metricsOf(homeWindow).tokens, CellModel.TYPICAL_GLYPH, true)
  width: root.vertical ? root.barSize : cellPlace.extent
  height: root.vertical ? cellPlace.extent : root.barSize
  opacity: shown ? 1 : 0
  visible: opacity > 0
  Accessible.ignored: true
  Behavior on opacity { enabled: root.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
  ZoneDot { id: yieldDot; ink: root.barForeground; opacity: 0.35 }
  Rectangle {
    readonly property var spot: CellModel.dotBadge(
      yieldMarker, root.vertical ? yieldMarker.width : yieldMarker.height, yieldDot.width, { width: width, height: height })
    visible: root.dotsBadge
    width: Math.max(Style.space(12), yieldBadgeLabel.implicitWidth + Style.space(5))
    height: Style.space(12)
    radius: height / 2
    x: spot.x
    y: spot.y
    color: Commons.Color.accent
    Text {
      id: yieldBadgeLabel
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: yieldMarker.count > 99 ? "99+" : String(yieldMarker.count)
      color: Commons.Color.background
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }
  // Resting on the marker brings its widgets back: it ends the hover moment
  // that made them give way (the indicators' held reveal, or another zone's
  // inline expansion), after the same intent as the dots. Read from the bar
  // window's own pointer: the widgets it stands for still take hover.
  readonly property var pointer: homeWindow ? homeWindow.barPointer : null
  readonly property bool pointerInside: {
    if (!shown || !pointer || !pointer.hovered || root.barDragSource || width <= 0 || height <= 0) return false
    var pos = pointer.point.position
    var p = mapFromItem(pointer.parent, pos.x, pos.y)
    return p.x >= 0 && p.y >= 0 && p.x < width && p.y < height
  }
  onPointerInsideChanged: if (pointerInside) yieldRelease.restart(); else yieldRelease.stop()
  Timer {
    id: yieldRelease
    interval: 90
    onTriggered: root.releaseYield(yieldMarker.homeWindow, yieldMarker.zone)
  }
}
