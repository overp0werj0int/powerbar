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

EffectSurface {
  id: island
  // Hidden whole by an inline expansion: fades with its widgets, out fast,
  // back once the expansion has shrunk (the yield timings).
  property bool zoneHidden: false
  // On the notched screen (barWindow.notchLook): "left" or "right", the
  // side of the notch this zone grows from. Square where it meets the
  // camera; its outer end has the camera's corners (NotchEnd).
  property string notchSide: ""
  // The island round the camera, when this is one of its arms: it draws for
  // both, and this one keeps only its place (LOOK-155).
  property Item paintedBy: null
  opacity: zoneHidden ? 0 : 1
  Behavior on opacity { enabled: root.animationsEnabled; YieldFade { leaving: zoneHidden } }
  visible: (root.islands || notchSide !== "") && opacity > 0
  color: notchSide !== "" || paintedBy ? "transparent" : root.mainSurfaceColor
  shadowEnabled: root.surfaceEffects.shadow && notchSide === "" && !paintedBy
  shadowSize: root.surfaceEffects.shadowSize
  shadowOpacity: root.surfaceEffects.shadowOpacity
  radius: root.islandRounding
  // Square where a shelf joins flush or runs past the end (DEMAND-122).
  readonly property var hostWindow: root.targetWindow(island)
  function squared(corner) { return !!hostWindow && typeof hostWindow.shelfSquares === "function" && hostWindow.shelfSquares(island, corner) }
  topLeftRadius: squared("tl") ? 0 : undefined
  topRightRadius: squared("tr") ? 0 : undefined
  bottomLeftRadius: squared("bl") ? 0 : undefined
  bottomRightRadius: squared("br") ? 0 : undefined
  borderSpec: root.notchMode || paintedBy ? Border.none() : root.islandBorder
  ThemeEdge {
    edge: false
    visible: island.notchSide === "" && !island.paintedBy
    inset: Border.top(island.borderSpec)
    radius: Math.max(0, island.radius - inset)
  }
  NotchEnd { visible: island.notchSide !== ""; side: island.notchSide; outerSquared: island.squared(island.notchSide === "left" ? "bl" : "br") }
}
