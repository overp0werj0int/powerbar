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
import "DragModel.js" as DragModel
import "CellModel.js" as CellModel

Item {
  id: moduleListRoot
  property var entries: []
  property var homeWindow: null
  property string region: ""
  property string listRole: region
  readonly property var slotModel: homeWindow ? homeWindow.widgetModels[listRole] : null
  property bool previewEnd: true
  readonly property bool previewEndGap: previewEnd && DragModel.endGap(root.dragPreview, "bar:" + region)
  readonly property real endGapLength: root.alongSize(endGap)
  // The share of a gap opening in the list that it makes room for on its
  // start side: none where the list hangs from its start, all where it hangs
  // from its end (Right, and Left of center off the box or the camera).
  property real startGrowth: listRole === "right" || listRole === "centerBegin" ? 1 : 0
  // The blank between this list and its dots at the far end of an arm of
  // the island round the camera. Outside the list: its length, and all that
  // yields from it, is its widgets' alone.
  property real armBlank: 0
  // Where this list draws its zone's drawer handle, as the zone fit says.
  readonly property var fitHandles: homeWindow && homeWindow.zoneFit ? homeWindow.zoneFit.handles : null
  readonly property bool centerStartDots: !!fitHandles && (fitHandles.center === "start" || fitHandles.center === "both")
  readonly property bool centerEndDots: !!fitHandles && (fitHandles.center === "end" || fitHandles.center === "both")
  // The centre's dots sit at its outer ends: before Left of center, after
  // Right of center.
  readonly property bool handleAtStart: !!fitHandles && (((listRole === "left" || listRole === "right") && fitHandles[listRole] === "start")
    || (listRole === "centerBegin" && centerStartDots))
  readonly property bool handleAtEnd: !!fitHandles && (((listRole === "left" || listRole === "right") && fitHandles[listRole] === "end")
    || (listRole === "centerEnd" && centerEndDots))
  width: root.vertical ? Math.max(root.barSize, contents.width) : startHandle.width + contents.width + endHandle.width + endGap.width
  height: root.vertical ? startHandle.height + contents.height + endHandle.height + endGap.height : Math.max(root.barSize, contents.height)
  readonly property real leadSpill: leadRun > 0 && !leadUnmarked ? markerPlace.spill
    : startHandle.shown && !startHandle.fitYielded ? startHandle.cellSpill : root.edgeSpill(contents, false)
  readonly property real trailSpill: previewEndGap && root.barDragSource ? root.barDragSource.cellSpill
    : trailRun > 0 && !trailUnmarked ? markerPlace.spill
    : endHandle.shown && !endHandle.fitYielded ? endHandle.cellSpill : root.edgeSpill(contents, true)
  // Yielded slots keep their space, but the island ends at the last one
  // still showing: the length of yielded slots at each end of the list.
  readonly property real yieldLead: yieldRun(false)
  readonly property real yieldTrail: yieldRun(true)
  function yieldRun(last) {
    var kids = [startHandle].concat(Array.prototype.slice.call(contents.children), [endHandle]), total = 0
    for (var n = 0; n < kids.length; n++) {
      var c = kids[last ? kids.length - 1 - n : n]
      var size = c ? root.alongSize(c) : 0
      if (!c || c.cellSpill === undefined || !(size > 0)) continue
      if (!c.fitYielded) break
      total += size
    }
    return total
  }
  function yieldCount(last) {
    var kids = [startHandle].concat(Array.prototype.slice.call(contents.children), [endHandle]), count = 0
    for (var n = 0; n < kids.length; n++) {
      var c = kids[last ? kids.length - 1 - n : n]
      var size = c ? root.alongSize(c) : 0
      if (!c || c.cellSpill === undefined || !(size > 0)) continue
      if (!c.fitYielded) break
      // A growing zone's own widgets are not counted: they leave no marker.
      // A yielded drawer handle stands for the widgets folded behind it.
      if (!c.fitOwn) count += c.isFoldHandle === true ? c.count : 1
    }
    return count
  }
  // When the whole list yields, the run faces the moment from one side only:
  // lists that end next to the moment (left, centerEnd) yield from their end.
  readonly property real listLength: root.alongSize(moduleListRoot)
  readonly property bool yieldsFromEnd: listRole === "left" || listRole === "centerEnd"
  readonly property bool allYielded: yieldLead > 0 && yieldLead >= listLength - 0.5
  readonly property real leadRun: allYielded && yieldsFromEnd ? 0 : yieldLead
  readonly property real trailRun: allYielded && !yieldsFromEnd ? 0 : yieldTrail
  // The yielded widgets leave a marker (dots and their count) in the first
  // freed cell, next to the widgets still showing; the island ends past it.
  readonly property var markerPlace: CellModel.place(root.metricsOf(homeWindow).tokens, CellModel.TYPICAL_GLYPH, true)
  // A zone hidden whole leaves no marker; its island fades where it stands.
  readonly property bool zoneHidden: !!homeWindow && homeWindow.zoneHidden(region)
  readonly property int leadCount: leadRun > 0 && !zoneHidden ? yieldCount(false) : 0
  readonly property int trailCount: trailRun > 0 && !zoneHidden ? yieldCount(true) : 0
  // A growing zone's own run leaves no marker, and its island ends at the
  // widgets still showing.
  readonly property bool leadUnmarked: leadRun > 0 && !zoneHidden && leadCount === 0
  readonly property bool trailUnmarked: trailRun > 0 && !zoneHidden && trailCount === 0
  readonly property real trimLead: leadRun > 0 && !zoneHidden ? leadRun - (leadUnmarked ? 0 : markerPlace.extent) : 0
  readonly property real trimTrail: trailRun > 0 && !zoneHidden ? trailRun - (trailUnmarked ? 0 : markerPlace.extent) : 0
  // The list's length without them, and the same eased for island ends.
  readonly property real shownLength: listLength - trimLead - trimTrail
  property real shownLead: trimLead
  property real shownTrail: trimTrail
  Behavior on shownLead { enabled: root.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
  Behavior on shownTrail { enabled: root.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
  FoldHandle {
    id: startHandle
    homeWindow: moduleListRoot.homeWindow
    zone: moduleListRoot.region
    side: "start"
    active: moduleListRoot.handleAtStart
    x: -moduleListRoot.armBlank
    y: 0
  }
  YieldMarker {
    homeWindow: moduleListRoot.homeWindow
    zone: moduleListRoot.region
    count: moduleListRoot.leadCount
    readonly property real along: moduleListRoot.leadRun - moduleListRoot.markerPlace.extent
    x: root.vertical ? 0 : along
    y: root.vertical ? along : 0
  }
  YieldMarker {
    homeWindow: moduleListRoot.homeWindow
    zone: moduleListRoot.region
    count: moduleListRoot.trailCount
    readonly property real along: moduleListRoot.listLength - moduleListRoot.trailRun
    x: root.vertical ? 0 : along
    y: root.vertical ? along : 0
  }
  FoldHandle {
    id: endHandle
    homeWindow: moduleListRoot.homeWindow
    zone: moduleListRoot.region
    active: moduleListRoot.handleAtEnd
    x: root.vertical ? 0 : contents.x + contents.width + moduleListRoot.armBlank
    y: root.vertical ? contents.y + contents.height : 0
  }
  // The slots, for the notch's second row (zoneWrap).
  readonly property Item slotRow: contents
  Grid {
    id: contents
    x: root.vertical ? 0 : startHandle.width
    y: root.vertical ? startHandle.height : 0
    // Only columns follows orientation (rows stays automatic), so a switch
    // never passes through a 1 × 1 grid.
    columns: root.vertical ? 1 : 100000
    spacing: 0
    Repeater { model: moduleListRoot.slotModel }
  }
  Item {
    x: moduleListRoot.listRole === "centerBegin" ? -moduleListRoot.armBlank : contents.x + contents.width
    width: moduleListRoot.armBlank
    height: moduleListRoot.height
    HoverHandler { onHoveredChanged: moduleListRoot.homeWindow.armBlankHovered = hovered }
  }
  AnimatedSlot {
    id: endGap
    x: root.vertical ? 0 : endHandle.x + endHandle.width
    y: root.vertical ? endHandle.y + endHandle.height : 0
    targetWidth: root.vertical ? root.barSize : moduleListRoot.previewEndGap ? root.dragGapWidth : 0
    targetHeight: !root.vertical ? root.barSize : moduleListRoot.previewEndGap ? root.dragGapHeight : 0
    DropOutline {
      bar: root; onDemand: root.barDragLandsOnDemand; gapLength: root.alongSize(parent)
      open: moduleListRoot.previewEndGap
      glide: moduleListRoot.homeWindow ? moduleListRoot.homeWindow.dropGlide || null : null
      glideKey: moduleListRoot.region
    }
    motionEnabled: root.animationsEnabled && !root.dragHandover
    motionDuration: root.dragMotionDuration; motionEasing: root.dragMotionEasing
  }
}
