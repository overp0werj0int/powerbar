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

// A notch zone's or badge's black, filling its parent: square where it
// meets the camera, and at the outer end on `side` the camera's own
// corners, its shoulder running out past the end along the screen's top
// edge as the camera's does (appearance.md LOOK-143).
NotchShape {
  property string side: "left"
  readonly property bool leftSide: side === "left"
  x: leftSide ? -root.notchCorners.shoulder : 0
  width: (parent ? parent.width : 0) + root.notchCorners.shoulder
  height: parent ? parent.height : 0
  shoulderStart: leftSide ? root.notchCorners.shoulder : 0
  shoulderEnd: leftSide ? 0 : root.notchCorners.shoulder
  // Its outer bottom corner goes square where a menu hangs flush with it
  // or runs past it (on-demand-drawers.md DEMAND-122).
  property bool outerSquared: false
  radiusStart: leftSide && !outerSquared ? root.notchCorners.radius : 0
  radiusEnd: leftSide || outerSquared ? 0 : root.notchCorners.radius
  color: root.mainSurfaceColor
  shadowEnabled: root.surfaceEffects.shadow
  shadowSize: root.surfaceEffects.shadowSize
  shadowOpacity: root.surfaceEffects.shadowOpacity
}
