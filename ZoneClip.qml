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

// A zone's own layer, the bar's size unless it clips (ZoneClip.clipping):
// then it covers clipFrom..clipTo along the bar. Its content keeps the bar's
// coordinates either way.
Item {
  id: zoneClip
  property real clipFrom: 0
  property real clipTo: 0
  property bool clipping: false
  // The height its content is laid out in, when less than its own (the
  // notch's first row, with room under it for the second).
  property real rowHeight: 0
  default property alias content: zoneLayer.data
  x: clipping ? clipFrom : 0
  width: clipping ? Math.max(0, clipTo - clipFrom) : (parent ? parent.width : 0)
  // Room below for the surfaces' shadows when it clips.
  height: (parent ? parent.height : 0) + (clipping && root.surfaceEffects.shadow ? Math.ceil(root.surfaceEffects.shadowSize) * 2 : 0)
  clip: clipping
  Item {
    id: zoneLayer
    x: -zoneClip.x
    width: zoneClip.parent ? zoneClip.parent.width : 0
    height: zoneClip.rowHeight > 0 ? zoneClip.rowHeight : zoneClip.height
  }
}
