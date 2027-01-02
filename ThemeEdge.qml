import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// What a theme draws on the bar itself, over its surface: the edge ([bar]
// border) and the lines over its background ([bar] background-texture), as
// Omarchy's bar has them. Both belong to a solid bar: over a clear or glassy
// one they would be lines across the wallpaper, and the lines, which are
// opaque, would also fill in a surface the user made see-through.
BorderSurface {
  id: themeEdge
  // Only a flat bar reaches the screen's edge, which the theme's sides mean.
  property bool edge: true
  readonly property bool solid: root.backgroundLook === "opaque"
  readonly property var lines: solid && root.mainSurfaceColor.a >= Commons.Color.bar.background.a && typeof Border.texture === "function" ? Border.texture("bar") : null
  // Inside the border of the surface it is on.
  property real inset: 0
  anchors.fill: parent
  anchors.margins: inset
  color: "transparent"
  borderSpec: edge && solid ? Border.surfaceSpec("bar", "border", root.background, 0) : Border.none()
  // An Omarchy without textures has no such property.
  Component.onCompleted: if ("texture" in themeEdge) themeEdge.texture = Qt.binding(function() { return themeEdge.lines })
}
