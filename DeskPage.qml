import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "DeskModel.js" as DeskModel
import "PreferencesModel.js" as Model

// The desk of the Look and Behavior pages (docs/behavior/preferences.md
// PREFS-124 on): one of the Layout page's plates (LayerPlate: its tilt,
// turning about its top edge, flat with Pages in perspective off) at the
// layers' top line, as wide as theirs and centred the same way, with no
// label or count column; its strips (DeskStrip, the page's children) share
// its width equally, a zone's Gap.l (13 px) apart, all as tall as the tallest.
// A wide strip lies on a plate of its own under them, a layer's gap below and
// turning about its own top, so its text is seen the size of theirs. The
// Layout page's camera hangs over it with the Layout page's own arguments;
// each strip draws the cap's shade over the part of its surface under the
// camera. The key legend is at the bottom left (PREFS-103).
//
// The cursor walks the strips' controls (DeskModel.js; PREFS-126): j/k move
// the cursor, h/l move a value. j/k go down and up a strip and on, h/l to
// the next or previous chip on a row of chips and past its ends, as on any
// other control, to the same row of the next or previous strip; Tab and
// Shift+Tab to the next or previous strip's first control. A fader takes
// h/l for its value first. A control on a desk
// says how many stops it has (deskStops), which one a jump to it lands on
// (deskHome), which one it is on (deskStop, if more than one) and how to
// take the cursor (deskFocus(stop, reason)).
Item {
  id: desk
  required property var preferences
  // The Layout page's editor: its geometry and camera.
  required property var layout
  readonly property var bar: preferences.bar
  // How far Preferences has slid the page off its place, as on the Layout
  // page: the plate moves in its plane under a camera that stays put.
  property real slide: 0
  // The page's own legend lines (PREFS-131).
  property var pageLines: []
  default property alias strips: plateFace.data
  // The strips across the page, on the plate under the others.
  property alias wide: wideFace.data
  // The strips draw the cursor, so Preferences' focus ring stays away.
  readonly property bool ownsFocusRings: true

  // ------------------------------------------------------------ geometry
  readonly property bool animate: !bar || bar.animationsEnabled
  readonly property bool lightTheme: layout.lightTheme
  readonly property real tilt: layout.tilt
  readonly property real planeDistance: layout.planeDistance
  readonly property real stripGap: layout.columnGap
  // A tile's padding, for what a strip asks of its desk.
  readonly property real stripPad: Gap.m
  readonly property var stripList: {
    var out = [];
    var kids = Array.from(plateFace.children).concat(Array.from(wideFace.children));
    for (var i = 0; i < kids.length; i++)
      if (kids[i].isDeskStrip && kids[i].visible)
        out.push(kids[i]);
    return out;
  }
  // The plate is the layers' width, but a tall plate tilted back is seen
  // wider at its near edge: it narrows until that edge stays on the page.
  // The height it fits is measured after the strips settle, and only grows
  // until the strips or the page change, so the width cannot seesaw.
  property real fitHeight: 0
  function fit() {
    if (plateHeight > fitHeight)
      fitHeight = plateHeight;
  }
  function refit() {
    fitHeight = 0;
    Qt.callLater(fit);
  }
  onPlateHeightChanged: Qt.callLater(fit)
  onWidthChanged: refit()
  readonly property int stripCount: stripList.length
  onStripCountChanged: refit()
  readonly property real spread: Model.tiltedSpread(1, Model.tiltedHeight(fitHeight, tilt, planeDistance), tilt, planeDistance)
  readonly property real plateWidth: Math.max(0, Math.min(layout.plateWidth, 2 * Math.min(layout.axis, width - layout.axis) / Math.max(1, spread)))
  readonly property real plateX: Math.max(0, Math.min(width - plateWidth, layout.axis - plateWidth / 2))
  readonly property var plateLayout: DeskModel.plateBoxes(plateWidth, stripList.map(function (s) {
    return {
      wide: s.parent === wideFace,
      height: s.naturalHeight
    };
  }), stripGap)
  readonly property real plateHeight: Math.max(plateLayout.rowHeight, plateLayout.wideHeight)
  // Where the wide plate's top is seen, and where the last plate ends.
  readonly property real wideTop: Model.tiltedHeight(plateLayout.rowHeight, tilt, planeDistance) + layout.layerGap
  readonly property real seenHeight: plateLayout.wideHeight > 0 ? wideTop + Model.tiltedHeight(plateLayout.wideHeight, tilt, planeDistance) : wideTop - layout.layerGap
  function boxOf(strip) {
    var i = stripList.indexOf(strip);
    return i >= 0 && plateLayout.boxes[i] ? plateLayout.boxes[i] : null;
  }
  Component.onCompleted: {
    var kids = Array.from(plateFace.children).concat(Array.from(wideFace.children));
    for (var i = 0; i < kids.length; i++)
      if (kids[i].isDeskStrip)
        kids[i].desk = desk;
  }

  // ---------------------------------------------------------- the camera
  // The Layout page's, with every argument its own (PREFS-109's rule), so
  // switching pages changes nothing of its cap or shade.
  readonly property Item layoutCamera: layout.beamCamera
  readonly property bool cameraShown: layout.previewCamera && !!layout.previewNotch
  CameraShaft {
    id: shaft
    visible: desk.cameraShown
    // While the page slides, Preferences draws the camera, still.
    opacity: desk.slide === 0 ? 1 : 0
    z: -1
    axis: desk.layoutCamera.axis
    half: desk.layoutCamera.half
    line: desk.layoutCamera.line
    pageTop: desk.layoutCamera.pageTop
    beamBottom: desk.layoutCamera.beamBottom
    tilt: desk.layoutCamera.tilt
    planeDistance: desk.layoutCamera.planeDistance
    lightTheme: desk.layoutCamera.lightTheme
  }
  readonly property Item camera: shaft
  // The camera's column in the plate, and where the plate's top is seen.
  readonly property real beamLeft: shaft.axis - shaft.half - desk.slide - desk.plateX
  readonly property real beamWidth: 2 * shaft.half
  readonly property real seenTop: smoothing.y + plate.y
  readonly property real line: shaft.line

  // ------------------------------------------------------------ the plate
  // The tilted plate draws through one multisampled layer (4 samples): the
  // tilt turns every edge on it, the kit's controls' too, and only samples
  // taken after the turn smooth them all. The layer is the page's width (the
  // near edge is seen wider than the plate) and the seen plate's height with
  // room for its slab edges and, above, for the cursor's strip to rise
  // (ZoneTile, PREFS-104) without the layer cutting it; flat, there is no
  // layer. While the page slides the plate moves in its plane, where the
  // tilt draws it a little off the page's own move: the layer reaches past
  // the page's sides then.
  Item {
    id: smoothing
    readonly property real reach: desk.slide !== 0 ? Math.ceil(desk.width * 0.15) : 0
    readonly property real headroom: Style.space(12)
    x: -reach
    y: desk.layout.stackTop - headroom
    width: desk.width + 2 * reach
    height: Math.ceil(desk.seenHeight) + Style.space(24) + headroom
    z: 2
    layer.enabled: desk.tilt !== 0
    layer.samples: 4
    Item {
      id: plate
      x: desk.plateX + smoothing.reach
      y: smoothing.headroom
      width: desk.plateWidth
      height: desk.seenHeight
      LayerPlate {
        id: plateFace
        width: plate.width
        height: desk.plateLayout.rowHeight
        axisX: desk.layout.axis - desk.slide - desk.plateX
        tilt: desk.tilt
        planeDistance: desk.planeDistance
        animate: desk.animate
      }
      LayerPlate {
        id: wideFace
        y: desk.wideTop
        width: plate.width
        height: desk.plateLayout.wideHeight
        axisX: plateFace.axisX
        tilt: desk.tilt
        planeDistance: desk.planeDistance
        animate: desk.animate
      }
    }
  }

  // ------------------------------------------------------------- the walk
  DeskWalk {
    id: walk
    strips: desk.stripList
    focusedItem: desk.Window.activeFocusItem
  }
  readonly property Item focusedControl: walk.focusedControl
  function focusFirst() {
    walk.focusRemembered();
  }
  Keys.onPressed: function (event) {
    walk.key(event);
  }

  // ------------------------------------------------------------ the legend
  readonly property var legend: DeskModel.pageLegend(pageLines, focusedControl && focusedControl.keyHints ? focusedControl.keyHints : [])
  KeyLegend {
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    width: Math.min(desk.width, Style.space(640))
    z: 118
    lines: desk.legend
  }
}
