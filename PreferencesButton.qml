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

Item {
  id: preferencesButton
  readonly property bool isPrefsButton: true
  readonly property string label: "Powerbar preferences"
  function activate() { preferencesPane.show(root.targetWindow(preferencesButton).screen) }
  // Part of the right zone: hidden with it by an inline expansion.
  property bool zoneHidden: false
  opacity: zoneHidden ? 0 : 1
  enabled: !zoneHidden
  Behavior on opacity { enabled: root.animationsEnabled; YieldFade { leaving: preferencesButton.zoneHidden } }
  // On the notch it never wraps (zoneWrap pins it at the screen edge), so
  // these stay at rest; widgets carry the same state when they hang in
  // their zone's second row.
  property bool wrapped: false
  property real wrapShift: 0
  property real wrapAt: 0
  property Item wrapHanger: null
  readonly property real wrapX: wrapped ? wrapShift : 0
  readonly property real wrapY: wrapped ? root.barSize : 0
  readonly property bool wrapShown: !wrapped || !wrapHanger || wrapHanger.reach >= wrapAt - 0.5
  // Gone at once when it moves rows, then faded in as the black reaches it
  // (a Behavior's duration read through a binding raced the change).
  property real wrapOpacity: 1
  onWrapShownChanged: {
    wrapFade.stop()
    if (wrapShown && root.animationsEnabled) wrapFade.start()
    else wrapOpacity = wrapShown ? 1 : 0
  }
  NumberAnimation { id: wrapFade; target: preferencesButton; property: "wrapOpacity"; to: 1; duration: 90; easing.type: Easing.OutCubic }
  // A glyph cell like any icon widget: square highlight, one gutter (or one
  // equal gap) around its nine dots.
  readonly property real glyphSize: root.preferencesGlyphSize
  readonly property var hostWindow: root.targetWindow(preferencesButton)
  readonly property var cellPlace: CellModel.place(root.metricsOf(hostWindow).tokens, glyphSize, true)
  readonly property real cellSpill: cellPlace.spill
  implicitWidth: root.vertical ? root.barSize : cellPlace.extent
  implicitHeight: root.vertical ? cellPlace.extent : root.barSize
  width: implicitWidth
  height: implicitHeight
  Accessible.role: Accessible.Button
  Accessible.name: "Powerbar preferences"
  readonly property bool keysCursor: root.barKeys.here && root.barKeys.cursor === preferencesButton
  HoverHighlight {
    id: buttonHighlight
    hovered: (buttonMouse.containsMouse || preferencesButton.keysCursor) && !root.barDragSource && !root.barHidden
    outlined: preferencesButton.keysCursor && hovered
    selected: preferencesPane.opened
    motionEnabled: root.animationsEnabled
    readonly property var hostWindow: preferencesButton.hostWindow
    cornerHost: hostWindow
    glide: hostWindow ? hostWindow.highlightGlide || null : null
    glideKey: "right"
    hoverColor: root.onBarHoverColor
    selectedColor: root.onBarSelectedColor
    width: root.vertical ? root.metricsOf(hostWindow).thickness : preferencesButton.cellPlace.cell
    height: root.vertical ? preferencesButton.cellPlace.cell : root.metricsOf(hostWindow).thickness
    x: (preferencesButton.width - width) / 2
    y: (preferencesButton.height - height) / 2
    rounding: root.metricsOf(hostWindow).highlightRadius
  }
  Grid {
    id: preferencesGlyph
    anchors.centerIn: parent
    opacity: preferencesButton.wrapOpacity
    columns: 3; spacing: Style.spaceReal(2.5)
    Repeater {
      model: 9
      Rectangle { width: Style.space(2); height: width; radius: width / 2; color: root.barForeground }
    }
  }
  MouseArea {
    id: buttonMouse
    anchors.fill: parent
    hoverEnabled: !preferencesButton.zoneHidden
    cursorShape: Qt.PointingHandCursor
    onClicked: preferencesButton.activate()
    onEntered: root.showTooltip(preferencesButton, "Powerbar preferences")
    onExited: root.hideTooltip(preferencesButton)
  }
}
