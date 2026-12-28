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
import "MotionModel.js" as MotionModel

// The drawer handle a zone shows when widgets were folded off the bar
// (docs/behavior/layout-zones.md): a glyph cell with a count; it opens the zone's drawer.
Item {
  id: foldHandle
  readonly property bool isFoldHandle: true
  property var homeWindow: null
  property string zone: ""
  // Which end of its list: "start" or "end". The centre has dots on each
  // side of its anchor, each for the widgets waiting on that side.
  property string side: "end"
  readonly property string inlineToken: zone === "center" ? "center:" + side : zone
  property bool active: false
  onHomeWindowChanged: if (homeWindow && homeWindow.registerFoldHandle) homeWindow.registerFoldHandle(foldHandle, true)
  Component.onDestruction: if (homeWindow && homeWindow.registerFoldHandle) homeWindow.registerFoldHandle(foldHandle, false)
  // A drag over the dots: dropping makes the widget On demand here.
  readonly property bool dropTarget: !!root.barDragDrop && root.barDragDrop.handle === true
    && root.barDragDrop.handleToken === inlineToken && !!homeWindow && root.sameWindow(root.barDragWindow, homeWindow)
  // Folded widgets, plus (inline and menu modes) the zone's hidden on-demand widgets.
  readonly property int count: !active || !homeWindow || !homeWindow.zoneFit ? 0
    : zone === "center" ? (homeWindow.zoneFit.centerFolded || { start: [], end: [] })[side].length
      + (root.onDemandDots ? homeWindow.inlineHidden[side === "start" ? "centerStart" : "centerEnd"] : 0)
    : homeWindow.zoneFit.folded[zone].length + (root.onDemandDots ? homeWindow.inlineHidden[zone] : 0)
  readonly property bool shown: count > 0
  // An inline expansion replaces the dots under the pointer.
  onShownChanged: if (!shown) root.hideTooltip(foldHandle, true)
  // Its widgets grow after a pause (the slots' motionDelay) when
  // neighbours yield, so the dots keep their cell as long, on the same
  // animation clock: shrinking at once pulled the island's end in before the
  // widgets pushed it out (on-demand-drawers.md DEMAND-90).
  readonly property int giveWayMs: !!homeWindow && homeWindow.inlineZone !== "" && homeWindow.inlineZone === inlineToken
    && homeWindow.inlineGiveWay ? MotionModel.GIVE_WAY_MS : 0
  readonly property var cellPlace: CellModel.place(root.metricsOf(homeWindow).tokens, CellModel.TYPICAL_GLYPH, true)
  readonly property real cellSpill: cellPlace.spill
  readonly property string fitKey: "handle:" + (zone === "center" ? "center:" + side : zone)
  readonly property bool fitYielded: !!(homeWindow && homeWindow.zoneFitYielded[fitKey])
  readonly property bool fitOwn: !!(homeWindow && homeWindow.zoneFitOwn[fitKey])
  readonly property var drawerRef: homeWindow ? homeWindow.managedDrawer : null
  readonly property bool drawerOpen: !!drawerRef && drawerRef.showsZone(zone)
    && (!root.onDemandMenu || drawerRef.token === inlineToken)
  // The last count stays on the badge while the handle fades out.
  property int shownCount: 0
  onCountChanged: if (count > 0) shownCount = count
  readonly property string label: shownCount === 1 ? "1 more widget" : shownCount + " more widgets"
  // Along the bar the handle eases in and out with the slots around it, so
  // the island's end never jumps when the widgets it stands for take over.
  width: root.vertical ? (shown || opacity > 0 ? root.barSize : 0) : shown ? cellPlace.extent : 0
  height: !root.vertical ? (shown || opacity > 0 ? root.barSize : 0) : shown ? cellPlace.extent : 0
  Behavior on width {
    enabled: root.animationsEnabled && !root.vertical
    SequentialAnimation {
      PauseAnimation { duration: foldHandle.giveWayMs }
      NumberAnimation { duration: MotionModel.SLOT_MS; easing.type: Easing.OutCubic }
    }
  }
  Behavior on height {
    enabled: root.animationsEnabled && root.vertical
    SequentialAnimation {
      PauseAnimation { duration: foldHandle.giveWayMs }
      NumberAnimation { duration: MotionModel.SLOT_MS; easing.type: Easing.OutCubic }
    }
  }
  visible: shown || opacity > 0
  opacity: !shown || fitYielded ? 0 : 1
  scale: shown ? 1 : 0.96
  transformOrigin: Item.Center
  Behavior on opacity { enabled: root.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
  Behavior on scale { enabled: root.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
  enabled: shown && !fitYielded
  activeFocusOnTab: enabled
  Accessible.role: Accessible.Button
  Accessible.name: label
  // The zone's drawer, or in menu mode this side's menu.
  readonly property string drawerToken: root.onDemandMenu ? inlineToken : zone
  Keys.onReturnPressed: if (drawerRef) drawerRef.openZone(drawerToken, true, "", null, foldHandle)
  Keys.onSpacePressed: if (drawerRef) drawerRef.openZone(drawerToken, true, "", null, foldHandle)
  readonly property bool keysCursor: root.barKeys.here && root.barKeys.cursor === foldHandle
  HoverHighlight {
    id: handleHighlight
    hovered: (handleMouse.containsMouse || foldHandle.activeFocus || foldHandle.keysCursor) && !root.barDragSource && !root.barHidden
    outlined: foldHandle.keysCursor && hovered
    selected: foldHandle.drawerOpen || foldHandle.dropTarget
    motionEnabled: root.animationsEnabled
    readonly property var hostWindow: root.targetWindow(foldHandle)
    cornerHost: hostWindow
    glide: hostWindow ? hostWindow.highlightGlide || null : null
    glideKey: foldHandle.zone
    hoverColor: root.onBarHoverColor
    selectedColor: root.onBarSelectedColor
    width: root.vertical ? root.metricsOf(hostWindow).thickness : foldHandle.cellPlace.cell
    height: root.vertical ? foldHandle.cellPlace.cell : root.metricsOf(hostWindow).thickness
    x: (foldHandle.width - width) / 2
    y: (foldHandle.height - height) / 2
    rounding: root.metricsOf(hostWindow).highlightRadius
  }
  ZoneDot { id: handleDot; ink: root.barForeground }
  Rectangle {
    id: handleBadge
    readonly property var spot: CellModel.dotBadge(
      foldHandle, root.vertical ? foldHandle.width : foldHandle.height, handleDot.width, { width: width, height: height })
    visible: root.dotsBadge && foldHandle.shownCount > 0
    width: Math.max(Style.space(12), handleBadgeLabel.implicitWidth + Style.space(5))
    height: Style.space(12)
    radius: height / 2
    x: spot.x
    y: spot.y
    z: 2
    color: Commons.Color.accent
    Accessible.ignored: true
    Text {
      id: handleBadgeLabel
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: foldHandle.shownCount > 99 ? "99+" : String(foldHandle.shownCount)
      color: Commons.Color.background
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }
  MouseArea {
    id: handleMouse
    anchors.fill: parent
    // Qt hovers disabled items too: dots that gave way must not answer the
    // pointer passing over the widgets that took their place.
    hoverEnabled: foldHandle.enabled
    cursorShape: Qt.PointingHandCursor
    // Inline mode expands the zone in the bar; drawer mode opens its drawer.
    onEntered: {
      if (!foldHandle.enabled) return
      if (root.onDemandInline && foldHandle.homeWindow) foldHandle.homeWindow.inlineEnter(foldHandle.inlineToken)
      else if (foldHandle.drawerRef) {
        if (foldHandle.homeWindow) foldHandle.homeWindow.dotsHoverZone = foldHandle.zone
        foldHandle.drawerRef.sourceEnter(foldHandle.drawerToken, function() { return handleMouse.containsMouse }, foldHandle)
      }
      root.showTooltip(foldHandle, foldHandle.label)
    }
    onExited: {
      if (foldHandle.homeWindow && foldHandle.homeWindow.dotsHoverZone === foldHandle.zone) foldHandle.homeWindow.dotsHoverZone = ""
      if (root.onDemandInline && foldHandle.homeWindow) foldHandle.homeWindow.inlineLeave(foldHandle.inlineToken)
      else if (foldHandle.drawerRef) foldHandle.drawerRef.sourceLeave(foldHandle.drawerToken)
      root.hideTooltip(foldHandle)
    }
    onClicked: {
      if (!foldHandle.enabled) return
      if (root.onDemandInline && foldHandle.homeWindow) foldHandle.homeWindow.inlineEnter(foldHandle.inlineToken, true)
      // Menu mode: a click pins the menu, as on a group's icon (DEMAND-104).
      else if (foldHandle.drawerRef) foldHandle.drawerRef.openZone(foldHandle.drawerToken, root.onDemandMenu, "", null, foldHandle, true)
    }
  }
}
