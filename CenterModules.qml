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
import "SectionsModel.js" as SectionsModel

// The centre zone: Left of center, the center box and Right of center
// (SectionsModel.lists). The box is centred on the bar as one group, its two
// neighbours hang off its edges. Under a camera (notchSplit) the box starts
// right of the camera's slot and Left of center ends left of it, each side
// an arm of one island round the camera, or on its own island when the other
// side shows nothing (LOOK-155), each edge keeping the slot from its end pad.
Item {
  id: centerRoot
  property var homeWindow: null
  // How far the arms may grow: to the Left and Right islands, or the
  // screen's inset without them.
  property real leftEnd: 0
  property real rightStart: 0
  readonly property var metrics: root.metricsOf(homeWindow)
  readonly property real split: homeWindow && homeWindow.notchSplit ? homeWindow.notchKeepOut : 0
  // The box left of the camera (ZONE-96): it ends at the slot with Left of
  // center, and Right of center alone starts past it.
  readonly property bool boxBefore: split > 0 && SectionsModel.sideOf("center", root.barOptions.centerSide, true) === "start"
  readonly property real middle: (root.vertical ? height : width) / 2
  // Where a run of lists shows along the bar, past the yielded slots at its
  // ends, or null when none of them shows anything.
  function span(lists) {
    var shown = lists.filter(function(list) { return list.shownLength > 0 })
    if (!shown.length) return null
    var first = shown[0], last = shown[shown.length - 1]
    return { start: root.along(first) + first.shownLead, end: root.along(last) + last.listLength - last.shownTrail,
      leadSpill: first.leadSpill, trailSpill: last.trailSpill }
  }
  readonly property var beginSpan: split > 0 ? span(boxBefore ? [beginModules, boxModules] : [beginModules]) : null
  readonly property var mainSpan: split > 0 ? span(boxBefore ? [endModules] : [boxModules, endModules]) : span([beginModules, boxModules, endModules])
  function spanLength(run) { return run ? run.end - run.start + metrics.endPad(run.leadSpill) + metrics.endPad(run.trailSpill) : 0 }
  // Both sides of the camera show something: one island round it, its arms
  // as long as each other where their sides allow (LOOK-155). The blanks sit
  // at the far ends, inside the dots, and take room from no zone: the fit
  // never counts them.
  readonly property bool roundCamera: root.islands && !!beginSpan && !!mainSpan && beginSpan.end > beginSpan.start && mainSpan.end > mainSpan.start
  readonly property var armBlanks: {
    if (!roundCamera) return { before: 0, after: 0 }
    return NotchModel.armBlanks(spanLength(beginSpan), spanLength(mainSpan),
      middle - split / 2 - leftEnd - metrics.zoneGap, rightStart - middle - split / 2 - metrics.zoneGap)
  }
  function shelfSquares(corner) { return centerBeginIsland.squared(corner) || centerIsland.squared(corner) }
  NotchWrapSurface {
    id: aroundCamera
    visible: centerRoot.roundCamera && opacity > 0
    opacity: centerIsland.opacity
    x: centerBeginIsland.x
    y: centerIsland.y
    width: centerIsland.x + centerIsland.width - x
    height: centerRoot.metrics.size
    color: root.mainSurfaceColor
    shadowEnabled: root.surfaceEffects.shadow
    shadowSize: root.surfaceEffects.shadowSize
    shadowOpacity: root.surfaceEffects.shadowOpacity
    borderSpec: root.islandBorder
    topRadius: root.islandRounding
    bottomLeftRadius: centerRoot.shelfSquares("bl") ? 0 : root.islandRounding
    bottomRightRadius: centerRoot.shelfSquares("br") ? 0 : root.islandRounding
    cut: centerRoot.roundCamera ? NotchModel.wrapCut(centerRoot.homeWindow.notch, centerRoot.width, x, y, root.edgeGap) : null
  }
  IslandSurface {
    id: centerBeginIsland
    readonly property var span: centerRoot.beginSpan
    readonly property real lead: span ? centerRoot.metrics.endPad(span.leadSpill) + centerRoot.armBlanks.before : 0
    readonly property real length: centerRoot.spanLength(span) + centerRoot.armBlanks.before
    zoneHidden: centerIsland.zoneHidden
    paintedBy: centerRoot.roundCamera ? aroundCamera : null
    x: root.vertical ? (parent.width - width) / 2 : span ? span.start - lead : 0
    y: root.vertical ? (span ? span.start - lead : 0) : (parent.height - height) / 2
    width: root.vertical ? root.barSize : length
    height: root.vertical ? length : centerRoot.metrics.size
    visible: root.islands && !!span && span.end > span.start && opacity > 0
  }
  IslandSurface {
    id: centerIsland
    readonly property var span: centerRoot.mainSpan
    readonly property real lead: span ? centerRoot.metrics.endPad(span.leadSpill) : 0
    readonly property real length: centerRoot.spanLength(span) + centerRoot.armBlanks.after
    zoneHidden: !!centerRoot.homeWindow && centerRoot.homeWindow.zoneHidden("center")
    paintedBy: centerRoot.roundCamera ? aroundCamera : null
    x: root.vertical ? (parent.width - width) / 2 : span ? span.start - lead : 0
    y: root.vertical ? (span ? span.start - lead : 0) : (parent.height - height) / 2
    width: root.vertical ? root.barSize : length
    height: root.vertical ? length : centerRoot.metrics.size
    visible: root.islands && !!span && span.end > span.start && opacity > 0
  }
  HighlightLayer { zone: "center"; island: centerIsland }
  Item {
    readonly property real from: centerBeginIsland.visible ? centerBeginIsland.x : centerIsland.x
    x: root.vertical ? 0 : from
    y: root.vertical ? centerIsland.y : 0
    width: root.vertical ? parent.width : Math.max(0, centerIsland.x + centerIsland.width - from)
    height: root.vertical ? Math.max(0, centerIsland.height) : parent.height
    // The pointer on the centre island, widgets included: read from the
    // bar's own hover, since a handler here sits below the widgets and
    // their hover-enabled buttons would hide the pointer from it (it saw
    // only the gaps between them). A hidden centre doesn't answer the
    // pointer passing over the expansion.
    readonly property var pointer: centerRoot.homeWindow ? centerRoot.homeWindow.barPointer : null
    readonly property bool pointerInside: {
      if (!pointer || !pointer.hovered || centerIsland.zoneHidden || width <= 0 || height <= 0) return false
      var pos = pointer.point.position
      var p = mapFromItem(pointer.parent, pos.x, pos.y)
      return x === x && y === y && p.x >= 0 && p.y >= 0 && p.x < width && p.y < height
    }
    onPointerInsideChanged: root.setCenterSectionHovered(pointerInside)
    Component.onDestruction: if (pointerInside) root.setCenterSectionHovered(false)
  }
  ModuleList {
    id: beginModules
    homeWindow: centerRoot.homeWindow
    listRole: "centerBegin"
    region: "center"
    previewEnd: false
    armBlank: centerRoot.armBlanks.before
    readonly property real trailEdge: centerRoot.split > 0 && !centerRoot.boxBefore
      ? centerRoot.middle - centerRoot.split / 2 - centerRoot.metrics.endPad(trailSpill) + shownTrail
      : root.along(boxModules)
    x: root.vertical ? (parent.width - width) / 2 : trailEdge - width
    y: root.vertical ? trailEdge - height : (parent.height - height) / 2
  }
  ModuleList {
    id: boxModules
    homeWindow: centerRoot.homeWindow
    listRole: "center"
    region: "center"
    previewEnd: false
    // Centred, it grows both ways (DRAG-57); beside the camera, away from it.
    startGrowth: centerRoot.split > 0 ? (centerRoot.boxBefore ? 1 : 0) : 0.5
    readonly property real lead: centerRoot.split > 0
      ? centerRoot.middle + centerRoot.split / 2 + centerRoot.metrics.endPad(leadSpill) - shownLead
      : centerRoot.middle - listLength / 2
    readonly property real trailEdge: centerRoot.middle - centerRoot.split / 2 - centerRoot.metrics.endPad(trailSpill) + shownTrail
    readonly property real along: centerRoot.boxBefore ? trailEdge - (root.vertical ? height : width) : lead
    x: root.vertical ? (parent.width - width) / 2 : along
    y: root.vertical ? along : (parent.height - height) / 2
  }
  ModuleList {
    id: endModules
    homeWindow: centerRoot.homeWindow
    listRole: "centerEnd"
    region: "center"
    armBlank: centerRoot.armBlanks.after
    // An empty box under a camera, or one left of it: Right of center
    // starts right of the camera.
    readonly property real lead: centerRoot.split > 0 && (centerRoot.boxBefore || !(boxModules.listLength > 0))
      ? centerRoot.middle + centerRoot.split / 2 + centerRoot.metrics.endPad(leadSpill) - shownLead
      : root.along(boxModules) + boxModules.listLength
    x: root.vertical ? (parent.width - width) / 2 : lead
    y: root.vertical ? lead : (parent.height - height) / 2
  }
}
