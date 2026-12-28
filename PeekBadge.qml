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
import "NotchModel.js" as NotchModel
import "MotionModel.js" as MotionModel

// A widget brought out alone by activity on an autohidden bar
// (appearance.md LOOK-63): a badge in the bar's shape, its thickness and
// rounding, holding a live picture of the widget (or its group's icon).
// It slides in from the screen edge where the widget sits, on the strip's
// curve and timing; on the notch it springs sideways out of the camera on
// the widget's side, one widget long, as the zones do. The strip sliding
// out over it takes over once it arrives.
Item {
  id: badge
  property var window: null
  property Item target: null
  property bool out: false
  // On the notch: the camera's side it comes out of.
  property string side: "left"
  readonly property bool onNotch: !!window && window.notchLook
  readonly property bool leftSide: side === "left"
  readonly property real pad: target ? root.metricsOf(window).endPad(target.cellSpill || 0) : 0
  // The widget's place along the bar, measured where it sits in the strip.
  property real along: 0
  property real length: 0
  function measure() {
    if (!target || !window || !window.contentItem) return
    var p = target.mapToItem(window.contentItem, 0, 0)
    along = root.along(p)
    length = root.alongSize(target)
  }
  onTargetChanged: measure()
  Component.onCompleted: slide()
  GeometryObserver { target: badge.target; host: badge.window ? badge.window.contentItem : null; onChanged: badge.measure() }

  // The body's length: the widget and its pads, and on the notch the inset
  // a zone keeps from the camera and the tuck under it.
  readonly property real bodyLength: length + pad * 2 + (onNotch ? root.metricsOf(window).screenInset + window.notchTuck : 0)
  // How far it is from its place: past the screen edge, or into the camera.
  readonly property real hiddenOffset: onNotch ? bodyLength : (window ? window.autoHideDistance : 0)
  property real offset: hiddenOffset
  // Covered once the strip has come out over it.
  readonly property bool covered: !!window && window.stripRevealed
    && (onNotch ? (leftSide ? window.leftShift : window.rightShift) < 0.5 : window.autoHideOffset < 0.5)
  visible: !!target && !covered && offset < hiddenOffset - 0.5
  onOutChanged: slide()
  onHiddenOffsetChanged: if (!out && !motion.running) offset = hiddenOffset
  function slide() {
    measure()
    var to = out ? 0 : hiddenOffset
    if (motion.running && motion.to === to) return
    motion.stop()
    if (!root.animationsEnabled || covered || offset === to) { offset = to; return }
    if (onNotch) {
      motion.easing.type = out ? Easing.OutBack : Easing.OutCubic
      motion.easing.overshoot = out ? NotchModel.backOvershoot(offset - to, window.notchOvershoot) : 1.70158
    } else {
      motion.easing.type = Easing.OutCubic
    }
    motion.duration = MotionModel.stripMs(out, onNotch)
    motion.to = to
    motion.start()
  }
  NumberAnimation { id: motion; target: badge; property: "offset" }

  // On the notch: clipped at the camera's middle, so it slides in under it.
  x: onNotch ? (leftSide ? 0 : window.notchRight - window.notchTuck) : 0
  y: 0
  width: onNotch ? (leftSide ? window.notchLeft + window.notchTuck : window.width - x) : (window ? window.width : 0)
  height: window ? window.height : 0
  clip: onNotch

  // Where the body sits across the bar: as the islands do, in the strip.
  readonly property bool nearEdgeFirst: root.position === "top" || root.position === "left"
  readonly property real cross: (window ? (nearEdgeFirst ? 0 : window.drawerExtent) + (window.extent - root.metricsOf(window).size) / 2 : 0)
    + (onNotch ? 0 : (nearEdgeFirst ? -offset : offset))
  readonly property real start: onNotch
    ? (leftSide ? window.notchLeft + window.notchTuck - bodyLength + offset : -offset)
    : along - pad

  EffectSurface {
    id: body
    x: root.vertical ? badge.cross : badge.start
    y: root.vertical ? badge.start : (badge.onNotch ? 0 : badge.cross)
    width: root.vertical ? root.barSize : badge.bodyLength
    height: root.vertical ? badge.bodyLength : root.metricsOf(badge.window).size
    color: badge.onNotch ? "transparent" : root.mainSurfaceColor
    shadowEnabled: root.surfaceEffects.shadow && !badge.onNotch
    shadowSize: root.surfaceEffects.shadowSize
    shadowOpacity: root.surfaceEffects.shadowOpacity
    radius: root.islandRounding
    borderSpec: root.notchMode ? Border.none() : root.islandBorder
    // On the notch, a zone's black a widget long.
    NotchEnd { visible: badge.onNotch; side: badge.side }
    ShaderEffectSource {
      sourceItem: badge.target
      live: true
      hideSource: false
      width: badge.target ? badge.target.width : 0
      height: badge.target ? badge.target.height : 0
      x: root.vertical ? (parent.width - width) / 2
        : badge.onNotch && !badge.leftSide ? root.metricsOf(badge.window).screenInset + badge.window.notchTuck + badge.pad : badge.pad
      y: root.vertical ? badge.pad : (parent.height - height) / 2
    }
  }
}
